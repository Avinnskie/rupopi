import assert from "node:assert/strict";
import { before, describe, test } from "node:test";

import {
  admin,
  BASE,
  call,
  DOCUMENTS,
  findStored,
  googleToken,
  newEmail,
  newToken,
  patch,
  register,
  signIn,
  stored,
  wipe,
  wipeAccounts,
} from "./helpers.mjs";

let boss;
let cookie;

before(async () => {
  await wipe();
  await wipeAccounts();
  ({ cookie } = await signIn());
  boss = admin(cookie);
});

const participant = (token, action) => call("/api/early-access/participant/", { token, action });
const verify = (token, action, extra) => call("/api/early-access/verify/", { token, action, ...extra });

/** Mendaftar lalu dibawa admin sampai status tertentu. */
async function person(until, changes) {
  const { body, manageToken } = await register(changes);
  const { id } = await findStored(body.answers.email);
  const out = { id, email: body.answers.email, manageToken };
  if (until === "pending_review") return out;
  const approved = await boss.act(id, { type: "status", from: "pending_review", to: "approved", cohort: "batch-1" });
  assert.equal(approved.status, 200, approved.text);
  if (until === "approved") return out;
  const { data } = await boss.act(id, { type: "verification" });
  out.manageToken = newToken();
  assert.equal((await verify(data.verifyToken, "confirm", { manageToken: out.manageToken })).status, 200);
  if (until === "verified") return out;
  assert.equal((await boss.act(id, { type: "status", from: "approved", to: "invited" })).status, 200);
  if (until === "invited") return out;
  assert.equal((await boss.act(id, { type: "status", from: "invited", to: "activated" })).status, 200);
  return out;
}

const quotaNow = async () => {
  const [q] = await stored("settings");
  const used = q?.fields.used.mapValue.fields;
  return used ? Number(used["batch-1"].integerValue) + Number(used["batch-2"].integerValue) : 0;
};

