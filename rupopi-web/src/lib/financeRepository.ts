import {
  collection,
  deleteDoc,
  doc,
  getDocs,
  setDoc,
  Timestamp,
  writeBatch,
  type DocumentData,
  type Firestore,
} from "firebase/firestore";

import {
  createDemoSnapshot,
  createStarterCloudWallets,
  type BillDebtModel,
  type BudgetModel,
  type EntrustedFundModel,
  type FinanceSnapshot,
  type PlannedPurchaseModel,
  type SavingsContribution,
  type SavingsGoalModel,
  type TransactionModel,
  type WalletModel,
} from "@/data";

function toDateIso(val: unknown, fallback = new Date()): string {
  if (val instanceof Timestamp) return val.toDate().toISOString();
  if (typeof val === "string" && val.length > 0) return val;
  if (val && typeof val === "object" && "seconds" in val) {
    const sec = Number((val as { seconds: number }).seconds);
    return new Date(sec * 1000).toISOString();
  }
  return fallback.toISOString();
}

function toTimestamp(iso?: string | null): Timestamp {
  const d = iso ? new Date(iso) : new Date();
  return Timestamp.fromDate(Number.isNaN(d.getTime()) ? new Date() : d);
}

function scopedCacheKey(uid: string | null): string {
  return uid ? `rupopi_web_snapshot_uid_${uid}` : "rupopi_web_snapshot_guest_v1";
}

export function loadLocalSnapshot(uid: string | null): FinanceSnapshot | null {
  if (typeof window === "undefined") return null;
  try {
    const raw = window.localStorage.getItem(scopedCacheKey(uid));
    if (!raw) return null;
    return JSON.parse(raw) as FinanceSnapshot;
  } catch {
    return null;
  }
}

export function saveLocalSnapshot(
  uid: string | null,
  snapshot: FinanceSnapshot
): void {
  if (typeof window === "undefined") return;
  try {
    window.localStorage.setItem(scopedCacheKey(uid), JSON.stringify(snapshot));
  } catch {
    // Ignore storage quota errors
  }
}

export function clearLocalSnapshot(uid: string | null): void {
  if (typeof window === "undefined") return;
  try {
    window.localStorage.removeItem(scopedCacheKey(uid));
  } catch {
    // Ignore
  }
}

// ---------- Firestore Deserializers (matching Flutter models 1:1) ----------

function parseWallet(id: string, d: DocumentData): WalletModel {
  return {
    id,
    name: String(d.name ?? "Dompet"),
    type: (["cash", "bank", "ewallet"].includes(d.type) ? d.type : "bank") as WalletModel["type"],
    accountSuffix: String(d.accountSuffix ?? "0001"),
    balance: Number(d.balance ?? 0),
    themeKey: (["yellow", "mint", "blue", "violet", "coral"].includes(d.themeKey)
      ? d.themeKey
      : "yellow") as WalletModel["themeKey"],
    isFrozen: Boolean(d.isFrozen ?? false),
    isActive: d.isActive !== false,
    sortOrder: Number(d.sortOrder ?? 0),
    updatedAt: toDateIso(d.updatedAt),
  };
}

function parseTransaction(id: string, d: DocumentData): TransactionModel {
  const rawItems = Array.isArray(d.receiptItems) ? d.receiptItems : [];
  return {
    id,
    walletId: String(d.walletId ?? ""),
    destinationWalletId:
      typeof d.destinationWalletId === "string" && d.destinationWalletId
        ? d.destinationWalletId
        : null,
    title: String(d.title ?? "Transaksi"),
    merchant: typeof d.merchant === "string" ? d.merchant : null,
    categoryId: String(d.categoryId ?? "other_expense"),
    type: (["expense", "income", "transfer", "savings"].includes(d.type)
      ? d.type
      : "expense") as TransactionModel["type"],
    amount: Number(d.amount ?? 0),
    discountAmount: Number(d.discountAmount ?? 0),
    isEntrusted: Boolean(d.isEntrusted ?? false),
    note: typeof d.note === "string" ? d.note : null,
    occurredAt: toDateIso(d.occurredAt),
    isFromReceipt: Boolean(d.isFromReceipt ?? false),
    receiptItems: rawItems.map((it: DocumentData) => ({
      name: String(it?.name ?? "Item"),
      quantity: Math.max(0, Math.round(Number(it?.quantity ?? 1))),
      price: Math.max(0, Number(it?.price ?? 0)),
    })),
    receiptRawText:
      typeof d.receiptRawText === "string" ? d.receiptRawText : null,
    createdAt: toDateIso(d.createdAt),
  };
}

