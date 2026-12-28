import { after, before, beforeEach, describe, test } from "node:test";
import { assertFails, assertSucceeds } from "@firebase/rules-unit-testing";
import {
  collection,
  deleteDoc,
  deleteField,
  doc,
  getDoc,
  getDocs,
  increment,
  serverTimestamp,
  setDoc,
  updateDoc,
  writeBatch,
} from "firebase/firestore";
import {
  bill,
  budget,
  contribution,
  goal,
  profile,
  transaction,
  wallet,
} from "./data.mjs";
import { openTestEnvironment } from "./setup.mjs";

let env;
let mine;
let stranger;
let guest;

before(async () => (env = await openTestEnvironment()));
after(() => env?.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  mine = env.authenticatedContext("avi").firestore();
  stranger = env.authenticatedContext("eve").firestore();
  guest = env.unauthenticatedContext().firestore();
  await setDoc(doc(mine, "users/avi"), profile());
  await setDoc(doc(mine, "users/avi/wallets/w1"), wallet("w1"));
  await setDoc(doc(mine, "users/avi/transactions/t1"), transaction("t1"));
  await setDoc(doc(mine, "users/avi/savings_goals/g1"), goal("g1"));
});

describe("data orang lain", () => {
  const paths = [
    "users/avi",
    "users/avi/wallets/w1",
    "users/avi/transactions/t1",
    "users/avi/savings_goals/g1",
  ];

  test("tidak bisa dibaca, dengan atau tanpa akun", async () => {
    for (const path of paths) {
      await assertSucceeds(getDoc(doc(mine, path)));
      await assertFails(getDoc(doc(stranger, path)));
      await assertFails(getDoc(doc(guest, path)));
    }
  });

  test("tidak bisa didaftar", async () => {
    for (const db of [stranger, guest]) {
      await assertFails(getDocs(collection(db, "users/avi/transactions")));
      await assertFails(getDocs(collection(db, "users/avi/wallets")));
      await assertFails(getDocs(collection(db, "users")));
    }
  });

  test("tidak bisa ditulis atau dihapus", async () => {
    for (const db of [stranger, guest]) {
      await assertFails(
        setDoc(doc(db, "users/avi/transactions/t2"), transaction("t2")),
      );
      await assertFails(
        updateDoc(doc(db, "users/avi/wallets/w1"), {
          balance: 0,
          updatedAt: serverTimestamp(),
        }),
      );
      for (const path of paths) await assertFails(deleteDoc(doc(db, path)));
    }
  });

  test("koleksi yang tidak dikenal selalu tertutup", async () => {
    await assertFails(setDoc(doc(mine, "apa_saja/x"), { a: 1 }));
    await assertFails(setDoc(doc(mine, "users/avi/lainnya/x"), { a: 1 }));
  });
});

describe("profil", () => {
  test("paket tidak bisa dinaikkan sendiri", async () => {
    const other = env.authenticatedContext("budi").firestore();
    await assertFails(
      setDoc(doc(other, "users/budi"), profile({ planTier: "pro" })),
    );
    const change = { planTier: "pro", updatedAt: serverTimestamp() };
    await assertFails(updateDoc(doc(mine, "users/avi"), change));
    await assertFails(
      updateDoc(doc(mine, "users/avi"), {
        planTier: deleteField(),
        updatedAt: serverTimestamp(),
      }),
    );
  });

  test("tanggal dibuat tidak bisa diubah", async () => {
    await assertFails(
      updateDoc(doc(mine, "users/avi"), {
        createdAt: new Date(2020, 0, 1),
        updatedAt: serverTimestamp(),
      }),
    );
  });
});