describe("pendaftaran", () => {
  test("isian yang benar tersimpan sebagai Pending Review, tanpa akun dan tanpa kursi", async () => {
    const { status, data, body, manageToken } = await register();
    assert.equal(status, 200);
    assert.deepEqual(data, { ok: true });
    const saved = await findStored(body.answers.email);
    assert.equal(saved.fields.status.stringValue, "pending_review");
    assert.equal(saved.fields.holdsSeat.booleanValue, false);
    assert.ok(!saved.raw.includes(manageToken), "tautan pribadi tidak boleh tersimpan utuh");
    const users = await fetch(
      `http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}/identitytoolkit.googleapis.com/v1/projects/${process.env.GCLOUD_PROJECT}/accounts:query`,
      { method: "POST", headers: { Authorization: "Bearer owner", "Content-Type": "application/json" }, body: "{}" }
    ).then((r) => r.json());
    assert.ok(!JSON.stringify(users).includes(body.answers.email), "tidak boleh ada akun Auth baru");
  });

  const invalid = {
    "belum 18 tahun": { adult: false },
    "usia sebagai teks": { adult: "true" },
    "platform asing": { platform: "windows" },
    "tiga hambatan": { obstacles: ["forget", "effort", "recap"] },
    "hambatan kembar": { obstacles: ["forget", "forget"] },
    "fitur kosong": { features: [] },
    "email tanpa domain": { email: "sari@contoh" },
    "email dengan baris baru": { email: "sari@contoh.test\nBcc: x@y.z" },
    "nama berisi nomor rekening": { nickname: "BCA 1234 5678 90" },
    "nama berisi HTML": { nickname: "<b>Sari</b>" },
    "belum setuju privasi": { noticeVersion: undefined },
    "versi privasi lama": { noticeVersion: "2020-01-01" },
    "kolom saldo tambahan": { saldo: 1_000_000 },
  };
  for (const [name, changes] of Object.entries(invalid)) {
    test(`ditolak: ${name}`, async () => {
      const before = (await stored("registrations")).length;
      const { status, body } = await register(changes);
      assert.equal(status, 422);
      assert.equal((await stored("registrations")).length, before, body.answers.email);
    });
  }

  test("ditolak: jebakan robot terisi atau diisi terlalu cepat", async () => {
    assert.equal((await register({}, { envelope: { website: "http://spam" } })).status, 400);
    assert.equal((await register({}, { envelope: { elapsedMs: 200 } })).status, 400);
    assert.equal((await register({}, { envelope: { elapsedMs: undefined } })).status, 400);
    assert.equal((await register({}, { manageToken: "pendek" })).status, 400);
  });

  test("ditolak: dari situs lain, bukan JSON, atau terlalu besar", async () => {
    const send = (options, body = {}) => call("/api/early-access/register/", body, options);
    assert.equal((await send({ headers: { Origin: "https://jahat.test" } })).status, 403);
    assert.equal((await send({ headers: { Origin: "null" } })).status, 403);
    assert.equal((await send({ headers: { "Content-Type": "text/plain" } })).status, 415);
    assert.equal((await send({}, "x".repeat(9000))).status, 413);
    assert.equal((await send({}, "{rusak")).status, 400);
    assert.equal((await send({}, "[]")).status, 400);
  });

  test("email yang sama tidak terdaftar dua kali dan jawabannya tidak berbeda", async () => {
    const email = `gan.da${Date.now()}@gmail.com`;
    const first = await register({ email, nickname: "Asli" });
    const variants = [email.toUpperCase(), email.replace("gan.da", "ganda"), email.replace("@", "+promo@")];
    for (const variant of variants) {
      const again = await register({ email: variant, nickname: "Penipu" });
      assert.equal(again.status, first.status);
      assert.deepEqual(again.data, first.data);
      assert.equal((await participant(again.manageToken, "view")).status, 404);
    }
    const all = (await stored("registrations")).filter((r) => r.raw.includes("gmail.com"));
    assert.equal(all.length, 1);
    assert.equal(all[0].fields.nickname.stringValue, "Asli");
  });

  test("20 kiriman bersamaan dengan email yang sama hanya jadi satu", async () => {
    const email = newEmail();
    const results = await Promise.all(Array.from({ length: 20 }, () => register({ email })));
    assert.ok(results.every((r) => r.status === 200), JSON.stringify(results.map((r) => r.status)));
    const saved = (await stored("registrations")).filter((r) => r.fields.email.stringValue === email);
    assert.equal(saved.length, 1);
  });

  test("kirim ulang karena sinyal putus tetap memakai tautan yang sama", async () => {
    const email = newEmail();
    const manageToken = newToken();
    await register({ email }, { manageToken });
    assert.equal((await register({ email }, { manageToken })).status, 200);
    assert.equal((await participant(manageToken, "view")).status, 200);
  });

  test("dibatasi setelah 20 kiriman per jam dari satu alamat, dan alamatnya tidak tersimpan", async () => {
    const ip = "203.0.113.77";
    const codes = [];
    for (let i = 0; i < 22; i++) codes.push((await register({}, { ip })).status);
    assert.deepEqual(codes.slice(0, 20), Array(20).fill(200));
    assert.deepEqual(codes.slice(20), [429, 429]);
    const counters = await stored("rateLimits");
    assert.ok(counters.length > 0);
    assert.ok(!JSON.stringify(counters).includes(ip));
  });
});

