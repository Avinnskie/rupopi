import { after, before, beforeEach, describe, test } from "node:test";
import { assertFails, assertSucceeds } from "@firebase/rules-unit-testing";
import {
  arrayRemove,
  arrayUnion,
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  increment,
  query,
  serverTimestamp,
  setDoc,
  Timestamp,
  updateDoc,
  where,
  writeBatch,
} from "firebase/firestore";
import { invite, member, sharedWallet, transaction } from "./data.mjs";
import { openTestEnvironment, seedBetaUsers } from "./setup.mjs";

const HOME = "shared_wallets/home";
const CODE = "K7QM2XHD";

let env;
let avi;
let sinta;
let eve;

before(async () => (env = await openTestEnvironment()));
after(() => env?.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  await seedBetaUsers(env, ["avi", "sinta", "eve", "budi"]);
  avi = env.authenticatedContext("avi").firestore();
  sinta = env.authenticatedContext("sinta").firestore();
  eve = env.authenticatedContext("eve").firestore();
  await assertSucceeds(setDoc(doc(avi, HOME), sharedWallet("home", "avi")));
});

const makeCode = (code = CODE, more) =>
  setDoc(doc(avi, `wallet_invites/${code}`), invite("home", "avi", more));

function join(db, uid, { code = CODE, extra = {}, keepCode = false } = {}) {
  const batch = writeBatch(db);
  batch.update(doc(db, HOME), {
    memberIds: arrayUnion(uid),
    [`members.${uid}`]: member(uid),
    joinCode: code,
    updatedAt: serverTimestamp(),
    ...extra,
  });
  if (!keepCode) batch.delete(doc(db, `wallet_invites/${code}`));
  return batch.commit();
}

function record(db, uid, id, more = {}) {
  const batch = writeBatch(db);
  batch.set(
    doc(db, `${HOME}/entries/${id}`),
    transaction(id, { walletId: "home", createdBy: uid, ...more }),
  );
  batch.update(doc(db, HOME), {
    balance: increment(-25000),
    updatedAt: serverTimestamp(),
  });
  return batch.commit();
}

const remove = (db, uid) =>
  updateDoc(doc(db, HOME), {
    memberIds: arrayRemove(uid),
    [`members.${uid}.leftAt`]: serverTimestamp(),
    updatedAt: serverTimestamp(),
  });

async function addSinta() {
  await makeCode();
  await assertSucceeds(join(sinta, "sinta"));
}

async function addBudi() {
  await makeCode();
  const budi = env.authenticatedContext("budi").firestore();
  await assertSucceeds(join(budi, "budi"));
}

/// Dompet yang ramai: [active] anggota, [gone] mantan anggota, semua berfoto.
const PHOTO = `https://lh3.googleusercontent.com/a/${"ACg8ocKx".repeat(12)}=s96-c`;
async function fillHome(active, gone = 0) {
  const past = Timestamp.fromMillis(Date.now() - 24 * 3600 * 1000);
  const person = (more) => ({ name: "Nama", photoUrl: PHOTO, joinedAt: past, ...more });
  const memberIds = ["avi", ...Array.from({ length: active - 1 }, (_, i) => `a${i}`)];
  const members = Object.fromEntries(memberIds.map((uid) => [uid, person()]));
  for (let i = 0; i < gone; i++) members[`g${i}`] = person({ leftAt: past });
  await env.withSecurityRulesDisabled((context) =>
    setDoc(
      doc(context.firestore(), HOME),
      sharedWallet("home", "avi", { memberIds, members }),
    ),
  );
}

describe("orang luar", () => {
  test("tidak bisa membaca, mencatat, atau menghapus", async () => {
    await assertSucceeds(record(avi, "avi", "e1"));
    const guest = env.unauthenticatedContext().firestore();
    for (const db of [eve, guest]) {
      await assertFails(getDoc(doc(db, HOME)));
      await assertFails(getDoc(doc(db, `${HOME}/entries/e1`)));
      await assertFails(getDocs(collection(db, `${HOME}/entries`)));
      await assertFails(record(db, "eve", "e2"));
      await assertFails(deleteDoc(doc(db, `${HOME}/entries/e1`)));
      await assertFails(deleteDoc(doc(db, HOME)));
    }
  });

  test("hanya bisa mendaftar dompet miliknya sendiri", async () => {
    const all = collection(eve, "shared_wallets");
    await assertFails(getDocs(all));
    await assertFails(
      getDocs(query(all, where("memberIds", "array-contains", "avi"))),
    );
    await assertSucceeds(
      getDocs(query(all, where("memberIds", "array-contains", "eve"))),
    );
  });
});