describe("isi dokumen yang aneh", () => {
  const save = (id, more) =>
    setDoc(doc(mine, `users/avi/transactions/${id}`), transaction(id, more));

  test("catatan biasa dan catatan dari struk diterima", async () => {
    await assertSucceeds(save("a"));
    await assertSucceeds(
      save("b", {
        isFromReceipt: true,
        discountAmount: 5000,
        receiptItems: [{ name: "Beras", quantity: 1, price: 70000 }],
        receiptRawText: "BERAS 70.000",
      }),
    );
  });

  test("nominal, jenis, dan teks yang tidak wajar ditolak", async () => {
    const wrong = [
      { amount: -1 },
      { amount: "25000" },
      { amount: 1e16 },
      { discountAmount: -5 },
      { type: "hadiah" },
      { title: "" },
      { title: "T".repeat(121) },
      { note: "x".repeat(501) },
      { receiptRawText: "x".repeat(8001) },
      { destinationWalletId: "w1" },
      { occurredAt: "kemarin" },
      { receiptItems: [{ name: 5, quantity: 1, price: 1 }] },
      { kolomAsing: true },
      { id: "beda" },
    ];
    for (const more of wrong) await assertFails(save("x", more));
  });

  test("dompet, budget, dan tagihan yang tidak masuk akal ditolak", async () => {
    const at = (path) => doc(mine, `users/avi/${path}`);
    await assertFails(setDoc(at("wallets/w2"), wallet("w2", { type: "emas" })));
    await assertFails(setDoc(at("wallets/w2"), wallet("w2", { balance: "0" })));
    await assertSucceeds(setDoc(at("budgets/b1"), budget("b1")));
    await assertFails(
      setDoc(at("budgets/b2"), budget("b2", { monthKey: "2026-13" })),
    );
    await assertFails(
      setDoc(at("budgets/b2"), budget("b2", { limitAmount: 0 })),
    );
    await assertSucceeds(setDoc(at("bills_debts/i1"), bill("i1")));
    await assertFails(
      setDoc(at("bills_debts/i2"), bill("i2", { status: "paid" })),
    );
    await assertFails(
      setDoc(at("bills_debts/i2"), bill("i2", { paidAmount: 999999 })),
    );
  });

  test("tagihan yang sudah lunas tidak bisa kembali belum lunas", async () => {
    const ref = doc(mine, "users/avi/bills_debts/i1");
    await setDoc(ref, bill("i1"));
    await assertSucceeds(
      updateDoc(ref, {
        status: "paid",
        paidAmount: 250000,
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(ref, {
        status: "pending",
        paidAmount: 0,
        updatedAt: serverTimestamp(),
      }),
    );
  });
});

describe("tulisan yang dikirim aplikasi", () => {
  test("mencatat sekaligus menggeser saldo", async () => {
    const batch = writeBatch(mine);
    batch.set(doc(mine, "users/avi/transactions/t2"), transaction("t2"));
    batch.update(doc(mine, "users/avi/wallets/w1"), {
      balance: increment(-25000),
      updatedAt: serverTimestamp(),
    });
    await assertSucceeds(batch.commit());
  });

  test("kalau catatannya ditolak, saldonya juga tidak berubah", async () => {
    const ref = doc(mine, "users/avi/wallets/w1");
    const batch = writeBatch(mine);
    batch.update(ref, {
      balance: increment(-1),
      updatedAt: serverTimestamp(),
    });
    batch.set(
      doc(mine, "users/avi/transactions/t2"),
      transaction("t2", { amount: -1 }),
    );
    await assertFails(batch.commit());
    const { balance } = (await getDoc(ref)).data();
    if (balance !== 100000) throw new Error(`Saldo berubah: ${balance}`);
  });

  test("menabung: target, setoran, catatan, dan saldo sekali kirim", async () => {
    const goalRef = doc(mine, "users/avi/savings_goals/g1");
    const batch = writeBatch(mine);
    batch.set(
      doc(mine, "users/avi/transactions/t2"),
      transaction("t2", { type: "savings", categoryId: "savings_out" }),
    );
    batch.update(doc(mine, "users/avi/wallets/w1"), {
      balance: increment(-50000),
      updatedAt: serverTimestamp(),
    });
    batch.update(goalRef, {
      currentAmount: increment(50000),
      updatedAt: serverTimestamp(),
    });
    batch.set(
      doc(mine, "users/avi/savings_goals/g1/contributions/c1"),
      contribution("c1", "g1"),
    );
    await assertSucceeds(batch.commit());
  });

  test("setoran ke target yang tidak ada ditolak", async () => {
    await assertFails(
      setDoc(
        doc(mine, "users/avi/savings_goals/hilang/contributions/c1"),
        contribution("c1", "hilang"),
      ),
    );
  });

  test("menghapus target beserta setorannya, lalu seluruh akun", async () => {
    await setDoc(
      doc(mine, "users/avi/savings_goals/g1/contributions/c1"),
      contribution("c1", "g1"),
    );
    const batch = writeBatch(mine);
    batch.delete(doc(mine, "users/avi/savings_goals/g1/contributions/c1"));
    batch.delete(doc(mine, "users/avi/savings_goals/g1"));
    batch.delete(doc(mine, "users/avi/wallets/w1"));
    batch.delete(doc(mine, "users/avi/transactions/t1"));
    batch.delete(doc(mine, "users/avi"));
    await assertSucceeds(batch.commit());
  });
});