function parseSavingsGoal(
  id: string,
  d: DocumentData,
  contributions: SavingsContribution[]
): SavingsGoalModel {
  return {
    id,
    title: String(d.title ?? "Target Tabungan"),
    targetAmount: Math.max(1, Number(d.targetAmount ?? 1)),
    currentAmount: Math.max(0, Number(d.currentAmount ?? 0)),
    deadline: d.deadline ? toDateIso(d.deadline) : null,
    colorHex: String(d.colorHex ?? "#18C964"),
    iconKey: String(d.iconKey ?? "piggy"),
    note: typeof d.note === "string" ? d.note : null,
    contributions,
    updatedAt: toDateIso(d.updatedAt),
  };
}

function parseBudget(id: string, d: DocumentData): BudgetModel {
  return {
    id,
    categoryId: String(d.categoryId ?? "food"),
    monthKey: String(d.monthKey ?? "2026-01"),
    limitAmount: Math.max(1, Number(d.limitAmount ?? 1)),
    warningThreshold: Number(d.warningThreshold ?? 0.8),
    updatedAt: toDateIso(d.updatedAt),
  };
}

function parseBillDebt(id: string, d: DocumentData): BillDebtModel {
  return {
    id,
    kind: (["bill", "debt", "receivable"].includes(d.kind)
      ? d.kind
      : "bill") as BillDebtModel["kind"],
    title: String(d.title ?? "Tagihan"),
    counterparty: String(d.counterparty ?? "-"),
    categoryId: String(d.categoryId ?? "bills"),
    amount: Math.max(1, Number(d.amount ?? 1)),
    paidAmount: Math.max(0, Number(d.paidAmount ?? 0)),
    dueDate: toDateIso(d.dueDate),
    isRecurring: Boolean(d.isRecurring ?? false),
    recurrenceDay: typeof d.recurrenceDay === "number" ? d.recurrenceDay : null,
    status: (["pending", "partial", "paid"].includes(d.status)
      ? d.status
      : "pending") as BillDebtModel["status"],
    note: typeof d.note === "string" ? d.note : null,
    updatedAt: toDateIso(d.updatedAt),
  };
}

function parseEntrustedFund(id: string, d: DocumentData): EntrustedFundModel {
  return {
    id,
    walletId: String(d.walletId ?? ""),
    title: String(d.title ?? "Dana Titipan"),
    ownerName: String(d.ownerName ?? "-"),
    purpose: ([
      "sharedBill",
      "groupCash",
      "eventFund",
      "familyErrand",
      "other",
    ].includes(d.purpose)
      ? d.purpose
      : "other") as EntrustedFundModel["purpose"],
    amount: Math.max(1, Number(d.amount ?? 1)),
    releasedAmount: Math.max(0, Number(d.releasedAmount ?? 0)),
    isSettled: Boolean(d.isSettled ?? false),
    note: typeof d.note === "string" ? d.note : null,
    createdAt: toDateIso(d.createdAt),
    updatedAt: toDateIso(d.updatedAt),
  };
}

function parsePlannedPurchase(
  id: string,
  d: DocumentData
): PlannedPurchaseModel {
  return {
    id,
    title: String(d.title ?? "Rencana Belanja"),
    categoryId: String(d.categoryId ?? "shopping"),
    price: Math.max(1, Number(d.price ?? 1)),
    alternativePrice:
      typeof d.alternativePrice === "number" && d.alternativePrice > 0
        ? d.alternativePrice
        : null,
    reviewDate: toDateIso(d.reviewDate),
    status: (["saved", "bought", "cancelled"].includes(d.status)
      ? d.status
      : "saved") as PlannedPurchaseModel["status"],
    note: typeof d.note === "string" ? d.note : null,
    createdAt: toDateIso(d.createdAt),
    updatedAt: toDateIso(d.updatedAt),
  };
}

// ---------- Strict firestore.rules-Compliant Serializers ----------

export function serializeWallet(w: WalletModel) {
  return {
    id: w.id,
    name: w.name.slice(0, 80),
    type: w.type,
    accountSuffix: (w.accountSuffix || "0001").slice(0, 16),
    balance: w.balance,
    themeKey: w.themeKey,
    isFrozen: w.isFrozen,
    isActive: w.isActive,
    sortOrder: Math.max(0, Math.min(10000, Math.round(w.sortOrder))),
    updatedAt: Timestamp.now(),
  };
}

