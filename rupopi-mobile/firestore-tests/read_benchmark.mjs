// Emulator resmi, data sintetis. Bandingkan kueri lama yang terpotong
// dengan pemuatan penuh. Estimasi tagihan terpisah dari jumlah dokumen.
import {
  collection,
  doc,
  getDocs,
  limit,
  orderBy,
  query,
  Timestamp,
  writeBatch,
} from "firebase/firestore";
import { budget, goal, profile, transaction, wallet } from "./data.mjs";
import { openTestEnvironment, seedBetaAccess } from "./setup.mjs";

const SCENARIOS = [
  {
    name: "200 tx (200 di bulan berjalan — skenario bulan padat >150 tx)",
    totalTx: 200,
    inActiveWindow: 200,
  },
  {
    name: "1.000 tx (50 bulan ini + 950 riwayat 18 bulan)",
    totalTx: 1000,
    inActiveWindow: 50,
  },
  {
    name: "5.000 tx (60 bulan ini + 4.940 riwayat 36 bulan)",
    totalTx: 5000,
    inActiveWindow: 60,
  },
];

const BASE_NON_TX_DOCS = { wallets: 3, budgets: 5, goals: 2 };

function activeWindowStart(now = new Date()) {
  const monthStart = new Date(now.getFullYear(), now.getMonth(), 1, 0, 0, 0, 0);
  const fortnightStart = new Date(
    now.getFullYear(),
    now.getMonth(),
    now.getDate() - 14,
    0,
    0,
    0,
    0,
  );
  return monthStart < fortnightStart ? monthStart : fortnightStart;
}

const env = await openTestEnvironment();

async function seedSyntheticAccount(uid, { totalTx, inActiveWindow }, windowStart) {
  await seedBetaAccess(env, uid, { activeDeviceId: "device_benchmark" });
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    const base = `users/${uid}`;
    let batch = writeBatch(db);
    let ops = 0;
    const flush = async () => {
      if (ops > 0) {
        await batch.commit();
        batch = writeBatch(db);
        ops = 0;
      }
    };

    batch.set(doc(db, base), profile());
    ops++;
    for (let w = 0; w < BASE_NON_TX_DOCS.wallets; w++) {
      batch.set(doc(db, `${base}/wallets/w${w}`), wallet(`w${w}`, { balance: 1_000_000 }));
      ops++;
    }
    for (let b = 0; b < BASE_NON_TX_DOCS.budgets; b++) {
      batch.set(doc(db, `${base}/budgets/b${b}`), budget(`b${b}`, { categoryId: `cat_${b}` }));
      ops++;
    }
    for (let g = 0; g < BASE_NON_TX_DOCS.goals; g++) {
      batch.set(doc(db, `${base}/savings_goals/g${g}`), goal(`g${g}`));
      ops++;
    }

    const nowMs = Date.now();
    const windowStartMs = windowStart.getTime();
    // 1. Transaksi di dalam jendela aktif (bulan berjalan / 14 hari terakhir)
    const activeSpanMs = Math.max(60_000, nowMs - windowStartMs - 60_000);
    for (let i = 0; i < inActiveWindow; i++) {
      const tsMs = nowMs - Math.floor((i * activeSpanMs) / Math.max(1, inActiveWindow));
      batch.set(
        doc(db, `${base}/transactions/tx_a_${i}`),
        transaction(`tx_a_${i}`, {
          walletId: "w0",
          occurredAt: Timestamp.fromMillis(tsMs),
          amount: 25000,
          discountAmount: 1000,
        }),
      );
      ops++;
      if (ops >= 400) await flush();
    }

    // 2. Transaksi historis sebelum jendela aktif
    const olderCount = totalTx - inActiveWindow;
    for (let i = 0; i < olderCount; i++) {
      const tsMs = windowStartMs - (i + 1) * 6 * 3_600_000; // mundur tiap 6 jam
      batch.set(
        doc(db, `${base}/transactions/tx_o_${i}`),
        transaction(`tx_o_${i}`, {
          walletId: "w0",
          occurredAt: Timestamp.fromMillis(tsMs),
          amount: 25000,
          discountAmount: 1000,
        }),
      );
      ops++;
      if (ops >= 400) await flush();
    }

    await flush();
  });
}

