"use client";

import React, {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useState,
} from "react";

import {
  createDemoSnapshot,
  getCategoryById,
  type BillDebtKind,
  type BillDebtModel,
  type BudgetModel,
  type EntrustedFundModel,
  type EntrustedPurpose,
  type FinanceSnapshot,
  type PlannedPurchaseModel,
  type PlannedPurchaseStatus,
  type ReceiptLineItem,
  type SavingsGoalModel,
  type ScannerPrefillDraft,
  type TransactionModel,
  type TransactionType,
  type WalletCardTheme,
  type WalletModel,
  type WalletType,
} from "@/data";
import {
  computeSafeToSpend,
  computeWeeklyCheckIn,
  type SafeToSpendSummary,
  type WeeklyCheckInInsight,
} from "@/lib/financePlannerEngine";
import { getFirebaseDb } from "@/lib/firebase";
import {
  clearLocalSnapshot,
  cloudDeleteBillDebt,
  cloudDeleteBudget,
  cloudDeleteEntrustedFund,
  cloudDeletePlannedPurchase,
  cloudDeleteSavingsGoal,
  cloudDeleteTransaction,
  cloudDeleteWallet,
  cloudInsertContribution,
  cloudInsertTransaction,
  cloudUpsertBillDebt,
  cloudUpsertBudget,
  cloudUpsertEntrustedFund,
  cloudUpsertPlannedPurchase,
  cloudUpsertSavingsGoal,
  cloudUpsertWallet,
  deleteAllCloudDataForUser,
  loadFinanceSnapshot,
  saveLocalSnapshot,
} from "@/lib/financeRepository";
import { formatRupiah, monthKey, monthShortName } from "@/lib/formatters";
import { launchSuccessConfetti, playSuccessChime } from "@/lib/soundFeedback";
import { useAuth } from "./AuthProvider";

export interface FinanceAlert {
  id: string;
  title: string;
  subtitle: string;
  isCritical: boolean;
}

export interface MonthlyCashflowPoint {
  year: number;
  month: number;
  label: string;
  income: number;
  expense: number;
}

export interface ToastNotice {
  id: number;
  title: string;
  subtitle?: string;
}

export interface SuccessOverlayState {
  amount: number;
  title: string;
  subtitle: string;
}

interface FinanceContextValue {
  snapshot: FinanceSnapshot;
  wallets: WalletModel[];
  walletsById: Record<string, WalletModel>;
  transactions: TransactionModel[];
  savingsGoals: SavingsGoalModel[];
  budgets: BudgetModel[];
  currentMonthBudgets: BudgetModel[];
  billsDebts: BillDebtModel[];
  entrustedFunds: EntrustedFundModel[];
  activeEntrustedFunds: EntrustedFundModel[];
  plannedPurchases: PlannedPurchaseModel[];
  activePlannedPurchases: PlannedPurchaseModel[];
  isLoading: boolean;
  isSyncing: boolean;
  hiddenWalletIds: Set<string>;
  areAllWalletBalancesHidden: boolean;
  totalBalance: number;
  totalPersonalBalance: number;
  totalEntrustedHeld: number;
  currentMonthIncome: number;
  currentMonthExpense: number;
  totalAllTimeExpense: number;
  currentMonthSpendByCategory: Record<string, number>;
  currentMonthVoucherSavings: number;
  currentMonthVoucherCount: number;
  totalAllTimeVoucherSavings: number;
  monthlySavingsRate: number;
  totalSavingsCollected: number;
  totalSavingsTarget: number;
  nextAllowanceDate: Date;
  safeToSpendSummary: SafeToSpendSummary;
  weeklyCheckInInsight: WeeklyCheckInInsight | null;
  activeAlerts: FinanceAlert[];
  cashflowLastMonths: MonthlyCashflowPoint[];
  scannerDraft: ScannerPrefillDraft | null;
  toast: ToastNotice | null;
  successOverlay: SuccessOverlayState | null;
  showToast: (title: string, subtitle?: string) => void;
  showSuccessOverlay: (data: SuccessOverlayState) => void;
  dismissSuccessOverlay: () => void;
  setScannerDraft: (draft: ScannerPrefillDraft | null) => void;
  consumeScannerDraft: () => ScannerPrefillDraft | null;
  syncNow: () => Promise<void>;
  resetDemoData: () => Promise<void>;
  deleteAllCloudData: () => Promise<void>;
  setNextAllowanceDate: (date: Date) => void;
  syncAllowanceCycleDay: (cycleDay: number) => void;
  toggleWalletBalanceHidden: (walletId: string) => void;
  toggleAllWalletBalancesHidden: () => void;
  addWallet: (params: {
    name: string;
    type: WalletType;
    accountSuffix: string;
    initialBalance: number;
    themeKey: WalletCardTheme;
  }) => Promise<void>;
  setInitialMainBalance: (balance: number) => Promise<void>;
  toggleWalletFreeze: (walletId: string) => Promise<void>;
  toggleWalletActive: (walletId: string) => Promise<void>;
  deleteWallet: (walletId: string) => Promise<void>;
  addTransaction: (params: {
    walletId: string;
    destinationWalletId?: string | null;
    title: string;
    merchant?: string | null;
    categoryId: string;
    type: TransactionType;
    amount: number;
    discountAmount?: number;
    isEntrusted?: boolean;
    note?: string | null;
    occurredAt?: string;
    isFromReceipt?: boolean;
    receiptItems?: ReceiptLineItem[];
    receiptRawText?: string | null;
  }) => Promise<void>;
  deleteTransaction: (txId: string) => Promise<void>;
  addSavingsGoal: (params: {
    title: string;
    targetAmount: number;
    currentAmount?: number;
    deadline?: string | null;
    colorHex: string;
    iconKey: string;
    note?: string | null;
  }) => Promise<void>;
  contributeToGoal: (params: {
    goalId: string;
    walletId: string;
    amount: number;
    note?: string | null;
  }) => Promise<void>;
  deleteSavingsGoal: (goalId: string) => Promise<void>;
  upsertBudget: (params: {
    categoryId: string;
    limitAmount: number;
  }) => Promise<void>;
  deleteBudget: (budgetId: string) => Promise<void>;
  addBillDebt: (params: {
    kind: BillDebtKind;
    title: string;
    counterparty: string;
    categoryId: string;
    amount: number;
    dueDate: string;
    isRecurring?: boolean;
    note?: string | null;
  }) => Promise<void>;
  payBillDebt: (params: {
    itemId: string;
    walletId: string;
    payAmount: number;
  }) => Promise<void>;
  deleteBillDebt: (id: string) => Promise<void>;
  addEntrustedFund: (params: {
    walletId: string;
    title: string;
    ownerName: string;
    purpose: EntrustedPurpose;
    amount: number;
    note?: string | null;
    alsoCreditWallet: boolean;
  }) => Promise<void>;
  releaseEntrustedFund: (params: {
    fundId: string;
    releaseAmount: number;
    alsoDebitWallet: boolean;
  }) => Promise<void>;
  deleteEntrustedFund: (id: string) => Promise<void>;
  addPlannedPurchase: (params: {
    title: string;
    categoryId: string;
    price: number;
    alternativePrice?: number | null;
    reviewDate: string;
    note?: string | null;
  }) => Promise<void>;
  markPlannedPurchaseStatus: (
    id: string,
    status: PlannedPurchaseStatus
  ) => Promise<void>;
  deletePlannedPurchase: (id: string) => Promise<void>;
  applyReplanAdjustments: (params: {
    newAllowanceDate: Date;
    budgetTrimById: Record<string, number>;
  }) => Promise<void>;
  dismissWeeklyCheckIn: (weekKey: string) => void;
  adoptWeeklyCheckInPlan: (insight: WeeklyCheckInInsight) => Promise<void>;
}