describe("kerahasiaan", () => {
  test("database tidak bisa dibaca atau ditulis langsung, termasuk oleh admin yang masuk", async () => {
    await register();
    const token = await googleToken("admin@contoh.test");
    for (const headers of [{}, { Authorization: `Bearer ${token}` }]) {
      for (const collection of ["registrations", "emailIndex", "auditLog", "settings", "rateLimits"]) {
        assert.equal((await fetch(`${DOCUMENTS}/${collection}`, { headers })).status, 403, collection);
        const write = await fetch(`${DOCUMENTS}/${collection}`, {
          method: "POST",
          headers: { ...headers, "Content-Type": "application/json" },
          body: JSON.stringify({ fields: { x: { stringValue: "y" } } }),
        });
        assert.equal(write.status, 403, collection);
      }
    }
  });

  test("tanpa sesi admin, tidak ada data pendaftar yang keluar", async () => {
    const { body } = await register();
    const { id } = await findStored(body.answers.email);
    for (const headers of [{}, { Cookie: "rupopi-admin=palsu" }]) {
      const page = await call("/admin/", null, { method: "GET", headers });
      assert.ok(!page.text.includes("@contoh.test") || !page.text.includes(body.answers.email));
      assert.ok(!page.text.includes(id));
      for (const type of ["history", "erase", "verification", "release"]) {
        assert.equal((await call(`/api/admin/registrations/${id}/`, { type }, { headers })).status, 401);
      }
      const quota = { total: 30, capacity: { "batch-1": 10, "batch-2": 20 } };
      assert.equal((await call("/api/admin/quota/", quota, { headers })).status, 401);
    }
    assert.ok(await findStored(body.answers.email));
  });

  test("halaman admin menampilkan data hanya dengan sesi, dan tidak disimpan cache", async () => {
    const { body } = await register();
    const page = await call("/admin/", null, { method: "GET", headers: { Cookie: cookie } });
    assert.ok(page.text.includes(body.answers.email));
    assert.match(page.headers.get("cache-control"), /no-store/);
    assert.equal(page.headers.get("x-frame-options"), "DENY");
    assert.match(page.headers.get("x-robots-tag"), /noindex/);
    for (const secret of ["manageHash", "emailKey", "verifyHash"]) assert.ok(!page.text.includes(secret), secret);
  });

  test("akun lain, akun tanpa Google, dan token rusak tidak bisa masuk", async () => {
    assert.equal((await signIn("orang@contoh.test")).status, 403);
    const password = await googleToken("admin2@contoh.test", { provider: "password" });
    assert.equal((await call("/api/admin/session/", { idToken: password })).status, 403);
    assert.equal((await call("/api/admin/session/", { idToken: "abc" })).status, 401);
    assert.equal((await call("/api/admin/session/", {})).status, 400);
  });

  test("cookie sesi tidak terbaca skrip dan tidak ikut dari situs lain", async () => {
    const { cookies } = await signIn();
    assert.match(cookies[0], /HttpOnly/i);
    assert.match(cookies[0], /SameSite=strict/i);
  });

  test("sesi lama mati setelah admin keluar", async () => {
    const { cookie: old } = await signIn("admin3@contoh.test");
    const quota = { total: 30, capacity: { "batch-1": 10, "batch-2": 20 } };
    assert.equal((await admin(old).quota(quota)).status, 200);
    // Pencabutan Firebase dihitung per detik.
    await new Promise((r) => setTimeout(r, 1100));
    assert.equal((await call("/api/admin/session/", {}, { method: "DELETE", headers: { Cookie: old } })).status, 200);
    assert.equal((await admin(old).quota(quota)).status, 401);
  });

  test("pemegang tautan hanya melihat email yang disamarkan", async () => {
    const { body, manageToken } = await register();
    const { data, text } = await participant(manageToken, "view");
    assert.equal(data.participant.status, "pending_review");
    assert.ok(!text.includes(body.answers.email));
    assert.equal((await participant(newToken(), "view")).status, 404);
  });

  test("pembersih masa simpan butuh rahasia penjadwal", async () => {
    assert.equal((await call("/api/early-access/purge/", null, { method: "GET" })).status, 401);
    const headers = { Authorization: "Bearer salah" };
    assert.equal((await call("/api/early-access/purge/", null, { method: "GET", headers })).status, 401);
  });
});

