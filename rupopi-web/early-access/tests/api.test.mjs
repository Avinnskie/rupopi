import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { initializeApp, deleteApp } from "firebase/app";
import {
  connectAuthEmulator, getAuth, GoogleAuthProvider, reauthenticateWithCredential, signInWithCredential,
} from "firebase/auth";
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

  test("rute lama /admin/ tidak tersedia (404) dan pindah ke /cica/", async () => {
    const legacyPage = await call("/admin/", null, { method: "GET", headers: { Cookie: cookie } });
    assert.equal(legacyPage.status, 404);
    const legacyApi = await call("/api/admin/session/", {}, { headers: { Cookie: cookie } });
    assert.equal(legacyApi.status, 404);
  });

  test("tanpa sesi admin, tidak ada data pendaftar yang keluar", async () => {
    const { body } = await register();
    const { id } = await findStored(body.answers.email);
    for (const headers of [{}, { Cookie: "rupopi-admin=palsu" }]) {
      const page = await call("/cica/", null, { method: "GET", headers });
      assert.equal(page.status, 200);
      assert.ok(!page.text.includes("@contoh.test") || !page.text.includes(body.answers.email));
      assert.ok(!page.text.includes(id));
      for (const type of ["history", "erase", "verification", "release"]) {
        assert.equal((await call(`/api/cica/registrations/${id}/`, { type }, { headers })).status, 401);
      }
      const quota = { total: 30, capacity: { "batch-1": 10, "batch-2": 20 } };
      assert.equal((await call("/api/cica/quota/", quota, { headers })).status, 401);
      assert.equal((await call("/api/cica/feature-flags/", null, { method: "GET", headers })).status, 401);
    }
    assert.ok(await findStored(body.answers.email));
  });

  test("halaman admin (/cica/) menampilkan data hanya dengan sesi, dan tidak disimpan cache", async () => {
    const { body } = await register();
    const page = await call("/cica/", null, { method: "GET", headers: { Cookie: cookie } });
    assert.equal(page.status, 200);
    assert.ok(page.text.includes(body.answers.email));
    assert.match(page.headers.get("cache-control"), /no-store/);
    assert.equal(page.headers.get("x-frame-options"), "DENY");
    assert.match(page.headers.get("x-robots-tag"), /noindex/);
    for (const secret of ["manageHash", "emailKey", "verifyHash"]) assert.ok(!page.text.includes(secret), secret);
  });

  test("endpoint feature flags publik & admin berfungsi di /api/feature-flags/ dan /api/cica/feature-flags/", async () => {
    const pub = await call("/api/feature-flags/", null, { method: "GET" });
    assert.equal(pub.status, 200);
    assert.equal(pub.data.ok, true);
    assert.equal(typeof pub.data.closedBetaUnlockAll, "boolean");

    const updated = await call(
      "/api/cica/feature-flags/",
      { closedBetaUnlockAll: false, flags: { splitBillItemizedOcr: "proOnly" } },
      { headers: { Cookie: cookie } }
    );
    assert.equal(updated.status, 200, updated.text);
    assert.equal(updated.data.config.closedBetaUnlockAll, false);

    const pubAfter = await call("/api/feature-flags/", null, { method: "GET" });
    assert.equal(pubAfter.status, 200);
    assert.equal(pubAfter.data.closedBetaUnlockAll, false);

    // Kembalikan ke bawaan beta agar tidak memengaruhi tes lain.
    await call(
      "/api/cica/feature-flags/",
      { closedBetaUnlockAll: true, flags: { splitBillItemizedOcr: "proOnly" } },
      { headers: { Cookie: cookie } }
    );
  });

  test("akun lain, akun tanpa Google, dan token rusak tidak bisa masuk", async () => {
    assert.equal((await signIn("orang@contoh.test")).status, 403);
    const password = await googleToken("admin2@contoh.test", { provider: "password" });
    assert.equal((await call("/api/cica/session/", { idToken: password })).status, 403);
    assert.equal((await call("/api/cica/session/", { idToken: "abc" })).status, 401);
    assert.equal((await call("/api/cica/session/", {})).status, 400);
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
    assert.equal((await call("/api/cica/session/", {}, { method: "DELETE", headers: { Cookie: old } })).status, 200);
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

describe("undangan sekali pakai, beta_access, perangkat, penangguhan, dan peserta ke-31", () => {
  before(async () => {
    await wipe();
  });

  test("penukaran undangan sekali pakai mengikat UID, menulis beta_access tanpa PII, dan menolak ulang/basi/email salah", async () => {
    const p = await person("verified");
    const invited = await boss.act(p.id, { type: "status", from: "approved", to: "invited" });
    assert.equal(invited.status, 200);
    const inviteToken = invited.data.inviteToken;
    assert.ok(typeof inviteToken === "string" && inviteToken.length === 43);
    assert.ok(!JSON.stringify(await stored("registrations")).includes(inviteToken), "kode undangan mentah tidak boleh tersimpan");

    // Email lain ditolak.
    const wrongUserToken = await googleToken(newEmail());
    const wrongRes = await call("/api/early-access/redeem/", {
      inviteToken,
      idToken: wrongUserToken,
      deviceId: "device_wrong_user_0001",
    });
    assert.equal(wrongRes.status, 403);

    // Undangan yang diganti tidak berlaku lagi.
    const reissued = await boss.act(p.id, { type: "invite" });
    assert.equal(reissued.status, 200);
    const secondInvite = reissued.data.inviteToken;
    const ownerToken = await googleToken(p.email);
    const staleRes = await call("/api/early-access/redeem/", {
      inviteToken,
      idToken: ownerToken,
      deviceId: "device_owner_00001",
    });
    assert.equal(staleRes.status, 410);

    // Undangan kadaluwarsa ditolak.
    await patch("registrations", p.id, { inviteExpiresAt: { timestampValue: "2020-01-01T00:00:00Z" } });
    const expiredRes = await call("/api/early-access/redeem/", {
      inviteToken: secondInvite,
      idToken: ownerToken,
      deviceId: "device_owner_00001",
    });
    assert.equal(expiredRes.status, 410);

    // Terbitkan ulang dan tukarkan dengan akun yang cocok.
    const freshInvite = (await boss.act(p.id, { type: "invite" })).data.inviteToken;
    const okRes = await call("/api/early-access/redeem/", {
      inviteToken: freshInvite,
      idToken: ownerToken,
      deviceId: "device_owner_00001",
      researchConsent: true,
    });
    assert.equal(okRes.status, 200, okRes.text);
    assert.equal(okRes.data.status, "activated");
    assert.equal(okRes.data.activeDeviceId, "device_owner_00001");
    assert.equal(okRes.data.entitlement.synced, true);

    // Dokumen beta_access tertulis dengan status active tanpa email/nama.
    const entitlements = await stored("beta_access");
    assert.equal(entitlements.length, 1);
    assert.equal(entitlements[0].fields.status.stringValue, "active");
    assert.equal(entitlements[0].fields.activeDeviceId.stringValue, "device_owner_00001");
    assert.ok(!entitlements[0].raw.includes(p.email), "beta_access tidak boleh memuat email");
    assert.ok(!entitlements[0].raw.includes("Sari"), "beta_access tidak boleh memuat nama");

    // Penukaran ulang kode yang sama ditolak.
    const reuseRes = await call("/api/early-access/redeem/", {
      inviteToken: freshInvite,
      idToken: ownerToken,
      deviceId: "device_owner_00002",
    });
    assert.equal(reuseRes.status, 410);
  });

  test("ganti perangkat sah, penangguhan, pemulihan, dan pencabutan langsung tersinkron ke beta_access", async () => {
    await wipe();
    const p = await person("verified");
    const inviteToken = (await boss.act(p.id, { type: "status", from: "approved", to: "invited" })).data.inviteToken;
    const ownerToken = await googleToken(p.email);
    assert.equal(
      (await call("/api/early-access/redeem/", { inviteToken, idToken: ownerToken, deviceId: "device_alpha_00001" })).status,
      200
    );

    // Penggantian perangkat yang sah dengan reauth terbaru berhasil.
    const freshOwnerToken = await googleToken(p.email);
    const swap = await call("/api/early-access/device/", {
      idToken: freshOwnerToken,
      deviceId: "device_beta_000002",
    });
    assert.equal(swap.status, 200, swap.text);
    assert.equal((await stored("beta_access"))[0].fields.activeDeviceId.stringValue, "device_beta_000002");

    // Admin mereset perangkat -> activeDeviceId menjadi null.
    const reset = await boss.act(p.id, { type: "reset_device" });
    assert.equal(reset.status, 200, reset.text);
    assert.equal((await stored("beta_access"))[0].fields.activeDeviceId.nullValue, null);

    // Tangguhkan sementara (suspended): kursi tetap ditahan, beta_access -> suspended.
    const susp = await boss.act(p.id, { type: "status", from: "activated", to: "suspended" });
    assert.equal(susp.status, 200);
    assert.equal(await quotaNow(), 1);
    assert.equal((await stored("beta_access"))[0].fields.status.stringValue, "suspended");

    // Pemulihan peserta sah (suspended -> activated): beta_access -> active lagi.
    const restored = await boss.act(p.id, { type: "status", from: "suspended", to: "activated" });
    assert.equal(restored.status, 200);
    assert.equal((await stored("beta_access"))[0].fields.status.stringValue, "active");

    // Pencabutan akses (activated -> revoked): beta_access -> revoked.
    const revoked = await boss.act(p.id, { type: "status", from: "activated", to: "revoked" });
    assert.equal(revoked.status, 200);
    assert.equal((await stored("beta_access"))[0].fields.status.stringValue, "revoked");
  });

  test("peserta ke-31 ditolak saat kuota 30 kursi penuh", async () => {
    await wipe();
    assert.equal((await boss.quota({ total: 30, capacity: { "batch-1": 10, "batch-2": 20 } })).status, 200);
    for (let i = 0; i < 30; i++) {
      const p = await person("pending_review");
      const cohort = i < 10 ? "batch-1" : "batch-2";
      const res = await boss.act(p.id, { type: "status", from: "pending_review", to: "approved", cohort });
      assert.equal(res.status, 200, `peserta #${i + 1} gagal disetujui: ${res.text}`);
    }
    assert.equal(await quotaNow(), 30);

    const p31 = await person("pending_review");
    const res31 = await boss.act(p31.id, { type: "status", from: "pending_review", to: "approved", cohort: "batch-2" });
    assert.equal(res31.status, 409, "peserta ke-31 harus ditolak saat kuota 30 penuh");
    assert.equal(await quotaNow(), 30);
  });
});

test("telemetri bebas-PII, target beta, riset UX, dan permintaan hapus akun", async () => {
  await wipe();
  // Kirim event dengan campuran field sah dan field sensitif (harus dibuang).
  const telRes = await call("/api/telemetry/events/", {
    events: [
      {
        event: "onboarding_completed",
        platform: "pwa_ios",
        app_version: "1.0.0+1",
        research_id: "r_tester_beta_0001",
        occurred_at: Date.now(),
        params: { duration_bucket: "30s_1m", amount: 999000, email: "bocor@contoh.test" },
      },
      {
        event: "transaction_created",
        platform: "pwa_ios",
        app_version: "1.0.0+1",
        research_id: "r_tester_beta_0001",
        occurred_at: Date.now(),
        params: { method: "receipt", description: "rahasia beli kopi", balance: 5000000 },
      },
      {
        event: "transaction_created",
        platform: "pwa_ios",
        app_version: "1.0.0+1",
        research_id: "r_tester_beta_0001",
        occurred_at: Date.now(),
        params: { method: "receipt" },
      },
      {
        event: "split_bill_created",
        platform: "pwa_ios",
        app_version: "1.0.0+1",
        research_id: "r_tester_beta_0001",
        occurred_at: Date.now(),
        params: {},
      },
      {
        event: "share_card_shared",
        platform: "pwa_ios",
        app_version: "1.0.0+1",
        research_id: "r_tester_beta_0001",
        occurred_at: Date.now(),
        params: { channel: "ig_story" },
      },
      {
        event: "unknown_evil_event",
        platform: "pwa_ios",
        research_id: "r_tester_beta_0001",
      },
    ],
  });
  assert.equal(telRes.status, 200, telRes.text);
  assert.equal(telRes.data.accepted, 5);

  const storedResearch = await stored("researchUsers");
  const researchUsers = JSON.stringify(storedResearch);
  assert.ok(researchUsers.includes("r_tester_beta_0001"));
  assert.ok(!researchUsers.includes("999000"), "nominal tidak boleh masuk telemetri");
  assert.ok(!researchUsers.includes("bocor@contoh.test"), "email tidak boleh masuk telemetri");
  assert.ok(!researchUsers.includes("rahasia"), "deskripsi tidak boleh masuk telemetri");
  const userDoc = storedResearch.find((d) => d.id === "r_tester_beta_0001");
  assert.equal(userDoc.fields.totalEvents.integerValue, "5");
  assert.equal(userDoc.fields.methodCounts.mapValue.fields.receipt.integerValue, "2");
  assert.equal(userDoc.fields.eventCounts.mapValue.fields.split_bill_created.integerValue, "1");
  assert.equal(userDoc.fields.eventCounts.mapValue.fields.share_card_shared.integerValue, "1");

  const cicaHtml = await call("/cica/", null, { method: "GET", headers: { Cookie: cookie } });
  assert.equal(cicaHtml.status, 200);
  assert.ok(cicaHtml.text.includes("Analitik User"));

  // Update target beta butuh admin.
  assert.equal((await call("/api/cica/targets/", { onboardingPct: 85 })).status, 401);
  const targetRes = await call(
    "/api/cica/targets/",
    {
      onboardingPct: 85,
      firstTransactionPct: 75,
      d1RetentionPct: 60,
      d7RetentionPct: 40,
      d14RetentionPct: 30,
      maxConfirmedIncidents: 0,
    },
    { headers: { Cookie: cookie } }
  );
  assert.equal(targetRes.status, 200, targetRes.text);
  assert.equal(targetRes.data.targets.onboardingPct, 85);

  // Catatan riset UX butuh admin.
  assert.equal((await call("/api/cica/research/", { action: "create", summary: "tes" })).status, 401);
  const uxRes = await call(
    "/api/cica/research/",
    { action: "create", participantRef: "P-01", type: "feedback", severity: "medium", feature: "receipt", summary: "Scan cepat" },
    { headers: { Cookie: cookie } }
  );
  assert.equal(uxRes.status, 200, uxRes.text);
  assert.equal(uxRes.data.item.status, "open");

  // Halaman publik hapus akun menerima permintaan tanpa bocor PII di auditLog.
  const delRes = await call("/api/account/delete-request/", {
    email: "cabut@contoh.test",
    reason: "Akses beta dicabut",
    website: "",
  });
  assert.equal(delRes.status, 200, delRes.text);
  assert.ok(typeof delRes.data.requestId === "string" && delRes.data.requestId.length > 5);
  assert.ok(!JSON.stringify(await stored("auditLog")).includes("cabut@contoh.test"));
});

describe("otorisasi perangkat nyata (Auth Emulator) & penghapusan akun menyeluruh", () => {
  const AUTH = `http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}`;

  function decodeJwtPayload(jwt) {
    const [, payload] = jwt.split(".");
    return JSON.parse(Buffer.from(payload, "base64url").toString("utf8"));
  }

  async function signInGoogleSession(email) {
    const claims = JSON.stringify({ sub: `g-${email}`, email, email_verified: true });
    const res = await fetch(`${AUTH}/identitytoolkit.googleapis.com/v1/accounts:signInWithIdp?key=x`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        postBody: `id_token=${encodeURIComponent(claims)}&providerId=google.com`,
        requestUri: "http://localhost",
        returnSecureToken: true,
      }),
    }).then((r) => r.json());
    if (!res.idToken) throw new Error(JSON.stringify(res));
    return res; // { idToken, refreshToken, localId }
  }

  async function signInWithCustomToken(customToken) {
    const res = await fetch(`${AUTH}/identitytoolkit.googleapis.com/v1/accounts:signInWithCustomToken?key=x`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ token: customToken, returnSecureToken: true }),
    }).then((r) => r.json());
    if (!res.idToken) throw new Error(JSON.stringify(res));
    return res;
  }

  async function refreshSession(refreshToken) {
    const response = await fetch(`${AUTH}/securetoken.googleapis.com/v1/token?key=x`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ grant_type: "refresh_token", refresh_token: refreshToken }),
    });
    return { status: response.status, data: await response.json() };
  }

  async function useRules(path) {
    const content = readFileSync(new URL(path, import.meta.url), "utf8");
    const url = `http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${process.env.GCLOUD_PROJECT}:securityRules`;
    const res = await fetch(url, {
      method: "PUT", headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ rules: { files: [{ name: "firestore.rules", content }] } }),
    });
    assert.equal(res.status, 200, await res.text());
  }

  async function checkFinance(token, expected) {
    const uid = decodeJwtPayload(token).sub;
    const res = await fetch(`${DOCUMENTS}/users/${uid}`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    assert.equal(res.status, expected, await res.text());
  }

  test("token refresh, sesi serentak, ganti perangkat dengan customToken, pencabutan, dan batas jujur klaim akun", async (t) => {
    await useRules("../../../rupopi-mobile/firestore.rules");
    t.after(() => useRules("../firestore.rules"));
    await wipe();
    const p = await person("verified");
    const inv = await boss.act(p.id, { type: "status", from: "approved", to: "invited" });
    assert.equal(inv.status, 200);

    // 1. Perangkat A & Perangkat B sama-sama login ke akun yang sama (sesi serentak).
    const devAInitial = await signInGoogleSession(p.email);
    const devBInitial = await signInGoogleSession(p.email);
    assert.equal(devAInitial.localId, devBInitial.localId);

    // 2. Perangkat A menukar kode undangan -> menerima customToken segar.
    const redeemRes = await call("/api/early-access/redeem/", {
      inviteToken: inv.data.inviteToken,
      idToken: devAInitial.idToken,
      deviceId: "device_alpha_00000001",
    });
    assert.equal(redeemRes.status, 200, redeemRes.text);
    assert.ok(typeof redeemRes.data.customToken === "string" && redeemRes.data.customToken.length > 20);

    const devAActive = await signInWithCustomToken(redeemRes.data.customToken);
    const devAClaims = decodeJwtPayload(devAActive.idToken);
    assert.equal(devAClaims.activeDeviceId, "device_alpha_00000001");
    assert.equal(devAClaims.betaAccess, true);
    assert.ok(devAClaims.sessionId);
    await patch("users", devAInitial.localId, { fullName: { stringValue: "Sari" } });
    await checkFinance(devAActive.idToken, 200);
    await checkFinance(devBInitial.idToken, 403);
    const simultaneous = await refreshSession(devBInitial.refreshToken);
    assert.equal(simultaneous.status, 200);
    await checkFinance(simultaneous.data.id_token, 403);

    // Tunggu > 1 detik karena `tokensValidAfterTime` Firebase Auth beresolusi detik bulat.
    await new Promise((r) => setTimeout(r, 1100));

    // 3. Perangkat B memindahkan perangkat aktif -> refresh token A dicabut,
    //    tetapi Perangkat B mendapat customToken segar sehingga tidak ikut terputus!
    const swapRes = await call("/api/early-access/device/", {
      idToken: devBInitial.idToken,
      deviceId: "device_beta_00000002",
    });
    assert.equal(swapRes.status, 200, swapRes.text);
    assert.ok(typeof swapRes.data.customToken === "string" && swapRes.data.customToken.length > 20);

    // ID token lama Perangkat A ditolak oleh verifikasi `checkRevoked = true` server (401),
    // DAN membawa klaim basi `device_alpha_00000001` != `device_beta_00000002` (ditolak Firestore Rules).
    const devAStaleApiCall = await call("/api/early-access/device/", {
      idToken: devAActive.idToken,
      deviceId: "device_alpha_00000001",
    });
    assert.equal(devAStaleApiCall.status, 401, "ID token perangkat lama harus ditolak pasca revokeRefreshTokens");
    assert.equal(decodeJwtPayload(devAActive.idToken).activeDeviceId, "device_alpha_00000001");

    // Uji refresh token perangkat lama di Auth Emulator (catat perilaku aktual emulator).
    const devARefresh = await refreshSession(devAActive.refreshToken);
    console.log("Refresh sesi lama", devARefresh.status);
    await checkFinance(devAActive.idToken, 403);
    if (devARefresh.status === 200) await checkFinance(devARefresh.data.id_token, 403);

    // Perangkat B memakai customToken baru -> berhasil login DAN refresh token barunya valid!
    const devBActive = await signInWithCustomToken(swapRes.data.customToken);
    const devBClaims = decodeJwtPayload(devBActive.idToken);
    assert.equal(devBClaims.activeDeviceId, "device_beta_00000002");
    const betaDoc = (await stored("beta_access")).find((d) => d.id === devBInitial.localId);
    assert.equal(betaDoc.fields.activeDeviceId.stringValue, "device_beta_00000002");
    assert.ok(Number(betaDoc.fields.sessionMinAuthTime.integerValue) <= devBClaims.auth_time);

    const devBRefresh = await refreshSession(devBActive.refreshToken);
    assert.equal(devBRefresh.status, 200, "refresh token baru perangkat B harus tetap hidup");

    assert.notEqual(devAClaims.sessionId, devBClaims.sessionId);
    await checkFinance(devBActive.idToken, 200);
    await checkFinance(devBRefresh.data.id_token, 200);
    const app = initializeApp({ apiKey: "demo", projectId: process.env.GCLOUD_PROJECT }, "reauth");
    t.after(() => deleteApp(app));
    const auth = getAuth(app);
    connectAuthEmulator(auth, AUTH, { disableWarnings: true });
    const credential = GoogleAuthProvider.credential(JSON.stringify({
      sub: `g-${p.email}`, email: p.email, email_verified: true,
    }));
    const { user } = await signInWithCredential(auth, credential);
    assert.equal(user.uid, devBInitial.localId);
    const direct = await user.getIdToken();
    assert.equal(decodeJwtPayload(direct).sessionId, undefined);
    await checkFinance(direct, 403);
    await reauthenticateWithCredential(user, credential);
    const reauthenticated = await user.getIdToken(true);
    await checkFinance(reauthenticated, 403);
    const rebound = await call("/api/early-access/device/", {
      idToken: reauthenticated, deviceId: "device_beta_00000002",
    });
    assert.equal(rebound.status, 200, rebound.text);
    const replacement = await signInWithCustomToken(rebound.data.customToken);
    await checkFinance(replacement.idToken, 200);
    await checkFinance(devBActive.idToken, 403);

    // 5. Pencabutan akses (revoked) -> tunggu >1 detik lalu pastikan verifikasi server (checkRevoked) menolak token B.
    await new Promise((r) => setTimeout(r, 1100));
    const revokeRes = await boss.act(p.id, { type: "status", from: "activated", to: "revoked" });
    assert.equal(revokeRes.status, 200);
    await checkFinance(replacement.idToken, 403);
    await checkFinance(devBActive.idToken, 403);
    await checkFinance(devBRefresh.data.id_token, 403);
    const devBAfterRevoke = await call("/api/early-access/device/", {
      idToken: devBActive.idToken,
      deviceId: "device_beta_00000002",
    });
    assert.equal(devBAfterRevoke.status, 401, "ID token perangkat B harus langsung ditolak saat akses dicabut");
  });

  test("hapus akun mandiri oleh peserta yang dicabut menghapus /users/{uid}/meta/summary, beta_access, telemetri, & Auth; purgeExpired bersihkan telemetri kadaluarsa", async () => {
    await wipe();
    const p = await person("verified");
    const inv = await boss.act(p.id, { type: "status", from: "approved", to: "invited" });
    const session = await signInGoogleSession(p.email);
    const uid = session.localId;

    assert.equal(
      (
        await call("/api/early-access/redeem/", {
          inviteToken: inv.data.inviteToken,
          idToken: session.idToken,
          deviceId: "device_delete_000001",
        })
      ).status,
      200
    );

    // Isi data keuangan (/users/{uid}, /transactions/t1, /meta/summary) + telemetri pseudonim.
    await patch("users", uid, { fullName: { stringValue: "Sari" } });
    await patch(`users/${uid}/transactions`, "t1", { id: { stringValue: "t1" } });
    await patch(`users/${uid}/meta`, "summary", { schemaVersion: { integerValue: "2" } });
    await patch(`users/${uid}/meta`, "other", { schemaVersion: { integerValue: "2" } });
    await patch("wallet_invites", "invite1", { createdBy: { stringValue: uid } });
    await patch("shared_wallets", "shared", {
      ownerId: { stringValue: uid },
      memberIds: { arrayValue: { values: [{ stringValue: uid }, { stringValue: "other" }] } },
      members: { mapValue: { fields: {
        [uid]: { mapValue: { fields: { name: { stringValue: "Sari" } } } },
      } } },
    });
    await patch("shared_wallets/shared/entries", "entry", {
      createdBy: { stringValue: uid }, amount: { integerValue: "10000" },
    });
    await call("/api/telemetry/events/", {
      events: [
        {
          event: "sync_failed",
          platform: "pwa_ios",
          research_id: "r_delete_me_000001",
          occurred_at: Date.now(),
        },
        {
          event: "sync_failed",
          platform: "pwa_ios",
          research_id: "r_expired_000002",
          occurred_at: Date.now(),
          params: { error_code: "offline" },
        },
      ],
    });

    // Admin mencabut akses beta peserta lebih dulu!
    assert.equal((await boss.act(p.id, { type: "status", from: "activated", to: "revoked" })).status, 200);

    // Peserta yang dicabut tetap dapat menghapus seluruh akun & datanya setelah re-auth segar.
    const freshSession = await signInGoogleSession(p.email);
    const selfDel = await call("/api/account/delete-self/", {
      idToken: freshSession.idToken,
      researchId: "r_delete_me_000001",
    });
    assert.equal(selfDel.status, 200, selfDel.text);
    assert.equal(selfDel.data.erasedRegistration, true);
    assert.equal(selfDel.data.deletedTelemetry, true);
    assert.equal(selfDel.data.finance.deletedBetaAccess, true);
    assert.equal(selfDel.data.finance.deletedAuthUser, true);
    assert.ok(selfDel.data.finance.deletedFinanceDocs >= 3);

    // Pastikan seluruh jejak benar-benar hilang dari Firestore.
    assert.equal((await stored(`users/${uid}/meta`)).length, 0);
    assert.equal((await stored("wallet_invites")).length, 0);
    const [shared] = await stored("shared_wallets");
    assert.equal(shared.fields.ownerId.stringValue, "other");
    assert.ok(!shared.raw.includes(uid));
    const [entry] = await stored("shared_wallets/shared/entries");
    assert.equal(entry.fields.amount.integerValue, "10000");
    assert.ok(entry.fields.createdBy.stringValue.startsWith("deleted_"));
    assert.ok(!(await stored("registrations")).some(d => d.raw.includes(uid)));
    assert.ok(!(await stored("telemetryErrors")).some(d => d.raw.includes("r_delete_me_000001")));
    assert.equal((await stored(`users/${uid}/transactions`)).length, 0);
    assert.equal((await stored("beta_access")).filter((d) => d.id === uid).length, 0);
    assert.equal((await stored("researchUsers")).filter((d) => d.id === "r_delete_me_000001").length, 0);

    // Uji admin menyelesaikan permintaan hapus akun via web (/hapus-akun).
    const p2 = await person("verified");
    const inv2 = await boss.act(p2.id, { type: "status", from: "approved", to: "invited" });
    const s2 = await signInGoogleSession(p2.email);
    assert.equal(
      (await call("/api/early-access/redeem/", { inviteToken: inv2.data.inviteToken, idToken: s2.idToken })).status,
      200
    );
    await patch(`users/${s2.localId}/meta`, "summary", { schemaVersion: { integerValue: "2" } });

    const webReq = await call("/api/account/delete-request/", {
      email: p2.email,
      reason: "Hapus lewat web",
      website: "",
    });
    assert.equal(webReq.status, 200);

    // Tanpa sesi admin harus ditolak (401).
    assert.equal((await call(`/api/cica/deletion-requests/${webReq.data.requestId}/`, {})).status, 401);
    assert.equal((await call(`/api/cica/deletion-requests/${webReq.data.requestId}/`, {},
      { headers: { Cookie: cookie } })).status, 409);
    const done = await call(
      `/api/cica/deletion-requests/${webReq.data.requestId}/`,
      { verifiedEmail: p2.email },
      { headers: { Cookie: cookie } }
    );
    assert.equal(done.status, 200, done.text);
    assert.equal(done.data.erasedRegistration, true);
    assert.equal(done.data.finance.deletedBetaAccess, true);
    assert.equal(done.data.finance.deletedAuthUser, true);
    assert.equal((await stored(`users/${s2.localId}/meta`)).length, 0);
    const completed = (await stored("deletionRequests")).find(d => d.id === webReq.data.requestId);
    assert.equal(completed.fields.emailHash, undefined);
    assert.equal(completed.fields.reason, undefined);
    assert.equal(completed.fields.emailHint, undefined);

    // Uji purgeExpired membersihkan researchUsers & telemetryErrors yang lewat masa simpan.
    const pastIso = new Date(Date.now() - 86_400_000).toISOString();
    await patch("researchUsers", "r_expired_000002", { purgeAfter: { timestampValue: pastIso } });
    const errs = await stored("telemetryErrors");
    assert.ok(errs.length >= 1);
    await patch("telemetryErrors", errs[0].id, { purgeAfter: { timestampValue: pastIso } });

    const purge = await call("/api/early-access/purge/", null, {
      method: "GET",
      headers: { Authorization: `Bearer ${process.env.CRON_SECRET}` },
    });
    assert.equal(purge.status, 200, purge.text);
    assert.ok(purge.data.researchUsers >= 1);
    assert.ok(purge.data.telemetryErrors >= 1);
  });
});

test("halaman publik terbuka dan tidak memuat tombol unduh", async () => {
  for (const path of [
    "/",
    "/privasi/",
    "/hapus-akun/",
    "/early-access/",
    "/early-access/privasi/",
    "/early-access/kelola/",
    "/early-access/verifikasi/",
  ]) {
    const page = await call(path, null, { method: "GET" });
    assert.equal(page.status, 200, path);
    assert.ok(!/>\s*Download/i.test(page.text), path);
  }
  const home = await call("/", null, { method: "GET" });
  assert.ok(home.text.includes("Daftar Early Access"));
  assert.ok(BASE.includes("localhost") || BASE.includes("127.0.0.1"));
});
