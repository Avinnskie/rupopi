// Uji beban untuk emulator di laptop. Angkanya berguna untuk mencari kesalahan
// saat ramai dan membandingkan dua versi, BUKAN bukti kemampuan server asli.
//
//   npm run beban            5, 25, 50, 100, lalu 250 pengguna
//   PENGGUNA=5,25 npm run beban
import {
  collection,
  doc,
  getDoc,
  getDocs,
  increment,
  serverTimestamp,
  setDoc,
  writeBatch,
} from "firebase/firestore";
import { member, sharedWallet, transaction, wallet } from "./data.mjs";
import { openTestEnvironment, seedBetaAccess } from "./setup.mjs";

const sizes = (process.env.PENGGUNA ?? "5,25,50,100,250").split(",").map(Number);
const ENTRIES_PER_USER = 5;
const MEMBERS_PER_HOME = 5;

const env = await openTestEnvironment();
let samples;
let errors;
let ops;

async function measure(name, run) {
  const start = performance.now();
  try {
    await run();
  } catch (error) {
    errors.push(`${name}: ${error.code ?? error.message}`);
    return;
  }
  (samples[name] ??= []).push(performance.now() - start);
}

const percentile = (values, p) => {
  const sorted = values.toSorted((a, b) => a - b);
  return sorted[Math.ceil(sorted.length * p) - 1].toFixed(0);
};

function save(db, entryPath, walletPath, data) {
  const batch = writeBatch(db);
  batch.set(doc(db, entryPath), data);
  batch.update(doc(db, walletPath), {
    balance: increment(-1000),
    updatedAt: serverTimestamp(),
  });
  ops.writes += 2;
  return batch.commit();
}

async function user(i) {
  const uid = `u${i}`;
  await seedBetaAccess(env, uid);
  const home = `shared_wallets/h${Math.floor(i / MEMBERS_PER_HOME)}`;
  const db = env.authenticatedContext(uid).firestore();
  const mine = `users/${uid}`;
  ops.writes++;
  await setDoc(doc(db, `${mine}/wallets/w1`), wallet("w1", { balance: 0 }));

  for (let n = 0; n < ENTRIES_PER_USER; n++) {
    const id = `${uid}-${n}`;
    await measure("mencatat sendiri", () =>
      save(
        db,
        `${mine}/transactions/${id}`,
        `${mine}/wallets/w1`,
        transaction(id, { amount: 1000 }),
      ),
    );
    await measure("mencatat bersama", () =>
      save(
        db,
        `${home}/entries/${id}`,
        home,
        transaction(id, {
          amount: 1000,
          walletId: home.split("/")[1],
          createdBy: uid,
        }),
      ),
    );
  }
  await measure("membuka aplikasi", async () => {
    const snaps = await Promise.all(
      ["wallets", "transactions"].map((c) =>
        getDocs(collection(db, `${mine}/${c}`)),
      ),
    );
    ops.reads += snaps.reduce((sum, s) => sum + Math.max(s.size, 1), 0);
  });
}

for (const size of sizes) {
  await env.clearFirestore();
  samples = {};
  errors = [];
  ops = { reads: 0, writes: 0 };
  const homes = Math.ceil(size / MEMBERS_PER_HOME);

  await env.withSecurityRulesDisabled(async (context) => {
    for (let h = 0; h < homes; h++) {
      const ids = Array.from(
        { length: Math.min(MEMBERS_PER_HOME, size - h * MEMBERS_PER_HOME) },
        (_, k) => `u${h * MEMBERS_PER_HOME + k}`,
      );
      await setDoc(
        doc(context.firestore(), `shared_wallets/h${h}`),
        sharedWallet(`h${h}`, ids[0], {
          balance: 0,
          memberIds: ids,
          members: Object.fromEntries(ids.map((id) => [id, member(id)])),
        }),
      );
    }
  });

  const start = performance.now();
  await Promise.all(Array.from({ length: size }, (_, i) => user(i)));
  const seconds = (performance.now() - start) / 1000;

  // Saldo akhir harus sama dengan jumlah catatannya, sekecil apa pun bedanya.
  let wrong = 0;
  await env.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    for (let h = 0; h < homes; h++) {
      const path = `shared_wallets/h${h}`;
      const saved = await getDocs(collection(db, `${path}/entries`));
      const { balance } = (await getDoc(doc(db, path))).data();
      if (balance !== -1000 * saved.size) wrong++;
    }
  });

  const attempts = size * (ENTRIES_PER_USER * 2 + 1);
  console.log(`\n${size} pengguna bersamaan, ${seconds.toFixed(1)} detik`);
  console.table(
    Object.fromEntries(
      Object.entries(samples).map(([name, values]) => [
        name,
        {
          kali: values.length,
          "p50 (ms)": percentile(values, 0.5),
          "p95 (ms)": percentile(values, 0.95),
        },
      ]),
    ),
  );
  console.log(
    `Gagal ${errors.length} dari ${attempts}. Saldo meleset ${wrong} dari ` +
      `${homes} dompet bersama. Baca ${ops.reads}, tulis ${ops.writes}.`,
  );
  for (const line of new Set(errors)) console.log("  ", line);
}

await env.cleanup();