describe("status, kursi, dan kuota", () => {
  before(async () => {
    await wipe();
  });

  test("tidak bisa melompati urutan atau memakai status yang sudah basi", async () => {
    const { id } = await person("pending_review");
    for (const to of ["invited", "activated", "revoked"]) {
      assert.equal((await boss.act(id, { type: "status", from: "pending_review", to })).status, 409, to);
    }
    assert.equal((await boss.act(id, { type: "status", from: "waitlisted", to: "approved", cohort: "batch-1" })).status, 409);
    assert.equal((await boss.act(id, { type: "status", from: "pending_review", to: "approved" })).status, 400);
    assert.equal((await boss.act(id, { type: "status", from: "pending_review", to: "bos" })).status, 400);
    assert.equal((await boss.act("../settings/quota", { type: "erase" })).status, 404);
    assert.equal(await quotaNow(), 0);
  });

  test("undangan butuh email yang sudah dipastikan pemiliknya", async () => {
    const p = await person("approved");
    assert.equal((await boss.act(p.id, { type: "status", from: "approved", to: "invited" })).status, 409);
    const { data } = await boss.act(p.id, { type: "verification" });
    assert.ok(!JSON.stringify(await stored("registrations")).includes(data.verifyToken));
    const seen = await verify(data.verifyToken, "view");
    assert.equal(seen.status, 200);
    assert.equal((await findStored(p.email)).fields.verifiedAt.nullValue, null, "membuka saja belum memastikan");

    const manageToken = newToken();
    assert.equal((await verify(data.verifyToken, "confirm", { manageToken })).status, 200);
    assert.equal((await verify(data.verifyToken, "confirm", { manageToken })).status, 410, "sekali pakai");
    assert.equal((await participant(p.manageToken, "view")).status, 404, "tautan kelola lama mati");
    assert.equal((await participant(manageToken, "view")).status, 200);
    assert.equal((await boss.act(p.id, { type: "status", from: "approved", to: "invited" })).status, 200);
    assert.equal((await boss.act(p.id, { type: "status", from: "invited", to: "activated" })).status, 200);
  });

  test("tautan verifikasi yang lewat masa berlaku atau sudah diganti tidak bisa dipakai", async () => {
    const p = await person("approved");
    const first = (await boss.act(p.id, { type: "verification" })).data.verifyToken;
    const second = (await boss.act(p.id, { type: "verification" })).data.verifyToken;
    assert.equal((await verify(first, "view")).status, 410);
    await patch("registrations", p.id, { verifyExpiresAt: { timestampValue: "2020-01-01T00:00:00Z" } });
    assert.equal((await verify(second, "confirm", { manageToken: newToken() })).status, 410);
  });

  test("pemilik email yang tidak merasa mendaftar bisa menghapusnya, kursinya kembali", async () => {
    const seats = await quotaNow();
    const p = await person("approved");
    const { verifyToken } = (await boss.act(p.id, { type: "verification" })).data;
    assert.equal((await verify(verifyToken, "deny")).status, 200);
    assert.equal(await findStored(p.email), undefined);
    assert.equal(await quotaNow(), seats);
  });

  test("rebutan kursi terakhir: 12 persetujuan bersamaan, hanya sisa kursi yang lolos", async () => {
    await wipe();
    const people = [];
    for (let i = 0; i < 12; i++) people.push(await person("pending_review"));
    assert.equal((await boss.quota({ total: 5, capacity: { "batch-1": 3, "batch-2": 2 } })).status, 200);
    const results = await Promise.all(
      people.map((p, i) =>
        boss.act(p.id, { type: "status", from: "pending_review", to: "approved", cohort: i % 2 ? "batch-1" : "batch-2" })
      )
    );
    const codes = results.map((r) => r.status);
    assert.equal(codes.filter((c) => c === 200).length, 5, JSON.stringify(codes));
    assert.equal(codes.filter((c) => c === 409).length, 7);
    const approved = (await stored("registrations")).filter((r) => r.fields.status.stringValue === "approved");
    assert.equal(approved.length, 5);
    assert.equal(await quotaNow(), 5);
    assert.equal((await stored("registrations")).length, 12, "waitlist boleh melebihi kuota");
  });

  test("kuota total tetap menahan walau batch-nya masih longgar", async () => {
    await wipe();
    await boss.quota({ total: 5, capacity: { "batch-1": 3, "batch-2": 2 } });
    const people = [await person("pending_review"), await person("pending_review"), await person("pending_review")];
    await patch("settings", "quota", { total: { integerValue: "2" } });
    const codes = [];
    for (const p of people) {
      codes.push((await boss.act(p.id, { type: "status", from: "pending_review", to: "approved", cohort: "batch-1" })).status);
    }
    assert.deepEqual(codes, [200, 200, 409]);
  });

  test("orang yang sama disetujui dari dua tab hanya memakai satu kursi", async () => {
    await wipe();
    const p = await person("pending_review");
    const body = { type: "status", from: "pending_review", to: "approved", cohort: "batch-1" };
    const codes = (await Promise.all([boss.act(p.id, body), boss.act(p.id, body), boss.act(p.id, body)])).map((r) => r.status);
    assert.deepEqual(codes.sort(), [200, 409, 409]);
    assert.equal(await quotaNow(), 1);
  });

  test("kuota tidak bisa melewati batas server, isi batch, atau kursi terpakai", async () => {
    await wipe();
    await person("approved");
    await person("approved");
    const quota = (total, one, two) => boss.quota({ total, capacity: { "batch-1": one, "batch-2": two } });
    assert.equal((await quota(31, 10, 20)).status, 400);
    assert.equal((await quota(30, 20, 20)).status, 400);
    assert.equal((await quota(1, 1, 0)).status, 409);
    assert.equal((await quota(10, 1, 9)).status, 409);
    assert.equal((await quota(10.5, 5, 5)).status, 400);
    assert.equal((await quota(-1, 0, 0)).status, 400);
    assert.equal((await quota("30", 10, 20)).status, 400);
    assert.equal((await quota(20, 5, 15)).status, 200);
  });

  test("pindah batch menjaga jumlah kursi", async () => {
    await wipe();
    const p = await person("approved");
    await boss.quota({ total: 2, capacity: { "batch-1": 1, "batch-2": 1 } });
    assert.equal((await boss.act(p.id, { type: "cohort", cohort: "batch-2" })).status, 200);
    assert.equal(await quotaNow(), 1);
    const other = await person("approved");
    assert.equal((await boss.act(other.id, { type: "cohort", cohort: "batch-2" })).status, 409);
    assert.equal(await quotaNow(), 2);
  });

  test("belum diundang: kursi kembali sendiri. Sudah diundang: ditahan sampai admin membebaskan", async () => {
    await wipe();
    const early = await person("approved");
    await boss.act(early.id, { type: "status", from: "approved", to: "waitlisted" });
    assert.equal(await quotaNow(), 0);

    const late = await person("activated");
    assert.equal((await boss.act(late.id, { type: "release" })).status, 409);
    assert.equal((await boss.act(late.id, { type: "status", from: "activated", to: "revoked" })).status, 200);
    assert.equal(await quotaNow(), 1);
    assert.equal((await boss.act(late.id, { type: "status", from: "revoked", to: "waitlisted" })).status, 409);
    assert.equal((await boss.act(late.id, { type: "release" })).status, 200);
    assert.equal((await boss.act(late.id, { type: "release" })).status, 409);
    assert.equal(await quotaNow(), 0);
  });
});