async function measureReload(uid, capped) {
  const db = env.authenticatedContext(uid, {
    sessionId: "test-session", activeDeviceId: "device_benchmark",
  }).firestore();
  const base = `users/${uid}`;
  const start = performance.now();

  const snaps = await Promise.all([
    getDocs(collection(db, `${base}/wallets`)),
    getDocs(capped
      ? query(collection(db, `${base}/transactions`), orderBy("occurredAt", "desc"), limit(150))
      : collection(db, `${base}/transactions`)),
    getDocs(collection(db, `${base}/savings_goals`)),
    getDocs(collection(db, `${base}/budgets`)),
    getDocs(collection(db, `${base}/bills_debts`)),
    getDocs(collection(db, `${base}/entrusted_funds`)),
    getDocs(collection(db, `${base}/planned_purchases`)),
  ]);
  const contribSnaps = await Promise.all(
    snaps[2].docs.map((g) => getDocs(collection(g.ref, "contributions"))),
  );

  const allSnaps = [...snaps, ...contribSnaps];
  const docsReturned = allSnaps.reduce((sum, s) => sum + s.size, 0);
  const queryBillableReads = allSnaps.reduce((sum, s) => sum + Math.max(1, s.size), 0);
  // 1 rule read (`/beta_access/{uid}`) per permintaan Firestore terpisah
  const ruleReads = allSnaps.length;
  const ms = Math.round(performance.now() - start);
  return {
    txReturned: snaps[1].size,
    docsReturned,
    queryBillableReads,
    ruleReads,
    estimatedBillableReads: queryBillableReads + ruleReads,
    ms,
  };
}

try {
  const windowStart = activeWindowStart();
  const results = [];
  for (const scenario of SCENARIOS) {
    await env.clearFirestore();
    const uid = `bench_${scenario.totalTx}`;
    await seedSyntheticAccount(uid, scenario, windowStart);
    const before = await measureReload(uid, true);
    const after = await measureReload(uid, false);
    if (after.txReturned !== scenario.totalTx) throw new Error("Incomplete ledger");
    results.push({ scenario, before, after });
  }

  console.log("=== EMULATOR BENCHMARK (SYNTHETIC, COMPLETE LEDGER) ===");
  for (const r of results) {
    console.log(
      `\n[${r.scenario.name}]` +
        `\n  BEFORE (limit 150): docsReturned=${r.before.docsReturned} (tx=${r.before.txReturned}), estBillableReads=${r.before.estimatedBillableReads} (data=${r.before.queryBillableReads} + rules=${r.before.ruleReads}), emulatorLatency=${r.before.ms}ms` +
        `\n  AFTER  (complete): docsReturned=${r.after.docsReturned} (tx=${r.after.txReturned}), estBillableReads=${r.after.estimatedBillableReads} (data=${r.after.queryBillableReads} + rules=${r.after.ruleReads}), emulatorLatency=${r.after.ms}ms`,
    );
  }

  console.log("\n=== MODELED DAILY READS (1,000 TX/ACCOUNT, 3 COLD RELOADS/DAY/USER) ===");
  console.log("(NOTE: Modeled estimates only — NOT measured production telemetry)");
  const ref1000 = results.find((r) => r.scenario.totalTx === 1000);
  const SPARK_DAILY = 50_000;
  for (const users of [5, 30, 100, 500, 1000]) {
    const beforeDaily = users * 3 * ref1000.before.estimatedBillableReads;
    const afterDaily = users * 3 * ref1000.after.estimatedBillableReads;
    const pctSpark = ((afterDaily / SPARK_DAILY) * 100).toFixed(1);
    console.log(
      `users=${users}: BEFORE=${beforeDaily.toLocaleString("en-US")}/day | AFTER=${afterDaily.toLocaleString("en-US")}/day (${pctSpark}% of Spark 50k free daily reads)`,
    );
  }
} finally {
  await env.cleanup();
}