const FinanceContext = createContext<FinanceContextValue | null>(null);

const EMPTY_SNAPSHOT: FinanceSnapshot = {
  wallets: [],
  transactions: [],
  savingsGoals: [],
  budgets: [],
  billsDebts: [],
  entrustedFunds: [],
  plannedPurchases: [],
};

function makeId(): string {
  if (typeof crypto !== "undefined" && "randomUUID" in crypto) {
    return crypto.randomUUID();
  }
  return `id-${Date.now()}-${Math.random().toString(36).slice(2, 10)}`;
}

function nextCycleDateFromDay(cycleDay: number, now = new Date()): Date {
  const safeDay = Math.max(1, Math.min(28, cycleDay));
  let candidate = new Date(now.getFullYear(), now.getMonth(), safeDay);
  const today = new Date(now.getFullYear(), now.getMonth(), now.getDate());
  if (candidate <= today) {
    candidate = new Date(now.getFullYear(), now.getMonth() + 1, safeDay);
  }
  return candidate;
}

export function FinanceProvider({ children }: { children: React.ReactNode }) {
  const { user, profile, isInitializing: authInitializing } = useAuth();
  const uid = user?.uid ?? null;

  const [snapshot, setSnapshot] = useState<FinanceSnapshot>(EMPTY_SNAPSHOT);
  const [isLoading, setIsLoading] = useState(true);
  const [isSyncing, setIsSyncing] = useState(false);
  const [hiddenWalletIds, setHiddenWalletIds] = useState<Set<string>>(new Set());
  const [dismissedWeekKeys, setDismissedWeekKeys] = useState<Set<string>>(
    new Set()
  );
  const [nextAllowanceDate, setNextAllowanceDateState] = useState<Date>(() =>
    nextCycleDateFromDay(25)
  );
  const [scannerDraft, setScannerDraft] = useState<ScannerPrefillDraft | null>(
    null
  );
  const [toast, setToast] = useState<ToastNotice | null>(null);
  const [successOverlay, setSuccessOverlay] =
    useState<SuccessOverlayState | null>(null);

  const showToast = useCallback((title: string, subtitle?: string) => {
    const id = Date.now();
    setToast({ id, title, subtitle });
    window.setTimeout(() => {
      setToast((prev) => (prev?.id === id ? null : prev));
    }, 2800);
  }, []);

  const showSuccessOverlay = useCallback((data: SuccessOverlayState) => {
    setSuccessOverlay(data);
    playSuccessChime();
    launchSuccessConfetti();
  }, []);

  const dismissSuccessOverlay = useCallback(() => {
    setSuccessOverlay(null);
  }, []);

  const updateSnapshot = useCallback(
    (updater: (prev: FinanceSnapshot) => FinanceSnapshot) => {
      setSnapshot((prev) => {
        const next = updater(prev);
        saveLocalSnapshot(uid, next);
        return next;
      });
    },
    [uid]
  );

  // Reload data cleanly whenever active user changes
  useEffect(() => {
    if (authInitializing) return;
    let cancelled = false;
    setIsLoading(true);

    if (typeof window !== "undefined") {
      try {
        const savedDismissed = window.localStorage.getItem(
          `rupopi_web_dismissed_weeks_${uid ?? "guest"}`
        );
        if (savedDismissed) {
          setDismissedWeekKeys(new Set(JSON.parse(savedDismissed) as string[]));
        } else {
          setDismissedWeekKeys(new Set());
        }
        const savedAllowance = window.localStorage.getItem(
          `rupopi_web_allowance_date_${uid ?? "guest"}`
        );
        if (savedAllowance) {
          const parsed = new Date(savedAllowance);
          if (!Number.isNaN(parsed.getTime()) && parsed > new Date()) {
            setNextAllowanceDateState(parsed);
          } else {
            setNextAllowanceDateState(
              nextCycleDateFromDay(profile?.allowanceCycleDay ?? 25)
            );
          }
        } else {
          setNextAllowanceDateState(
            nextCycleDateFromDay(profile?.allowanceCycleDay ?? 25)
          );
        }
      } catch {
        // Ignore storage read issues
      }
    }

    loadFinanceSnapshot(getFirebaseDb(), uid).then((loaded) => {
      if (cancelled) return;
      setSnapshot(loaded);
      setIsLoading(false);
    });

    return () => {
      cancelled = true;
    };
  }, [authInitializing, uid, profile?.allowanceCycleDay]);

  const syncNow = useCallback(async () => {
    setIsSyncing(true);
    try {
      const loaded = await loadFinanceSnapshot(getFirebaseDb(), uid);
      setSnapshot(loaded);
    } finally {
      setIsSyncing(false);
    }
  }, [uid]);

  const resetDemoData = useCallback(async () => {
    if (uid) return;
    clearLocalSnapshot(null);
    const demo = createDemoSnapshot();
    saveLocalSnapshot(null, demo);
    setSnapshot(demo);
    showToast("Data Demo Direset", "Kembali ke contoh awal Rupopi");
  }, [showToast, uid]);

  const deleteAllCloudData = useCallback(async () => {
    if (!uid) return;
    await deleteAllCloudDataForUser(getFirebaseDb(), uid);
    setSnapshot(EMPTY_SNAPSHOT);
  }, [uid]);

  const setNextAllowanceDate = useCallback(
    (date: Date) => {
      setNextAllowanceDateState(date);
      if (typeof window !== "undefined") {
        window.localStorage.setItem(
          `rupopi_web_allowance_date_${uid ?? "guest"}`,
          date.toISOString()
        );
      }
    },
    [uid]
  );

  const syncAllowanceCycleDay = useCallback(
    (cycleDay: number) => {
      setNextAllowanceDate(nextCycleDateFromDay(cycleDay));
    },
    [setNextAllowanceDate]
  );

  const toggleWalletBalanceHidden = useCallback((walletId: string) => {
    setHiddenWalletIds((prev) => {
      const next = new Set(prev);
      if (next.has(walletId)) next.delete(walletId);
      else next.add(walletId);
      return next;
    });
  }, []);

  const toggleAllWalletBalancesHidden = useCallback(() => {
    setHiddenWalletIds((prev) => {
      const allIds = snapshot.wallets.map((w) => w.id);
      const allHidden =
        allIds.length > 0 && allIds.every((id) => prev.has(id));
      return allHidden ? new Set() : new Set(allIds);
    });
  }, [snapshot.wallets]);

  const addWallet = useCallback(
    async (params: {
      name: string;
      type: WalletType;
      accountSuffix: string;
      initialBalance: number;
      themeKey: WalletCardTheme;
    }) => {
      const wallet: WalletModel = {
        id: makeId(),
        name: params.name.trim() || "Dompet Baru",
        type: params.type,
        accountSuffix: params.accountSuffix.trim() || "0001",
        balance: params.initialBalance,
        themeKey: params.themeKey,
        isFrozen: false,
        isActive: true,
        sortOrder: snapshot.wallets.length,
        updatedAt: new Date().toISOString(),
      };
      updateSnapshot((prev) => ({ ...prev, wallets: [...prev.wallets, wallet] }));
      await cloudUpsertWallet(getFirebaseDb(), uid, wallet).catch(() => {});
    },
    [snapshot.wallets.length, uid, updateSnapshot]
  );

  const setInitialMainBalance = useCallback(
    async (balance: number) => {
      if (balance <= 0 || snapshot.wallets.length === 0) return;
      const first = snapshot.wallets[0];
      const updated: WalletModel = {
        ...first,
        balance: first.balance + balance,
        updatedAt: new Date().toISOString(),
      };
      updateSnapshot((prev) => ({
        ...prev,
        wallets: prev.wallets.map((w) => (w.id === first.id ? updated : w)),
      }));
      await cloudUpsertWallet(getFirebaseDb(), uid, updated).catch(() => {});
    },
    [snapshot.wallets, uid, updateSnapshot]
  );

  const toggleWalletFreeze = useCallback(
    async (walletId: string) => {
      let updatedWallet: WalletModel | null = null;
      updateSnapshot((prev) => ({
        ...prev,
        wallets: prev.wallets.map((w) => {
          if (w.id !== walletId) return w;
          updatedWallet = {
            ...w,
            isFrozen: !w.isFrozen,
            updatedAt: new Date().toISOString(),
          };
          return updatedWallet;
        }),
      }));
      if (updatedWallet) {
        await cloudUpsertWallet(getFirebaseDb(), uid, updatedWallet).catch(
          () => {}
        );
      }
    },
    [uid, updateSnapshot]
  );

  const toggleWalletActive = useCallback(
    async (walletId: string) => {
      let updatedWallet: WalletModel | null = null;
      updateSnapshot((prev) => ({
        ...prev,
        wallets: prev.wallets.map((w) => {
          if (w.id !== walletId) return w;
          updatedWallet = {
            ...w,
            isActive: !w.isActive,
            updatedAt: new Date().toISOString(),
          };
          return updatedWallet;
        }),
      }));
      if (updatedWallet) {
        await cloudUpsertWallet(getFirebaseDb(), uid, updatedWallet).catch(
          () => {}
        );
      }
    },
    [uid, updateSnapshot]
  );

  const deleteWallet = useCallback(
    async (walletId: string) => {
      updateSnapshot((prev) => ({
        ...prev,
        wallets: prev.wallets.filter((w) => w.id !== walletId),
      }));
      await cloudDeleteWallet(getFirebaseDb(), uid, walletId).catch(() => {});
    },
    [uid, updateSnapshot]
  );

  const addTransaction = useCallback(
    async (params: {
      walletId: string;
      destinationWalletId?: string | null;
      title: string;
      merchant?: string | null;
      categoryId: string;
      type: TransactionType;
      amount: number;
      discountAmount?: number;
      isEntrusted?: boolean;
      note?: string | null;
      occurredAt?: string;
      isFromReceipt?: boolean;
      receiptItems?: ReceiptLineItem[];
      receiptRawText?: string | null;
    }) => {
      const nowIso = new Date().toISOString();
      const tx: TransactionModel = {
        id: makeId(),
        walletId: params.walletId,
        destinationWalletId: params.destinationWalletId ?? null,
        title: params.title.trim() || "Transaksi",
        merchant: params.merchant?.trim() || null,
        categoryId: params.categoryId,
        type: params.type,
        amount: Math.max(0, params.amount),
        discountAmount: Math.max(0, params.discountAmount ?? 0),
        isEntrusted: Boolean(params.isEntrusted),
        note: params.note?.trim() || null,
        occurredAt: params.occurredAt ?? nowIso,
        isFromReceipt: Boolean(params.isFromReceipt),
        receiptItems: params.receiptItems ?? [],
        receiptRawText: params.receiptRawText ?? null,
        createdAt: nowIso,
      };

      const changedWallets: WalletModel[] = [];
      updateSnapshot((prev) => {
        const nextWallets = prev.wallets.map((w) => {
          if (w.id === tx.walletId) {
            const delta = tx.type === "income" ? tx.amount : -tx.amount;
            const nw = { ...w, balance: w.balance + delta, updatedAt: nowIso };
            changedWallets.push(nw);
            return nw;
          }
          if (tx.type === "transfer" && tx.destinationWalletId === w.id) {
            const nw = {
              ...w,
              balance: w.balance + tx.amount,
              updatedAt: nowIso,
            };
            changedWallets.push(nw);
            return nw;
          }
          return w;
        });

        const nextTx = [tx, ...prev.transactions].sort(
          (a, b) =>
            new Date(b.occurredAt).getTime() - new Date(a.occurredAt).getTime()
        );
        return { ...prev, wallets: nextWallets, transactions: nextTx };
      });

      const db = getFirebaseDb();
      await cloudInsertTransaction(db, uid, tx).catch(() => {});
      for (const cw of changedWallets) {
        await cloudUpsertWallet(db, uid, cw).catch(() => {});
      }
    },
    [uid, updateSnapshot]
  );

  const deleteTransaction = useCallback(
    async (txId: string) => {
      const target = snapshot.transactions.find((t) => t.id === txId);
      if (!target) return;
      const nowIso = new Date().toISOString();
      const changedWallets: WalletModel[] = [];

      updateSnapshot((prev) => {
        const nextWallets = prev.wallets.map((w) => {
          if (w.id === target.walletId) {
            const reverse =
              target.type === "income" ? -target.amount : target.amount;
            const nw = {
              ...w,
              balance: w.balance + reverse,
              updatedAt: nowIso,
            };
            changedWallets.push(nw);
            return nw;
          }
          if (
            target.type === "transfer" &&
            target.destinationWalletId === w.id
          ) {
            const nw = {
              ...w,
              balance: w.balance - target.amount,
              updatedAt: nowIso,
            };
            changedWallets.push(nw);
            return nw;
          }
          return w;
        });
        return {
          ...prev,
          wallets: nextWallets,
          transactions: prev.transactions.filter((t) => t.id !== txId),
        };
      });

      const db = getFirebaseDb();
      await cloudDeleteTransaction(db, uid, txId).catch(() => {});
      for (const cw of changedWallets) {
        await cloudUpsertWallet(db, uid, cw).catch(() => {});
      }
      showToast("Transaksi Dihapus", "Saldo dompet disesuaikan otomatis");
    },
    [showToast, snapshot.transactions, uid, updateSnapshot]
  );

  const addSavingsGoal = useCallback(
    async (params: {
      title: string;
      targetAmount: number;
      currentAmount?: number;
      deadline?: string | null;
      colorHex: string;
      iconKey: string;
      note?: string | null;
    }) => {
      const goal: SavingsGoalModel = {
        id: makeId(),
        title: params.title.trim() || "Target Tabungan",
        targetAmount: Math.max(1, params.targetAmount),
        currentAmount: Math.max(0, params.currentAmount ?? 0),
        deadline: params.deadline ?? null,
        colorHex: params.colorHex,
        iconKey: params.iconKey,
        note: params.note?.trim() || null,
        contributions: [],
        updatedAt: new Date().toISOString(),
      };
      updateSnapshot((prev) => ({
        ...prev,
        savingsGoals: [goal, ...prev.savingsGoals],
      }));
      await cloudUpsertSavingsGoal(getFirebaseDb(), uid, goal).catch(() => {});
    },
    [uid, updateSnapshot]
  );

  const contributeToGoal = useCallback(
    async (params: {
      goalId: string;
      walletId: string;
      amount: number;
      note?: string | null;
    }) => {
      const goal = snapshot.savingsGoals.find((g) => g.id === params.goalId);
      if (!goal || params.amount <= 0) return;
      const nowIso = new Date().toISOString();
      const contribution = {
        id: makeId(),
        goalId: goal.id,
        walletId: params.walletId,
        amount: params.amount,
        note: params.note?.trim() || null,
        contributedAt: nowIso,
      };
      const updatedGoal: SavingsGoalModel = {
        ...goal,
        currentAmount: goal.currentAmount + params.amount,
        contributions: [contribution, ...goal.contributions],
        updatedAt: nowIso,
      };

      updateSnapshot((prev) => ({
        ...prev,
        savingsGoals: prev.savingsGoals.map((g) =>
          g.id === goal.id ? updatedGoal : g
        ),
      }));

      await addTransaction({
        walletId: params.walletId,
        title: `Tabungan: ${goal.title}`,
        merchant: "Tabungan Rupopi",
        categoryId: "savings_out",
        type: "savings",
        amount: params.amount,
        note: params.note ?? `Setoran untuk ${goal.title}`,
        occurredAt: nowIso,
      });

      const db = getFirebaseDb();
      await cloudUpsertSavingsGoal(db, uid, updatedGoal).catch(() => {});
      await cloudInsertContribution(db, uid, contribution).catch(() => {});
    },
    [addTransaction, snapshot.savingsGoals, uid, updateSnapshot]
  );

  const deleteSavingsGoal = useCallback(
    async (goalId: string) => {
      updateSnapshot((prev) => ({
        ...prev,
        savingsGoals: prev.savingsGoals.filter((g) => g.id !== goalId),
      }));
      await cloudDeleteSavingsGoal(getFirebaseDb(), uid, goalId).catch(
        () => {}
      );
    },
    [uid, updateSnapshot]
  );

  const upsertBudget = useCallback(
    async (params: { categoryId: string; limitAmount: number }) => {
      const mk = monthKey(new Date());
      const existing = snapshot.budgets.find(
        (b) => b.categoryId === params.categoryId && b.monthKey === mk
      );
      const budget: BudgetModel = {
        id: existing?.id ?? makeId(),
        categoryId: params.categoryId,
        monthKey: mk,
        limitAmount: Math.max(1, params.limitAmount),
        warningThreshold: existing?.warningThreshold ?? 0.8,
        updatedAt: new Date().toISOString(),
      };
      updateSnapshot((prev) => ({
        ...prev,
        budgets: existing
          ? prev.budgets.map((b) => (b.id === existing.id ? budget : b))
          : [...prev.budgets, budget],
      }));
      await cloudUpsertBudget(getFirebaseDb(), uid, budget).catch(() => {});
    },
    [snapshot.budgets, uid, updateSnapshot]
  );

  const deleteBudget = useCallback(
    async (budgetId: string) => {
      updateSnapshot((prev) => ({
        ...prev,
        budgets: prev.budgets.filter((b) => b.id !== budgetId),
      }));
      await cloudDeleteBudget(getFirebaseDb(), uid, budgetId).catch(() => {});
    },
    [uid, updateSnapshot]
  );

  const addBillDebt = useCallback(
    async (params: {
      kind: BillDebtKind;
      title: string;
      counterparty: string;
      categoryId: string;
      amount: number;
      dueDate: string;
      isRecurring?: boolean;
      note?: string | null;
    }) => {
      const item: BillDebtModel = {
        id: makeId(),
        kind: params.kind,
        title: params.title.trim() || "Tagihan",
        counterparty: params.counterparty.trim() || "-",
        categoryId: params.categoryId || "bills",
        amount: Math.max(1, params.amount),
        paidAmount: 0,
        dueDate: params.dueDate,
        isRecurring: Boolean(params.isRecurring),
        recurrenceDay: params.isRecurring
          ? new Date(params.dueDate).getDate()
          : null,
        status: "pending",
        note: params.note?.trim() || null,
        updatedAt: new Date().toISOString(),
      };
      updateSnapshot((prev) => ({
        ...prev,
        billsDebts: [...prev.billsDebts, item].sort(
          (a, b) =>
            new Date(a.dueDate).getTime() - new Date(b.dueDate).getTime()
        ),
      }));
      await cloudUpsertBillDebt(getFirebaseDb(), uid, item).catch(() => {});
    },
    [uid, updateSnapshot]
  );

  const payBillDebt = useCallback(
    async (params: { itemId: string; walletId: string; payAmount: number }) => {
      const item = snapshot.billsDebts.find((b) => b.id === params.itemId);
      if (!item || params.payAmount <= 0) return;
      const nextPaid = Math.min(item.amount, item.paidAmount + params.payAmount);
      const nextStatus: BillDebtModel["status"] =
        nextPaid >= item.amount
          ? "paid"
          : nextPaid > 0
            ? "partial"
            : "pending";
      const updated: BillDebtModel = {
        ...item,
        paidAmount: nextPaid,
        status: nextStatus,
        updatedAt: new Date().toISOString(),
      };
      updateSnapshot((prev) => ({
        ...prev,
        billsDebts: prev.billsDebts.map((b) =>
          b.id === item.id ? updated : b
        ),
      }));

      await addTransaction({
        walletId: params.walletId,
        title:
          item.kind === "receivable"
            ? `Pelunasan Piutang: ${item.title}`
            : `Bayar: ${item.title}`,
        merchant: item.counterparty,
        categoryId: item.kind === "receivable" ? "other_income" : item.categoryId,
        type: item.kind === "receivable" ? "income" : "expense",
        amount: params.payAmount,
        note: `Tagihan / catatan ${item.counterparty}`,
      });

      await cloudUpsertBillDebt(getFirebaseDb(), uid, updated).catch(() => {});
    },
    [addTransaction, snapshot.billsDebts, uid, updateSnapshot]
  );

  const deleteBillDebt = useCallback(
    async (id: string) => {
      updateSnapshot((prev) => ({
        ...prev,
        billsDebts: prev.billsDebts.filter((b) => b.id !== id),
      }));
      await cloudDeleteBillDebt(getFirebaseDb(), uid, id).catch(() => {});
    },
    [uid, updateSnapshot]
  );

  const addEntrustedFund = useCallback(
    async (params: {
      walletId: string;
      title: string;
      ownerName: string;
      purpose: EntrustedPurpose;
      amount: number;
      note?: string | null;
      alsoCreditWallet: boolean;
    }) => {
      const nowIso = new Date().toISOString();
      const fund: EntrustedFundModel = {
        id: makeId(),
        walletId: params.walletId,
        title: params.title.trim() || "Dana Titipan",
        ownerName: params.ownerName.trim() || "-",
        purpose: params.purpose,
        amount: Math.max(1, params.amount),
        releasedAmount: 0,
        isSettled: false,
        note: params.note?.trim() || null,
        createdAt: nowIso,
        updatedAt: nowIso,
      };

      updateSnapshot((prev) => ({
        ...prev,
        entrustedFunds: [fund, ...prev.entrustedFunds],
      }));

      if (params.alsoCreditWallet) {
        await addTransaction({
          walletId: params.walletId,
          title: `Titipan: ${fund.title}`,
          merchant: fund.ownerName,
          categoryId: "other_income",
          type: "income",
          amount: fund.amount,
          isEntrusted: true,
          note: `Uang titipan dari ${fund.ownerName}`,
          occurredAt: nowIso,
        });
      }

      await cloudUpsertEntrustedFund(getFirebaseDb(), uid, fund).catch(
        () => {}
      );
    },
    [addTransaction, uid, updateSnapshot]
  );

  const releaseEntrustedFund = useCallback(
    async (params: {
      fundId: string;
      releaseAmount: number;
      alsoDebitWallet: boolean;
    }) => {
      const fund = snapshot.entrustedFunds.find((f) => f.id === params.fundId);
      if (!fund || params.releaseAmount <= 0) return;
      const nextReleased = Math.min(
        fund.amount,
        fund.releasedAmount + params.releaseAmount
      );
      const updated: EntrustedFundModel = {
        ...fund,
        releasedAmount: nextReleased,
        isSettled: nextReleased >= fund.amount,
        updatedAt: new Date().toISOString(),
      };
      updateSnapshot((prev) => ({
        ...prev,
        entrustedFunds: prev.entrustedFunds.map((f) =>
          f.id === fund.id ? updated : f
        ),
      }));

      if (params.alsoDebitWallet) {
        await addTransaction({
          walletId: fund.walletId,
          title: `Salurkan Titipan: ${fund.title}`,
          merchant: fund.ownerName,
          categoryId: "other_expense",
          type: "expense",
          amount: params.releaseAmount,
          isEntrusted: true,
          note: `Penyaluran titipan milik ${fund.ownerName}`,
        });
      }

      await cloudUpsertEntrustedFund(getFirebaseDb(), uid, updated).catch(
        () => {}
      );
    },
    [addTransaction, snapshot.entrustedFunds, uid, updateSnapshot]
  );

  const deleteEntrustedFund = useCallback(
    async (id: string) => {
      updateSnapshot((prev) => ({
        ...prev,
        entrustedFunds: prev.entrustedFunds.filter((f) => f.id !== id),
      }));
      await cloudDeleteEntrustedFund(getFirebaseDb(), uid, id).catch(() => {});
    },
    [uid, updateSnapshot]
  );

  const addPlannedPurchase = useCallback(
    async (params: {
      title: string;
      categoryId: string;
      price: number;
      alternativePrice?: number | null;
      reviewDate: string;
      note?: string | null;
    }) => {
      const nowIso = new Date().toISOString();
      const item: PlannedPurchaseModel = {
        id: makeId(),
        title: params.title.trim() || "Rencana Belanja",
        categoryId: params.categoryId || "shopping",
        price: Math.max(1, params.price),
        alternativePrice:
          params.alternativePrice && params.alternativePrice > 0
            ? params.alternativePrice
            : null,
        reviewDate: params.reviewDate,
        status: "saved",
        note: params.note?.trim() || null,
        createdAt: nowIso,
        updatedAt: nowIso,
      };
      updateSnapshot((prev) => ({
        ...prev,
        plannedPurchases: [item, ...prev.plannedPurchases],
      }));
      await cloudUpsertPlannedPurchase(getFirebaseDb(), uid, item).catch(
        () => {}
      );
    },
    [uid, updateSnapshot]
  );

  const markPlannedPurchaseStatus = useCallback(
    async (id: string, status: PlannedPurchaseStatus) => {
      const item = snapshot.plannedPurchases.find((p) => p.id === id);
      if (!item) return;
      const updated: PlannedPurchaseModel = {
        ...item,
        status,
        updatedAt: new Date().toISOString(),
      };
      updateSnapshot((prev) => ({
        ...prev,
        plannedPurchases: prev.plannedPurchases.map((p) =>
          p.id === id ? updated : p
        ),
      }));
      await cloudUpsertPlannedPurchase(getFirebaseDb(), uid, updated).catch(
        () => {}
      );
    },
    [snapshot.plannedPurchases, uid, updateSnapshot]
  );

  const deletePlannedPurchase = useCallback(
    async (id: string) => {
      updateSnapshot((prev) => ({
        ...prev,
        plannedPurchases: prev.plannedPurchases.filter((p) => p.id !== id),
      }));
      await cloudDeletePlannedPurchase(getFirebaseDb(), uid, id).catch(
        () => {}
      );
    },
    [uid, updateSnapshot]
  );

  const applyReplanAdjustments = useCallback(
    async (params: {
      newAllowanceDate: Date;
      budgetTrimById: Record<string, number>;
    }) => {
      setNextAllowanceDate(params.newAllowanceDate);
      const updatedBudgets: BudgetModel[] = [];
      updateSnapshot((prev) => ({
        ...prev,
        budgets: prev.budgets.map((b) => {
          const trim = params.budgetTrimById[b.id] ?? 0;
          if (trim <= 0) return b;
          const next = {
            ...b,
            limitAmount: Math.max(10000, b.limitAmount - trim),
            updatedAt: new Date().toISOString(),
          };
          updatedBudgets.push(next);
          return next;
        }),
      }));
      const db = getFirebaseDb();
      for (const b of updatedBudgets) {
        await cloudUpsertBudget(db, uid, b).catch(() => {});
      }
      showToast("Rencana Disusun Ulang", "Jadwal kiriman dan budget diperbarui");
    },
    [setNextAllowanceDate, showToast, uid, updateSnapshot]
  );

  const dismissWeeklyCheckIn = useCallback(
    (weekKey: string) => {
      setDismissedWeekKeys((prev) => {
        const next = new Set(prev);
        next.add(weekKey);
        if (typeof window !== "undefined") {
          window.localStorage.setItem(
            `rupopi_web_dismissed_weeks_${uid ?? "guest"}`,
            JSON.stringify(Array.from(next))
          );
        }
        return next;
      });
      showToast("Ditandai Kejadian Sekali Saja", "Rencana bulan ini tetap sama");
    },
    [showToast, uid]
  );

  const adoptWeeklyCheckInPlan = useCallback(
    async (insight: WeeklyCheckInInsight) => {
      await upsertBudget({
        categoryId: insight.categoryId,
        limitAmount: insight.suggestedNextMonthlyBudget,
      });
      setDismissedWeekKeys((prev) => {
        const next = new Set(prev);
        next.add(insight.weekKey);
        if (typeof window !== "undefined") {
          window.localStorage.setItem(
            `rupopi_web_dismissed_weeks_${uid ?? "guest"}`,
            JSON.stringify(Array.from(next))
          );
        }
        return next;
      });
      showToast(
        `Budget ${insight.categoryLabel} Diperbarui`,
        `Patokan baru ${formatRupiah(insight.suggestedNextMonthlyBudget)}/bulan`
      );
    },
    [showToast, uid, upsertBudget]
  );

  const consumeScannerDraft = useCallback(() => {
    const current = scannerDraft;
    if (current) setScannerDraft(null);
    return current;
  }, [scannerDraft]);

  // ---------- Computed Derived Metrics ----------

  const derived = useMemo(() => {
    const now = new Date();
    const curMonth = monthKey(now);
    const walletsById: Record<string, WalletModel> = {};
    for (const w of snapshot.wallets) walletsById[w.id] = w;

    const totalBalance = snapshot.wallets
      .filter((w) => w.isActive)
      .reduce((s, w) => s + w.balance, 0);

    let currentMonthIncome = 0;
    let currentMonthExpense = 0;
    let totalAllTimeExpense = 0;
    let currentMonthSavings = 0;
    let currentMonthVoucherSavings = 0;
    let currentMonthVoucherCount = 0;
    let totalAllTimeVoucherSavings = 0;
    const currentMonthSpendByCategory: Record<string, number> = {};

    for (const tx of snapshot.transactions) {
      const dt = new Date(tx.occurredAt);
      const isCurMonth =
        dt.getFullYear() === now.getFullYear() &&
        dt.getMonth() === now.getMonth();

      if (tx.discountAmount > 0) {
        totalAllTimeVoucherSavings += tx.discountAmount;
      }
      if (tx.type === "expense" && !tx.isEntrusted) {
        totalAllTimeExpense += tx.amount;
      }
      if (isCurMonth) {
        if (tx.type === "income" && !tx.isEntrusted) {
          currentMonthIncome += tx.amount;
        } else if (tx.type === "expense" && !tx.isEntrusted) {
          currentMonthExpense += tx.amount;
          currentMonthSpendByCategory[tx.categoryId] =
            (currentMonthSpendByCategory[tx.categoryId] ?? 0) + tx.amount;
        } else if (tx.type === "savings") {
          currentMonthSavings += tx.amount;
        }
        if (tx.discountAmount > 0) {
          currentMonthVoucherSavings += tx.discountAmount;
          currentMonthVoucherCount += 1;
        }
      }
    }

    const savedOrNet =
      currentMonthSavings > 0
        ? currentMonthSavings
        : Math.max(0, currentMonthIncome - currentMonthExpense);
    const monthlySavingsRate =
      currentMonthIncome > 0
        ? Math.min(100, Math.max(0, (savedOrNet / currentMonthIncome) * 100))
        : 0;

    const currentMonthBudgets = snapshot.budgets.filter(
      (b) => b.monthKey === curMonth
    );

    const totalSavingsCollected = snapshot.savingsGoals.reduce(
      (s, g) => s + g.currentAmount,
      0
    );
    const totalSavingsTarget = snapshot.savingsGoals.reduce(
      (s, g) => s + g.targetAmount,
      0
    );

    const activeEntrustedFunds = snapshot.entrustedFunds.filter(
      (f) => !f.isSettled
    );
    const activePlannedPurchases = snapshot.plannedPurchases.filter(
      (p) => p.status === "saved"
    );

    const safeToSpendSummary = computeSafeToSpend({
      wallets: snapshot.wallets,
      entrustedFunds: snapshot.entrustedFunds,
      billsDebts: snapshot.billsDebts,
      currentMonthBudgets,
      currentMonthSpendByCategory,
      nextAllowanceDate,
      now,
    });

    const weeklyCheckInInsight = computeWeeklyCheckIn({
      transactions: snapshot.transactions,
      currentMonthBudgets,
      dismissedWeekKeys,
      now,
    });

    const activeAlerts: FinanceAlert[] = [];
    for (const b of currentMonthBudgets) {
      const spent = currentMonthSpendByCategory[b.categoryId] ?? 0;
      const ratio = spent / Math.max(1, b.limitAmount);
      if (ratio >= b.warningThreshold) {
        const cat = getCategoryById(b.categoryId);
        activeAlerts.push({
          id: `budget-${b.id}`,
          title:
            ratio >= 1
              ? `Budget ${cat.label} Terlampaui`
              : `Budget ${cat.label} Hampir Penuh`,
          subtitle: `${Math.round(ratio * 100)}% terpakai (${formatRupiah(spent)})`,
          isCritical: ratio >= 1,
        });
      }
    }
    for (const item of snapshot.billsDebts) {
      if (item.status === "paid" || item.kind === "receivable") continue;
      const diff = Math.round(
        (new Date(item.dueDate).getTime() - now.getTime()) /
          (1000 * 60 * 60 * 24)
      );
      if (diff <= 5) {
        activeAlerts.push({
          id: `bill-${item.id}`,
          title:
            diff < 0
              ? `${item.title} Terlambat ${Math.abs(diff)} Hari`
              : diff === 0
                ? `${item.title} Jatuh Tempo Hari Ini`
                : `${item.title} Jatuh Tempo ${diff} Hari Lagi`,
          subtitle: `${item.counterparty} - ${formatRupiah(item.amount - item.paidAmount)}`,
          isCritical: diff <= 1,
        });
      }
    }

    const cashflowLastMonths: MonthlyCashflowPoint[] = [];
    for (let i = 3; i >= 0; i--) {
      const m = new Date(now.getFullYear(), now.getMonth() - i, 1);
      let inc = 0;
      let exp = 0;
      for (const tx of snapshot.transactions) {
        const dt = new Date(tx.occurredAt);
        if (dt.getFullYear() === m.getFullYear() && dt.getMonth() === m.getMonth()) {
          if (tx.type === "income" && !tx.isEntrusted) inc += tx.amount;
          if (tx.type === "expense" && !tx.isEntrusted) exp += tx.amount;
        }
      }
      cashflowLastMonths.push({
        year: m.getFullYear(),
        month: m.getMonth() + 1,
        label: monthShortName(m.getMonth() + 1),
        income: inc,
        expense: exp,
      });
    }

    const areAllWalletBalancesHidden =
      snapshot.wallets.length > 0 &&
      snapshot.wallets.every((w) => hiddenWalletIds.has(w.id));

    return {
      walletsById,
      totalBalance,
      totalPersonalBalance: safeToSpendSummary.personalBalance,
      totalEntrustedHeld: safeToSpendSummary.totalEntrustedHeld,
      currentMonthIncome,
      currentMonthExpense,
      totalAllTimeExpense,
      currentMonthSpendByCategory,
      currentMonthVoucherSavings,
      currentMonthVoucherCount,
      totalAllTimeVoucherSavings,
      monthlySavingsRate,
      currentMonthBudgets,
      totalSavingsCollected,
      totalSavingsTarget,
      activeEntrustedFunds,
      activePlannedPurchases,
      safeToSpendSummary,
      weeklyCheckInInsight,
      activeAlerts,
      cashflowLastMonths,
      areAllWalletBalancesHidden,
    };
  }, [dismissedWeekKeys, hiddenWalletIds, nextAllowanceDate, snapshot]);

  const value: FinanceContextValue = {
    snapshot,
    wallets: snapshot.wallets,
    transactions: snapshot.transactions,
    savingsGoals: snapshot.savingsGoals,
    budgets: snapshot.budgets,
    billsDebts: snapshot.billsDebts,
    entrustedFunds: snapshot.entrustedFunds,
    plannedPurchases: snapshot.plannedPurchases,
    isLoading,
    isSyncing,
    hiddenWalletIds,
    nextAllowanceDate,
    scannerDraft,
    toast,
    successOverlay,
    showToast,
    showSuccessOverlay,
    dismissSuccessOverlay,
    setScannerDraft,
    consumeScannerDraft,
    syncNow,
    resetDemoData,
    deleteAllCloudData,
    setNextAllowanceDate,
    syncAllowanceCycleDay,
    toggleWalletBalanceHidden,
    toggleAllWalletBalancesHidden,
    addWallet,
    setInitialMainBalance,
    toggleWalletFreeze,
    toggleWalletActive,
    deleteWallet,
    addTransaction,
    deleteTransaction,
    addSavingsGoal,
    contributeToGoal,
    deleteSavingsGoal,
    upsertBudget,
    deleteBudget,
    addBillDebt,
    payBillDebt,
    deleteBillDebt,
    addEntrustedFund,
    releaseEntrustedFund,
    deleteEntrustedFund,
    addPlannedPurchase,
    markPlannedPurchaseStatus,
    deletePlannedPurchase,
    applyReplanAdjustments,
    dismissWeeklyCheckIn,
    adoptWeeklyCheckInPlan,
    ...derived,
  };

  return (
    <FinanceContext.Provider value={value}>{children}</FinanceContext.Provider>
  );
}

export function useFinance(): FinanceContextValue {
  const ctx = useContext(FinanceContext);
  if (!ctx) throw new Error("useFinance must be used inside FinanceProvider");
  return ctx;
}