describe("mundur, hapus data, dan masa simpan", () => {
  before(async () => {
    await wipe();
  });

  test("peserta bisa mundur sendiri, lalu mendaftar lagi", async () => {
    const p = await person("approved");
    const { data } = await participant(p.manageToken, "withdraw");
    assert.equal(data.participant.status, "withdrawn");
    assert.equal(await quotaNow(), 0);
    assert.equal((await participant(p.manageToken, "withdraw")).status, 409);
    const again = await register({ email: p.email });
    assert.equal((await participant(again.manageToken, "view")).data.participant.status, "pending_review");
    assert.equal((await stored("registrations")).filter((r) => r.fields.email.stringValue === p.email).length, 1);
  });

  test("hapus data menghilangkan semua jejak yang bisa dikenali", async () => {
    const p = await person("pending_review", { nickname: "Namaunik" });
    assert.equal((await participant(p.manageToken, "erase")).status, 200);
    const everything = JSON.stringify(
      await Promise.all(["registrations", "emailIndex", "auditLog"].map((c) => stored(c)))
    );
    assert.ok(!everything.includes(p.email));
    assert.ok(!everything.includes("Namaunik"));
    assert.ok(!JSON.stringify(await stored("emailIndex")).includes(p.id), "penanda email ikut terhapus");
    assert.equal((await participant(p.manageToken, "view")).status, 404);
    assert.equal((await boss.act(p.id, { type: "history" })).data.history[0].action, "erase");
  });

  test("hapus data setelah diundang menyisakan kursi tanpa identitas", async () => {
    const p = await person("invited");
    const seats = await quotaNow();
    assert.equal((await participant(p.manageToken, "erase")).status, 200);
    const left = (await stored("registrations")).find((r) => r.id === p.id);
    assert.equal(left.fields.email.stringValue, "");
    assert.equal(left.fields.answers.nullValue, null);
    assert.equal(await quotaNow(), seats);
    const released = await boss.act(p.id, { type: "release" });
    assert.equal(released.data.registration, null);
    assert.equal(await quotaNow(), seats - 1);
    assert.equal((await register({ email: p.email })).status, 200);
    assert.ok(await findStored(p.email), "email boleh mendaftar lagi");
  });

  test("yang lewat masa simpan dihapus, yang belum tetap ada", async () => {
    const old = await person("pending_review");
    const fresh = await person("pending_review");
    await patch("registrations", old.id, { purgeAfter: { timestampValue: "2020-01-01T00:00:00Z" } });
    const headers = { Authorization: `Bearer ${process.env.CRON_SECRET}` };
    const { status, data } = await call("/api/early-access/purge/", null, { method: "GET", headers });
    assert.equal(status, 200);
    assert.equal(data.registrations, 1);
    assert.equal(await findStored(old.email), undefined);
    assert.ok(await findStored(fresh.email));
  });

  test("catatan perubahan tidak memuat email atau nama siapa pun", async () => {
    const log = JSON.stringify(await stored("auditLog"));
    assert.ok(log.length > 100);
    assert.ok(!log.includes("@"));
    assert.ok(!log.includes("Sari"));
  });
});

test("halaman publik terbuka dan tidak memuat tombol unduh", async () => {
  for (const path of ["/", "/early-access/", "/early-access/privasi/", "/early-access/kelola/", "/early-access/verifikasi/"]) {
    const page = await call(path, null, { method: "GET" });
    assert.equal(page.status, 200, path);
    assert.ok(!/>\s*Download/i.test(page.text), path);
  }
  const home = await call("/", null, { method: "GET" });
  assert.ok(home.text.includes("Daftar Early Access"));
  assert.ok(BASE.includes("localhost") || BASE.includes("127.0.0.1"));
});