export function serializeTransaction(tx: TransactionModel) {
  const safeDest =
    tx.destinationWalletId && tx.destinationWalletId !== tx.walletId
      ? tx.destinationWalletId.slice(0, 64)
      : null;
  return {
    id: tx.id,
    walletId: tx.walletId.slice(0, 64),
    destinationWalletId: safeDest,
    title: (tx.title.trim() || "Transaksi").slice(0, 120),
    merchant: tx.merchant ? tx.merchant.slice(0, 120) : null,
    categoryId: (tx.categoryId || "other_expense").slice(0, 40),
    type: tx.type,
    amount: Math.max(0, tx.amount),
    discountAmount: Math.max(0, tx.discountAmount ?? 0),
    isEntrusted: Boolean(tx.isEntrusted),
    note: tx.note ? tx.note.slice(0, 500) : null,
    occurredAt: toTimestamp(tx.occurredAt),
    isFromReceipt: Boolean(tx.isFromReceipt),
    receiptItems: (tx.receiptItems ?? []).slice(0, 100).map((it) => ({
      name: (it.name.trim() || "Item").slice(0, 160),
      quantity: Math.max(0, Math.min(100000, Math.round(it.quantity))),
      price: Math.max(0, it.price),
    })),
    receiptRawText: tx.receiptRawText ? tx.receiptRawText.slice(0, 8000) : null,
    createdAt: toTimestamp(tx.createdAt),
  };
}

export function serializeSavingsGoal(g: SavingsGoalModel) {
  return {
    id: g.id,
    title: (g.title.trim() || "Target Tabungan").slice(0, 100),
    targetAmount: Math.max(1, g.targetAmount),
    currentAmount: Math.max(0, g.currentAmount),
    deadline: g.deadline ? toTimestamp(g.deadline) : null,
    colorHex: (g.colorHex || "#18C964").slice(0, 12),
    iconKey: (g.iconKey || "piggy").slice(0, 32),
    note: g.note ? g.note.slice(0, 400) : null,
    updatedAt: Timestamp.now(),
  };
}

export function serializeBudget(b: BudgetModel) {
  return {
    id: b.id,
    categoryId: b.categoryId.slice(0, 40),
    monthKey: b.monthKey,
    limitAmount: Math.max(1, b.limitAmount),
    warningThreshold: Math.min(1, Math.max(0.1, b.warningThreshold || 0.8)),
    updatedAt: Timestamp.now(),
  };
}

export function serializeBillDebt(b: BillDebtModel) {
  const paid = Math.min(b.amount, Math.max(0, b.paidAmount));
  const status: BillDebtModel["status"] =
    paid >= b.amount ? "paid" : paid > 0 ? "partial" : "pending";
  return {
    id: b.id,
    kind: b.kind,
    title: (b.title.trim() || "Tagihan").slice(0, 120),
    counterparty: (b.counterparty.trim() || "-").slice(0, 100),
    categoryId: (b.categoryId || "bills").slice(0, 40),
    amount: Math.max(1, b.amount),
    paidAmount: paid,
    dueDate: toTimestamp(b.dueDate),
    isRecurring: Boolean(b.isRecurring),
    recurrenceDay:
      b.recurrenceDay != null
        ? Math.max(1, Math.min(31, Math.round(b.recurrenceDay)))
        : null,
    status,
    note: b.note ? b.note.slice(0, 400) : null,
    updatedAt: Timestamp.now(),
  };
}

export function serializeEntrustedFund(f: EntrustedFundModel) {
  const released = Math.min(f.amount, Math.max(0, f.releasedAmount));
  return {
    id: f.id,
    walletId: f.walletId.slice(0, 64),
    title: (f.title.trim() || "Dana Titipan").slice(0, 120),
    ownerName: (f.ownerName.trim() || "-").slice(0, 100),
    purpose: f.purpose,
    amount: Math.max(1, f.amount),
    releasedAmount: released,
    isSettled: released >= f.amount,
    note: f.note ? f.note.slice(0, 400) : null,
    createdAt: toTimestamp(f.createdAt),
    updatedAt: Timestamp.now(),
  };
}

export function serializePlannedPurchase(p: PlannedPurchaseModel) {
  return {
    id: p.id,
    title: (p.title.trim() || "Rencana Belanja").slice(0, 120),
    categoryId: (p.categoryId || "shopping").slice(0, 40),
    price: Math.max(1, p.price),
    alternativePrice:
      p.alternativePrice != null && p.alternativePrice > 0
        ? p.alternativePrice
        : null,
    reviewDate: toTimestamp(p.reviewDate),
    status: p.status,
    note: p.note ? p.note.slice(0, 400) : null,
    createdAt: toTimestamp(p.createdAt),
    updatedAt: Timestamp.now(),
  };
}