describe("kode undangan", () => {
  test("hanya pemilik yang bisa membuat, dan tidak bisa didaftar", async () => {
    await assertFails(
      setDoc(doc(eve, `wallet_invites/${CODE}`), invite("home", "eve")),
    );
    await assertSucceeds(makeCode());
    await assertSucceeds(getDoc(doc(sinta, `wallet_invites/${CODE}`)));
    await assertFails(getDocs(collection(sinta, "wallet_invites")));
  });

  test("hanya berlaku satu kali", async () => {
    await addSinta();
    await assertFails(join(eve, "eve"));
  });

  test("harus dihabiskan, tidak bisa disimpan untuk orang lain", async () => {
    await makeCode();
    await assertFails(join(sinta, "sinta", { keepCode: true }));
  });

  test("kedaluwarsa, terlalu lama, atau ngawur ditolak", async () => {
    await env.withSecurityRulesDisabled(async (context) => {
      await setDoc(
        doc(context.firestore(), `wallet_invites/${CODE}`),
        invite("home", "avi", { expiresAt: Timestamp.fromMillis(1000) }),
      );
    });
    await assertFails(join(sinta, "sinta"));
    const nextWeek = Timestamp.fromMillis(Date.now() + 7 * 24 * 3600 * 1000);
    await assertFails(makeCode("AAAABBBB", { expiresAt: nextWeek }));
    await assertFails(join(sinta, "sinta", { code: "ZZZZZZZZ" }));
  });

  test("tidak bisa dipakai sambil mengambil alih dompet", async () => {
    await makeCode();
    for (const extra of [
      { ownerId: "sinta" },
      { balance: 0 },
      { name: "Punyaku" },
      { "members.avi.name": "X" },
      { memberIds: ["avi", "sinta", "eve"], "members.eve": member("eve") },
    ]) {
      await assertFails(join(sinta, "sinta", { extra }));
    }
    await assertSucceeds(join(sinta, "sinta"));
  });

  test("tidak bisa dipakai sambil mengeluarkan anggota lain", async () => {
    await addBudi();
    await makeCode();
    await assertFails(
      join(sinta, "sinta", { extra: { memberIds: ["avi", "sinta"] } }),
    );
  });

  test("buatan pemilik lama tidak berlaku lagi", async () => {
    await addBudi();
    await makeCode();
    await assertSucceeds(
      updateDoc(doc(avi, HOME), {
        memberIds: arrayRemove("avi"),
        "members.avi.leftAt": serverTimestamp(),
        ownerId: "budi",
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(join(sinta, "sinta"));
  });

  test("dompet ramai menerima orang ke-8, tidak ke-9", async () => {
    // Foto dan mantan anggota ikut diisi, karena Firestore juga membatasi
    // panjang pemeriksaan untuk setiap permintaan.
    await fillHome(7, 30);
    await makeCode();
    await assertSucceeds(
      join(sinta, "sinta", {
        extra: { "members.sinta": { ...member("Sinta"), photoUrl: PHOTO } },
      }),
    );
    await makeCode();
    await assertFails(join(eve, "eve"));
  });
});

describe("anggota", () => {
  test("mencatat atas nama sendiri, dan menghapus miliknya saja", async () => {
    await addSinta();
    await assertSucceeds(record(avi, "avi", "e1"));
    await assertSucceeds(record(sinta, "sinta", "e2"));
    await assertFails(record(sinta, "avi", "e3"));
    await assertFails(deleteDoc(doc(sinta, `${HOME}/entries/e1`)));
    await assertFails(deleteDoc(doc(avi, `${HOME}/entries/e2`)));
    await assertFails(
      updateDoc(doc(avi, `${HOME}/entries/e1`), { amount: 1 }),
    );
    await assertSucceeds(deleteDoc(doc(sinta, `${HOME}/entries/e2`)));
  });

  test("teks mentah struk dan kolom asing tidak ikut dibagikan", async () => {
    await assertFails(record(avi, "avi", "e1", { receiptRawText: "VISA" }));
    await assertFails(record(avi, "avi", "e1", { aneh: true }));
  });

  test("banyak catatan bersamaan, saldonya tetap tepat", async () => {
    await addSinta();
    await Promise.all(
      Array.from({ length: 10 }, (_, i) => [
        record(avi, "avi", `a${i}`),
        record(sinta, "sinta", `s${i}`),
      ]).flat(),
    );
    const { balance } = (await getDoc(doc(avi, HOME))).data();
    if (balance !== 1000000 - 20 * 25000) {
      throw new Error(`Saldo meleset: ${balance}`);
    }
  });

  test("tidak bisa menjadi pemilik atau mengeluarkan orang", async () => {
    await addSinta();
    await assertFails(
      updateDoc(doc(sinta, HOME), {
        ownerId: "sinta",
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(remove(sinta, "avi"));
    await assertFails(deleteDoc(doc(avi, HOME)));
    await addBudi();
    await assertFails(remove(sinta, "budi"));
  });

  test("hanya pemilik yang bisa mengganti nama dompet", async () => {
    await addSinta();
    const rename = (db) =>
      updateDoc(doc(db, HOME), {
        name: "Dapur",
        themeKey: "mint",
        updatedAt: serverTimestamp(),
      });
    await assertFails(rename(sinta));
    await assertSucceeds(rename(avi));
  });

  test("hanya bisa mengubah nama dan foto sendiri", async () => {
    await addSinta();
    const edit = (uid) =>
      updateDoc(doc(sinta, HOME), {
        [`members.${uid}.name`]: "Baru",
        [`members.${uid}.photoUrl`]: PHOTO,
        updatedAt: serverTimestamp(),
      });
    await assertFails(edit("avi"));
    await assertSucceeds(edit("sinta"));
  });

  test("dompet ramai tetap bisa mengeluarkan orang", async () => {
    await fillHome(8, 30);
    await assertSucceeds(remove(avi, "a3"));
  });

  test("yang dikeluarkan langsung kehilangan akses", async () => {
    await addSinta();
    await assertSucceeds(record(sinta, "sinta", "e1"));
    await assertSucceeds(remove(avi, "sinta"));
    await assertFails(getDoc(doc(sinta, HOME)));
    await assertFails(getDocs(collection(sinta, `${HOME}/entries`)));
    await assertFails(record(sinta, "sinta", "e2"));
    await assertFails(join(sinta, "sinta"));
    // Pemilik boleh merapikan catatan orang yang sudah keluar.
    await assertSucceeds(deleteDoc(doc(avi, `${HOME}/entries/e1`)));
  });

  test("mengosongkan dompet berisi banyak catatan sekali kirim", async () => {
    // Setiap penghapusan memeriksa daftar anggota, dan Firestore membatasi
    // pemeriksaan seperti itu dalam satu kiriman.
    const ids = Array.from({ length: 100 }, (_, i) => `e${i}`);
    await env.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      const batch = writeBatch(db);
      for (const id of ids) {
        batch.set(
          doc(db, `${HOME}/entries/${id}`),
          transaction(id, { walletId: "home", createdBy: "avi" }),
        );
      }
      await batch.commit();
    });
    const batch = writeBatch(avi);
    for (const id of ids) batch.delete(doc(avi, `${HOME}/entries/${id}`));
    await assertSucceeds(batch.commit());
    await assertSucceeds(deleteDoc(doc(avi, HOME)));
  });

  test("pemilik yang keluar menyerahkan dompet ke anggota", async () => {
    await addSinta();
    const leave = (heir) =>
      updateDoc(doc(avi, HOME), {
        memberIds: arrayRemove("avi"),
        "members.avi.leftAt": serverTimestamp(),
        ownerId: heir,
        updatedAt: serverTimestamp(),
      });
    await assertFails(leave("eve"));
    await assertSucceeds(leave("sinta"));
    await assertFails(getDoc(doc(avi, HOME)));
  });
});
