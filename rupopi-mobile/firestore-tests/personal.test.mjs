import { after, before, beforeEach, describe, test } from "node:test";
import { assertFails, assertSucceeds } from "@firebase/rules-unit-testing";
import {
  collection,
  deleteDoc,
  deleteField,
  doc,
  disableNetwork,
  enableNetwork,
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
  splitBill,
  transaction,
  wallet,
} from "./data.mjs";
import { openTestEnvironment, seedBetaUsers } from "./setup.mjs";

let env;
let mine;
let stranger;
let guest;

before(async () => (env = await openTestEnvironment()));
after(() => env?.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  await seedBetaUsers(env, ["avi", "eve", "budi"]);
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
  test("dua puluh dompet sekaligus, sebagian saldonya belum diisi", async () => {
    // Belum diisi ditandai di kolom nomor akhir, karena kolom baru ditolak.
    const batch = writeBatch(mine);
    for (let i = 0; i < 20; i++) {
      batch.set(
        doc(mine, `users/avi/wallets/baru${i}`),
        wallet(`baru${i}`, {
          name: `BCA ${i}`,
          type: "bank",
          accountSuffix: i % 2 ? "saldo-belum-isi" : "-",
          balance: 0,
          sortOrder: i,
        }),
      );
    }
    await assertSucceeds(batch.commit());

    const filling = writeBatch(mine);
    for (let i = 1; i < 20; i += 2) {
      filling.update(doc(mine, `users/avi/wallets/baru${i}`), {
        balance: 50000,
        accountSuffix: "-",
        updatedAt: serverTimestamp(),
      });
    }
    await assertSucceeds(filling.commit());
  });

  test("satu dompet ditolak, dompet lainnya juga tidak jadi", async () => {
    const batch = writeBatch(mine);
    batch.set(doc(mine, "users/avi/wallets/a"), wallet("a"));
    batch.set(doc(mine, "users/avi/wallets/b"), wallet("b", { name: "" }));
    await assertFails(batch.commit());
    const { size } = await getDocs(collection(mine, "users/avi/wallets"));
    if (size !== 1) throw new Error(`Ada ${size} dompet, seharusnya 1`);
  });

  test("mencatat sekaligus menggeser saldo", async () => {
    const batch = writeBatch(mine);
    batch.set(doc(mine, "users/avi/transactions/t2"), transaction("t2"));
    batch.update(doc(mine, "users/avi/wallets/w1"), {
      balance: increment(-25000),
      updatedAt: serverTimestamp(),
    });
    await assertSucceeds(batch.commit());
  });

  test("penulisan ulang dan pembalikan ganda ditolak bersama perubahan saldo", async () => {
    const ref = doc(mine, "users/avi/transactions/t1");
    const walletRef = doc(mine, "users/avi/wallets/w1");
    const apply = (remove) => {
      const batch = writeBatch(mine);
      if (remove) batch.delete(ref);
      else batch.set(ref, transaction("t1"));
      batch.update(walletRef, {
        balance: increment(remove ? 25000 : -25000),
        updatedAt: serverTimestamp(),
      });
      return batch.commit();
    };
    await assertFails(apply(false));
    const results = await Promise.allSettled([apply(true), apply(true)]);
    if (results.filter(r => r.status === "fulfilled").length !== 1) {
      throw new Error("Pembalikan harus terjadi tepat satu kali");
    }
    if ((await getDoc(walletRef)).data().balance !== 125000) throw new Error("Saldo salah");
  });

  test("antrean offline dan transaksi serentak menjaga saldo dan riwayat", async () => {
    const other = env.authenticatedContext("avi").firestore();
    const record = (db, id, amount) => {
      const batch = writeBatch(db);
      batch.set(doc(db, `users/avi/transactions/${id}`), transaction(id, { amount }));
      batch.update(doc(db, "users/avi/wallets/w1"), {
        balance: increment(-amount),
        updatedAt: serverTimestamp(),
      });
      return batch.commit();
    };
    await disableNetwork(mine);
    const queued = record(mine, "offline", 10000);
    await Promise.all([record(other, "b", 20000), record(other, "c", 30000)]);
    await enableNetwork(mine);
    await queued;
    const ledger = await getDocs(collection(other, "users/avi/transactions"));
    if (ledger.size !== 4) throw new Error("Riwayat tidak lengkap");
    const balance = (await getDoc(doc(other, "users/avi/wallets/w1"))).data().balance;
    if (balance !== 40000) throw new Error("Saldo tidak sesuai");
    await assertFails(record(other, "offline", 10000));
    if ((await getDoc(doc(other, "users/avi/wallets/w1"))).data().balance !== balance) {
      throw new Error("Saldo berubah setelah pengiriman ulang");
    }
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

  test("menghapus pembayaran: tagihannya ditulis ulang, belum lunas", async () => {
    // Status tidak bisa mundur, jadi dokumen lamanya diganti yang baru. ID
    // pembayarannya diawali ID tagihan supaya tetap dikenali.
    const id = "0d5f8a52-3f0e-4c0f-9a51-0c4f7f0e2b11";
    const payment = `${id}_7c1d2e3f-4a5b-4c6d-8e7f-9a0b1c2d3e4f`;
    const pay = writeBatch(mine);
    pay.set(doc(mine, `users/avi/transactions/${payment}`), transaction(payment));
    pay.set(
      doc(mine, `users/avi/bills_debts/${id}`),
      bill(id, { status: "paid", paidAmount: 250000 }),
    );
    await assertSucceeds(pay.commit());

    const undo = writeBatch(mine);
    undo.delete(doc(mine, `users/avi/transactions/${payment}`));
    undo.update(doc(mine, "users/avi/wallets/w1"), {
      balance: increment(250000),
      updatedAt: serverTimestamp(),
    });
    undo.delete(doc(mine, `users/avi/bills_debts/${id}`));
    undo.set(doc(mine, `users/avi/bills_debts/${id}~2`), bill(`${id}~2`));
    await assertSucceeds(undo.commit());
  });

  test("menghapus setoran: targetnya ikut berkurang", async () => {
    const goalRef = doc(mine, "users/avi/savings_goals/g1");
    const depositRef = doc(mine, "users/avi/savings_goals/g1/contributions/t1");
    await updateDoc(goalRef, {
      currentAmount: increment(50000),
      updatedAt: serverTimestamp(),
    });
    await setDoc(depositRef, contribution("t1", "g1"));
    const undo = writeBatch(mine);
    undo.delete(doc(mine, "users/avi/transactions/t1"));
    undo.update(goalRef, {
      currentAmount: increment(-50000),
      updatedAt: serverTimestamp(),
    });
    undo.delete(depositRef);
    await assertSucceeds(undo.commit());
  });

  test("memindahkan catatan tamu dalam kiriman besar", async () => {
    const notes = writeBatch(mine);
    for (let i = 0; i < 200; i++) {
      notes.set(doc(mine, `users/avi/transactions/n${i}`), transaction(`n${i}`));
    }
    await assertSucceeds(notes.commit());

    // Setiap setoran memeriksa targetnya, dan pemeriksaan seperti itu dibatasi.
    const savings = writeBatch(mine);
    savings.set(doc(mine, "users/avi/savings_goals/g2"), goal("g2"));
    for (let i = 0; i < 400; i++) {
      savings.set(
        doc(mine, `users/avi/savings_goals/g2/contributions/c${i}`),
        contribution(`c${i}`, "g2"),
      );
    }
    await assertSucceeds(savings.commit());

    const wallets = writeBatch(mine);
    wallets.set(doc(mine, "users/avi/wallets/w2"), wallet("w2"));
    wallets.delete(doc(mine, "users/avi/wallets/w1"));
    await assertSucceeds(wallets.commit());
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

  test("split_bills hanya milik pemilik, menolak skema tidak valid & perubahan createdAt", async () => {
    const ref = doc(mine, "users/avi/split_bills/sb1");
    await assertSucceeds(setDoc(ref, splitBill("sb1")));
    await assertSucceeds(getDoc(ref));
    await assertFails(getDoc(doc(stranger, "users/avi/split_bills/sb1")));
    await assertFails(setDoc(doc(stranger, "users/avi/split_bills/sb2"), splitBill("sb2")));
    await assertFails(setDoc(doc(mine, "users/avi/split_bills/sb_bad"), splitBill("sb_bad", { method: "random" })));
    await assertFails(setDoc(doc(mine, "users/avi/split_bills/sb_empty"), splitBill("sb_empty", { participants: [] })));
    await assertSucceeds(updateDoc(ref, { status: "settled", updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(ref, { createdAt: new Date(2020, 0, 1), updatedAt: serverTimestamp() }));
    await assertSucceeds(deleteDoc(ref));
  });
});