// ---------- Cloud Operations ----------

export async function loadFinanceSnapshot(
  db: Firestore | null,
  uid: string | null
): Promise<FinanceSnapshot> {
  if (db && uid) {
    try {
      const userRef = doc(db, "users", uid);
      const [
        walletsSnap,
        txSnap,
        goalsSnap,
        budgetsSnap,
        billsSnap,
        entrustedSnap,
        plannedSnap,
      ] = await Promise.all([
        getDocs(collection(userRef, "wallets")),
        getDocs(collection(userRef, "transactions")),
        getDocs(collection(userRef, "savings_goals")),
        getDocs(collection(userRef, "budgets")),
        getDocs(collection(userRef, "bills_debts")),
        getDocs(collection(userRef, "entrusted_funds")),
        getDocs(collection(userRef, "planned_purchases")),
      ]);

      let wallets = walletsSnap.docs
        .map((d) => parseWallet(d.id, d.data()))
        .sort((a, b) => a.sortOrder - b.sortOrder);

      if (wallets.length === 0) {
        wallets = createStarterCloudWallets();
        const batch = writeBatch(db);
        for (const w of wallets) {
          batch.set(doc(userRef, "wallets", w.id), serializeWallet(w));
        }
        await batch.commit();
      }

      const transactions = txSnap.docs
        .map((d) => parseTransaction(d.id, d.data()))
        .sort(
          (a, b) =>
            new Date(b.occurredAt).getTime() - new Date(a.occurredAt).getTime()
        );

      const savingsGoals: SavingsGoalModel[] = [];
      for (const gDoc of goalsSnap.docs) {
        const cSnap = await getDocs(collection(gDoc.ref, "contributions"));
        const contribs: SavingsContribution[] = cSnap.docs.map((c) => {
          const cd = c.data();
          return {
            id: c.id,
            goalId: String(cd.goalId ?? gDoc.id),
            walletId: typeof cd.walletId === "string" ? cd.walletId : null,
            amount: Number(cd.amount ?? 0),
            note: typeof cd.note === "string" ? cd.note : null,
            contributedAt: toDateIso(cd.contributedAt),
          };
        });
        savingsGoals.push(parseSavingsGoal(gDoc.id, gDoc.data(), contribs));
      }

      const budgets = budgetsSnap.docs.map((d) => parseBudget(d.id, d.data()));
      const billsDebts = billsSnap.docs
        .map((d) => parseBillDebt(d.id, d.data()))
        .sort(
          (a, b) =>
            new Date(a.dueDate).getTime() - new Date(b.dueDate).getTime()
        );
      const entrustedFunds = entrustedSnap.docs
        .map((d) => parseEntrustedFund(d.id, d.data()))
        .sort(
          (a, b) =>
            new Date(b.createdAt).getTime() - new Date(a.createdAt).getTime()
        );
      const plannedPurchases = plannedSnap.docs
        .map((d) => parsePlannedPurchase(d.id, d.data()))
        .sort(
          (a, b) =>
            new Date(b.createdAt).getTime() - new Date(a.createdAt).getTime()
        );

      const cloud: FinanceSnapshot = {
        wallets,
        transactions,
        savingsGoals,
        budgets,
        billsDebts,
        entrustedFunds,
        plannedPurchases,
      };
      saveLocalSnapshot(uid, cloud);
      return cloud;
    } catch {
      const cached = loadLocalSnapshot(uid);
      if (cached) return cached;
      return {
        wallets: createStarterCloudWallets(),
        transactions: [],
        savingsGoals: [],
        budgets: [],
        billsDebts: [],
        entrustedFunds: [],
        plannedPurchases: [],
      };
    }
  }

  const local = loadLocalSnapshot(null);
  if (local) return local;
  const demo = createDemoSnapshot();
  saveLocalSnapshot(null, demo);
  return demo;
}

export async function cloudUpsertWallet(
  db: Firestore | null,
  uid: string | null,
  w: WalletModel
) {
  if (!db || !uid) return;
  await setDoc(doc(db, "users", uid, "wallets", w.id), serializeWallet(w), {
    merge: true,
  });
}

export async function cloudDeleteWallet(
  db: Firestore | null,
  uid: string | null,
  walletId: string
) {
  if (!db || !uid) return;
  await deleteDoc(doc(db, "users", uid, "wallets", walletId));
}

export async function cloudInsertTransaction(
  db: Firestore | null,
  uid: string | null,
  tx: TransactionModel
) {
  if (!db || !uid) return;
  await setDoc(
    doc(db, "users", uid, "transactions", tx.id),
    serializeTransaction(tx)
  );
}

