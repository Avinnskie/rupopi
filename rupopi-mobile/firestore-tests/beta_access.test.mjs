import { after, before, beforeEach, describe, test } from "node:test";
import assert from "node:assert/strict";
import { assertFails, assertSucceeds } from "@firebase/rules-unit-testing";
import {
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  serverTimestamp,
  setDoc,
  updateDoc,
} from "firebase/firestore";
import { profile, transaction, wallet } from "./data.mjs";
import { openTestEnvironment, seedBetaAccess } from "./setup.mjs";

let env;

const validSummaryV2 = (more = {}) => ({
  schemaVersion: 2,
  totalAllTimeExpense: 1250000,
  totalAllTimeIncome: 5000000,
  totalAllTimeVoucherSavings: 45000,
  totalAllTimeOutflowVoucherSavings: 45000,
  transactionCount: 42,
  dayCounts: {
    "2026-12-31": 2,
    "2027-01-01": 1,
  },
  usedStarterWalletIds: ["starter-bank"],
  lastTransactionAt: serverTimestamp(),
  updatedAt: serverTimestamp(),
  ...more,
});

before(async () => (env = await openTestEnvironment()));
after(() => env?.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
});

describe("otorisasi closed beta (beta_access) & batas sesi perangkat", () => {
  test("akun yang belum disetujui ditolak di seluruh jalur data & tidak bisa menyetujui diri sendiri", async () => {
    const unapproved = env.authenticatedContext("stranger_u1").firestore();

    // Boleh mengecek status beta miliknya sendiri (get), tidak boleh list atau tulis.
    await assertSucceeds(getDoc(doc(unapproved, "beta_access/stranger_u1")));
    await assertFails(getDocs(collection(unapproved, "beta_access")));
    await assertFails(
      setDoc(doc(unapproved, "beta_access/stranger_u1"), {
        status: "active",
        cohort: "batch-1",
        activeDeviceId: null,
        updatedAt: serverTimestamp(),
      }),
    );

    // Seluruh jalur keuangan & dompet bersama ditolak oleh backend.
    await assertFails(getDoc(doc(unapproved, "users/stranger_u1")));
    await assertFails(setDoc(doc(unapproved, "users/stranger_u1"), profile()));
    await assertFails(
      setDoc(doc(unapproved, "users/stranger_u1/wallets/w1"), wallet("w1")),
    );
    await assertFails(
      setDoc(
        doc(unapproved, "users/stranger_u1/transactions/t1"),
        transaction("t1"),
      ),
    );
    await assertFails(
      setDoc(doc(unapproved, "users/stranger_u1/meta/summary"), validSummaryV2()),
    );
    await assertFails(getDoc(doc(unapproved, "wallet_invites/ABCD2345")));
    await assertFails(getDocs(collection(unapproved, "shared_wallets")));
  });

  test("akun yang disetujui berhasil mengakses data sendiri dan tetap terisolasi dari akun lain", async () => {
    await seedBetaAccess(env, "approved_a");
    await seedBetaAccess(env, "approved_b");
    const dbA = env.authenticatedContext("approved_a").firestore();
    const dbB = env.authenticatedContext("approved_b").firestore();

    await assertSucceeds(setDoc(doc(dbA, "users/approved_a"), profile()));
    await assertSucceeds(
      setDoc(doc(dbA, "users/approved_a/wallets/w1"), wallet("w1")),
    );
    await assertSucceeds(
      setDoc(doc(dbA, "users/approved_a/transactions/t1"), transaction("t1")),
    );

    // Tidak bisa membaca/mengubah data akun lain atau beta_access akun lain.
    await assertFails(getDoc(doc(dbB, "users/approved_a")));
    await assertFails(getDoc(doc(dbB, "users/approved_a/transactions/t1")));
    await assertFails(getDoc(doc(dbB, "beta_access/approved_a")));
    await assertFails(
      updateDoc(doc(dbA, "beta_access/approved_a"), {
        status: "active",
        role: "admin",
      }),
    );
  });

  test("akun yang ditangguhkan (suspended) atau dicabut (revoked) langsung kehilangan akses", async () => {
    await seedBetaAccess(env, "beta_user", { status: "active" });
    const db = env.authenticatedContext("beta_user").firestore();
    await assertSucceeds(setDoc(doc(db, "users/beta_user"), profile()));
    await assertSucceeds(
      setDoc(doc(db, "users/beta_user/wallets/w1"), wallet("w1")),
    );

    // Ditangguhkan oleh server.
    await seedBetaAccess(env, "beta_user", { status: "suspended" });
    await assertSucceeds(getDoc(doc(db, "beta_access/beta_user")));
    await assertFails(getDoc(doc(db, "users/beta_user")));
    await assertFails(getDoc(doc(db, "users/beta_user/wallets/w1")));
    await assertFails(
      setDoc(doc(db, "users/beta_user/transactions/t1"), transaction("t1")),
    );

    // Dicabut oleh server.
    await seedBetaAccess(env, "beta_user", { status: "revoked" });
    await assertSucceeds(getDoc(doc(db, "beta_access/beta_user")));
    await assertFails(getDoc(doc(db, "users/beta_user")));
    await assertFails(deleteDoc(doc(db, "users/beta_user/wallets/w1")));
  });

  test("batas perangkat & sessionMinAuthTime: token lama & klaim beda langsung ditolak", async () => {
    const cutoffSec = 1800000000;
    await seedBetaAccess(env, "bound_u", {
      status: "active",
      activeDeviceId: "device_primary_0001",
      sessionMinAuthTime: cutoffSec,
    });

    const primaryDevice = env
      .authenticatedContext("bound_u", {
        activeDeviceId: "device_primary_0001",
        sessionId: "test-session",
        auth_time: cutoffSec + 10,
      })
      .firestore();
    const accountOnly = env.authenticatedContext("bound_u", {
      activeDeviceId: "device_primary_0001", auth_time: cutoffSec + 10,
    }).firestore();
    await assertFails(getDoc(doc(accountOnly, "users/bound_u")));
    const staleAuthTimeSameDevice = env
      .authenticatedContext("bound_u", {
        activeDeviceId: "device_primary_0001",
        sessionId: "test-session",
        auth_time: cutoffSec - 60,
      })
      .firestore();
    const oldDevice = env
      .authenticatedContext("bound_u", {
        activeDeviceId: "device_old_999999",
        sessionId: "test-session",
        auth_time: cutoffSec + 10,
      })
      .firestore();
    const missingClaimDevice = env
      .authenticatedContext("bound_u", { auth_time: cutoffSec + 10 })
      .firestore();

    await assertSucceeds(setDoc(doc(primaryDevice, "users/bound_u"), profile()));
    await assertSucceeds(
      setDoc(doc(primaryDevice, "users/bound_u/wallets/w1"), wallet("w1")),
    );

    // Token pra-perpindahan (auth_time lama), klaim perangkat beda, & tanpa klaim ditolak.
    await assertFails(getDoc(doc(staleAuthTimeSameDevice, "users/bound_u")));
    await assertFails(getDoc(doc(oldDevice, "users/bound_u")));
    await assertFails(
      setDoc(doc(oldDevice, "users/bound_u/transactions/t1"), transaction("t1")),
    );
    await assertFails(getDoc(doc(missingClaimDevice, "users/bound_u")));
    // Tetap bisa membaca status beta miliknya sendiri untuk layar pindah perangkat.
    await assertSucceeds(getDoc(doc(oldDevice, "beta_access/bound_u")));
    await assertSucceeds(getDoc(doc(staleAuthTimeSameDevice, "beta_access/bound_u")));
  });

  test("ringkasan lama hanya bisa dihapus, termasuk saat penghapusan akun", async () => {
    await seedBetaAccess(env, "sum_u");
    const db = env.authenticatedContext("sum_u").firestore();
    const ref = doc(db, "users/sum_u/meta/summary");
    await assertFails(setDoc(ref, validSummaryV2()));
    await env.withSecurityRulesDisabled(async (ctx) =>
      setDoc(doc(ctx.firestore(), ref.path), validSummaryV2()));
    await assertFails(getDoc(ref));
    await assertFails(updateDoc(ref, { transactionCount: 5 }));
    await assertSucceeds(deleteDoc(ref));
    await assertFails(deleteDoc(doc(db, "users/sum_u/meta/other")));
  });
});