export async function cloudDeleteTransaction(
  db: Firestore | null,
  uid: string | null,
  txId: string
) {
  if (!db || !uid) return;
  await deleteDoc(doc(db, "users", uid, "transactions", txId));
}

export async function cloudUpsertSavingsGoal(
  db: Firestore | null,
  uid: string | null,
  g: SavingsGoalModel
) {
  if (!db || !uid) return;
  await setDoc(
    doc(db, "users", uid, "savings_goals", g.id),
    serializeSavingsGoal(g),
    { merge: true }
  );
}

export async function cloudInsertContribution(
  db: Firestore | null,
  uid: string | null,
  c: SavingsContribution
) {
  if (!db || !uid) return;
  await setDoc(
    doc(db, "users", uid, "savings_goals", c.goalId, "contributions", c.id),
    {
      id: c.id,
      goalId: c.goalId,
      walletId: c.walletId ?? null,
      amount: Math.max(1, c.amount),
      note: c.note ? c.note.slice(0, 300) : null,
      contributedAt: toTimestamp(c.contributedAt),
    }
  );
}

export async function cloudDeleteSavingsGoal(
  db: Firestore | null,
  uid: string | null,
  goalId: string
) {
  if (!db || !uid) return;
  await deleteDoc(doc(db, "users", uid, "savings_goals", goalId));
}

export async function cloudUpsertBudget(
  db: Firestore | null,
  uid: string | null,
  b: BudgetModel
) {
  if (!db || !uid) return;
  await setDoc(doc(db, "users", uid, "budgets", b.id), serializeBudget(b), {
    merge: true,
  });
}

export async function cloudDeleteBudget(
  db: Firestore | null,
  uid: string | null,
  budgetId: string
) {
  if (!db || !uid) return;
  await deleteDoc(doc(db, "users", uid, "budgets", budgetId));
}

export async function cloudUpsertBillDebt(
  db: Firestore | null,
  uid: string | null,
  b: BillDebtModel
) {
  if (!db || !uid) return;
  await setDoc(
    doc(db, "users", uid, "bills_debts", b.id),
    serializeBillDebt(b),
    { merge: true }
  );
}

export async function cloudDeleteBillDebt(
  db: Firestore | null,
  uid: string | null,
  id: string
) {
  if (!db || !uid) return;
  await deleteDoc(doc(db, "users", uid, "bills_debts", id));
}

export async function cloudUpsertEntrustedFund(
  db: Firestore | null,
  uid: string | null,
  f: EntrustedFundModel
) {
  if (!db || !uid) return;
  await setDoc(
    doc(db, "users", uid, "entrusted_funds", f.id),
    serializeEntrustedFund(f),
    { merge: true }
  );
}

export async function cloudDeleteEntrustedFund(
  db: Firestore | null,
  uid: string | null,
  id: string
) {
  if (!db || !uid) return;
  await deleteDoc(doc(db, "users", uid, "entrusted_funds", id));
}

export async function cloudUpsertPlannedPurchase(
  db: Firestore | null,
  uid: string | null,
  p: PlannedPurchaseModel
) {
  if (!db || !uid) return;
  await setDoc(
    doc(db, "users", uid, "planned_purchases", p.id),
    serializePlannedPurchase(p),
    { merge: true }
  );
}

export async function cloudDeletePlannedPurchase(
  db: Firestore | null,
  uid: string | null,
  id: string
) {
  if (!db || !uid) return;
  await deleteDoc(doc(db, "users", uid, "planned_purchases", id));
}

export async function deleteAllCloudDataForUser(
  db: Firestore | null,
  uid: string
) {
  clearLocalSnapshot(uid);
  if (!db) return;
  const userRef = doc(db, "users", uid);
  const subCols = [
    "wallets",
    "transactions",
    "budgets",
    "bills_debts",
    "entrusted_funds",
    "planned_purchases",
  ];
  const goalsSnap = await getDocs(collection(userRef, "savings_goals"));
  for (const gDoc of goalsSnap.docs) {
    const cSnap = await getDocs(collection(gDoc.ref, "contributions"));
    if (!cSnap.empty) {
      const b = writeBatch(db);
      cSnap.docs.forEach((d) => b.delete(d.ref));
      await b.commit();
    }
    await deleteDoc(gDoc.ref);
  }
  for (const name of subCols) {
    const snap = await getDocs(collection(userRef, name));
    if (!snap.empty) {
      const b = writeBatch(db);
      snap.docs.forEach((d) => b.delete(d.ref));
      await b.commit();
    }
  }
  await deleteDoc(userRef);
}
