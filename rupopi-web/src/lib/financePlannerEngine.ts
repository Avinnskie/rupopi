import {
  getCategoryById,
  type BillDebtModel,
  type BudgetModel,
  type EntrustedFundModel,
  type SavingsGoalModel,
  type TransactionModel,
  type WalletModel,
} from "@/data";

export interface SafeToSpendSummary {
  totalWalletBalance: number;
  totalEntrustedHeld: number;
  personalBalance: number;
  upcomingBillsDue: number;
  remainingBudgetNeed: number;
  safeToSpend: number;
  daysUntilAllowance: number;
  nextAllowanceDate: Date;
  isDeficit: boolean;
  deficitAmount: number;
}

export interface TryFirstSimulation {
  safeToSpend: number;
  itemPrice: number;
  remainingIfBuy: number;
  shortfall: number;
  suggestedAlternativePrice: number;
  alternativePrice: number | null;
  remainingIfAlternative: number | null;
  isAffordable: boolean;
  isAlternativeAffordable: boolean;
}

export interface ImpactedObligation {
  title: string;
  subtitle: string;
  requiredAmount: number;
  shortfallAmount: number;
  isBill: boolean;
}

export interface ReplanPreview {
  baseSafeToSpend: number;
  delayDays: number;
  extraDelayCost: number;
  unexpectedExpense: number;
  budgetReductionTotal: number;
  savingsPausedTotal: number;
  beforeBalance: number;
  afterBalance: number;
  firstImpacted: ImpactedObligation | null;
  newAllowanceDate: Date;
  isRecovered: boolean;
  remainingShortfall: number;
  totalRelief: number;
}

export interface WeeklyCheckInInsight {
  weekKey: string;
  categoryId: string;
  categoryLabel: string;
  thisWeekSpent: number;
  expectedWeeklySpent: number;
  deltaAmount: number;
  suggestedNextMonthlyBudget: number;
  headline: string;
  detail: string;
  isOverspend: boolean;
  voucherSavedThisWeek: number;
}

function dayOnly(d: Date): Date {
  return new Date(d.getFullYear(), d.getMonth(), d.getDate());
}

export function getSuggestedMonthlyDeposit(goal: SavingsGoalModel): number {
  const remaining = Math.max(0, goal.targetAmount - goal.currentAmount);
  if (remaining <= 0) return 0;
  if (!goal.deadline) return Math.ceil(remaining / 6);
  const now = new Date();
  const dl = new Date(goal.deadline);
  const monthsLeft = Math.max(
    1,
    Math.ceil((dl.getTime() - now.getTime()) / (1000 * 60 * 60 * 24 * 30))
  );
  return Math.ceil(remaining / monthsLeft);
}

export function computeSafeToSpend(params: {
  wallets: WalletModel[];
  entrustedFunds: EntrustedFundModel[];
  billsDebts: BillDebtModel[];
  currentMonthBudgets: BudgetModel[];
  currentMonthSpendByCategory: Record<string, number>;
  nextAllowanceDate: Date;
  now?: Date;
}): SafeToSpendSummary {
  const ref = params.now ?? new Date();
  const today = dayOnly(ref);
  const allowanceDay = dayOnly(params.nextAllowanceDate);
  const diffDays = Math.round(
    (allowanceDay.getTime() - today.getTime()) / (1000 * 60 * 60 * 24)
  );
  const daysLeft = Math.max(1, Math.min(365, diffDays));

  const activeWallets = params.wallets.filter((w) => w.isActive);
  const activeIds = new Set(activeWallets.map((w) => w.id));
  const totalWalletBalance = activeWallets.reduce((s, w) => s + w.balance, 0);

  const totalEntrustedHeld = params.entrustedFunds
    .filter((f) => !f.isSettled && activeIds.has(f.walletId))
    .reduce((s, f) => s + Math.max(0, f.amount - f.releasedAmount), 0);

  const personalBalance = totalWalletBalance - totalEntrustedHeld;

  const upcomingBillsDue = params.billsDebts
    .filter((b) => {
      if (b.kind === "receivable" || b.status === "paid") return false;
      const due = dayOnly(new Date(b.dueDate));
      return due <= allowanceDay;
    })
    .reduce((s, b) => s + Math.max(0, b.amount - b.paidAmount), 0);

  const remainingBudgetNeed = params.currentMonthBudgets.reduce((s, b) => {
    const spent = params.currentMonthSpendByCategory[b.categoryId] ?? 0;
    return s + Math.max(0, b.limitAmount - spent);
  }, 0);

  const safeToSpend = personalBalance - upcomingBillsDue - remainingBudgetNeed;

  return {
    totalWalletBalance,
    totalEntrustedHeld,
    personalBalance,
    upcomingBillsDue,
    remainingBudgetNeed,
    safeToSpend,
    daysUntilAllowance: daysLeft,
    nextAllowanceDate: allowanceDay,
    isDeficit: safeToSpend < 0,
    deficitAmount: safeToSpend < 0 ? -safeToSpend : 0,
  };
}

export function simulateTryFirst(params: {
  safeToSpend: number;
  itemPrice: number;
  alternativePrice?: number | null;
}): TryFirstSimulation {
  const remainingIfBuy = params.safeToSpend - params.itemPrice;
  const shortfall = remainingIfBuy < 0 ? -remainingIfBuy : 0;

  let suggestedAlt = 0;
  if (params.safeToSpend > 10000) {
    const raw = Math.max(
      5000,
      Math.min(params.safeToSpend - 5000, params.safeToSpend * 0.85)
    );
    suggestedAlt = Math.floor(raw / 5000) * 5000;
  }

  const alt =
    params.alternativePrice != null && params.alternativePrice > 0
      ? params.alternativePrice
      : null;
  const remainingIfAlt = alt !== null ? params.safeToSpend - alt : null;

  return {
    safeToSpend: params.safeToSpend,
    itemPrice: params.itemPrice,
    remainingIfBuy,
    shortfall,
    suggestedAlternativePrice: suggestedAlt,
    alternativePrice: alt,
    remainingIfAlternative: remainingIfAlt,
    isAffordable: remainingIfBuy >= 0,
    isAlternativeAffordable: remainingIfAlt !== null && remainingIfAlt >= 0,
  };
}

export function computeReplanPreview(params: {
  baseSummary: SafeToSpendSummary;
  billsDebts: BillDebtModel[];
  currentMonthBudgets: BudgetModel[];
  currentMonthSpendByCategory: Record<string, number>;
  savingsGoals: SavingsGoalModel[];
  delayDays: number;
  unexpectedExpense: number;
  budgetTrimById: Record<string, number>;
  pausedSavingsGoalIds: Set<string>;
}): ReplanPreview {
  const { baseSummary } = params;
  const dailyEssentialRate =
    baseSummary.daysUntilAllowance > 0
      ? Math.min(
          250000,
          Math.max(
            0,
            baseSummary.remainingBudgetNeed / baseSummary.daysUntilAllowance
          )
        )
      : 0;
  const extraDelayCost = Math.round(params.delayDays * dailyEssentialRate);
  const beforeBalance =
    baseSummary.safeToSpend - extraDelayCost - params.unexpectedExpense;

  const budgetReductionTotal = Object.values(params.budgetTrimById).reduce(
    (s, v) => s + Math.max(0, v),
    0
  );
  const savingsPausedTotal = params.savingsGoals
    .filter(
      (g) =>
        params.pausedSavingsGoalIds.has(g.id) && g.currentAmount < g.targetAmount
    )
    .reduce((s, g) => s + getSuggestedMonthlyDeposit(g), 0);

  const afterBalance =
    beforeBalance + budgetReductionTotal + savingsPausedTotal;

  const newAllowanceDate = new Date(baseSummary.nextAllowanceDate);
  newAllowanceDate.setDate(newAllowanceDate.getDate() + params.delayDays);

  let firstImpacted: ImpactedObligation | null = null;
  if (beforeBalance < 0) {
    const shortage = -beforeBalance;
    const today = dayOnly(new Date());
    const upcomingPayables = params.billsDebts
      .filter((b) => b.kind !== "receivable" && b.status !== "paid")
      .sort(
        (a, b) => new Date(a.dueDate).getTime() - new Date(b.dueDate).getTime()
      );

    if (upcomingPayables.length > 0) {
      const first = upcomingPayables[0];
      const days = Math.round(
        (dayOnly(new Date(first.dueDate)).getTime() - today.getTime()) /
          (1000 * 60 * 60 * 24)
      );
      const dueLabel =
        days < 0
          ? `Terlambat ${Math.abs(days)} hari`
          : days === 0
            ? "Jatuh tempo hari ini"
            : `Jatuh tempo ${days} hari lagi`;
      firstImpacted = {
        title: first.title,
        subtitle: `${first.counterparty} - ${dueLabel}`,
        requiredAmount: Math.max(0, first.amount - first.paidAmount),
        shortfallAmount: shortage,
        isBill: true,
      };
    } else if (params.currentMonthBudgets.length > 0) {
      const sortedBudgets = [...params.currentMonthBudgets].sort((a, b) => {
        const remA = Math.max(
          0,
          a.limitAmount - (params.currentMonthSpendByCategory[a.categoryId] ?? 0)
        );
        const remB = Math.max(
          0,
          b.limitAmount - (params.currentMonthSpendByCategory[b.categoryId] ?? 0)
        );
        return remB - remA;
      });
      const top = sortedBudgets[0];
      const cat = getCategoryById(top.categoryId);
      const rem = Math.max(
        0,
        top.limitAmount -
          (params.currentMonthSpendByCategory[top.categoryId] ?? 0)
      );
      firstImpacted = {
        title: `Budget ${cat.label}`,
        subtitle: "Kebutuhan bulanan terdampak pertama",
        requiredAmount: rem,
        shortfallAmount: shortage,
        isBill: false,
      };
    }
  }

  return {
    baseSafeToSpend: baseSummary.safeToSpend,
    delayDays: params.delayDays,
    extraDelayCost,
    unexpectedExpense: params.unexpectedExpense,
    budgetReductionTotal,
    savingsPausedTotal,
    beforeBalance,
    afterBalance,
    firstImpacted,
    newAllowanceDate,
    isRecovered: afterBalance >= 0,
    remainingShortfall: afterBalance < 0 ? -afterBalance : 0,
    totalRelief: budgetReductionTotal + savingsPausedTotal,
  };
}

export function computeWeeklyCheckIn(params: {
  transactions: TransactionModel[];
  currentMonthBudgets: BudgetModel[];
  dismissedWeekKeys: Set<string>;
  now?: Date;
}): WeeklyCheckInInsight | null {
  const ref = params.now ?? new Date();
  const todayEnd = new Date(
    ref.getFullYear(),
    ref.getMonth(),
    ref.getDate(),
    23,
    59,
    59
  );
  const weekStart = new Date(todayEnd.getTime() - 7 * 24 * 60 * 60 * 1000);
  const prevWeekStart = new Date(todayEnd.getTime() - 14 * 24 * 60 * 60 * 1000);

  const jan1 = new Date(ref.getFullYear(), 0, 1);
  const dayOfYear = Math.floor(
    (ref.getTime() - jan1.getTime()) / (1000 * 60 * 60 * 24)
  ) + 1;
  const isoWeekday = ref.getDay() === 0 ? 7 : ref.getDay();
  const weekNum = Math.max(
    1,
    Math.min(53, Math.floor((dayOfYear - isoWeekday + 10) / 7))
  );
  const weekKey = `${ref.getFullYear()}-W${String(weekNum).padStart(2, "0")}`;

  if (params.dismissedWeekKeys.has(weekKey)) return null;

  const personalExpenses = params.transactions.filter(
    (t) => t.type === "expense" && !t.isEntrusted
  );

  const thisWeekByCat: Record<string, number> = {};
  const prevWeekByCat: Record<string, number> = {};
  let voucherSavedThisWeek = 0;

  for (const tx of personalExpenses) {
    const dt = new Date(tx.occurredAt);
    if (dt > weekStart && dt <= todayEnd) {
      thisWeekByCat[tx.categoryId] =
        (thisWeekByCat[tx.categoryId] ?? 0) + tx.amount;
      voucherSavedThisWeek += tx.discountAmount ?? 0;
    } else if (dt > prevWeekStart && dt <= weekStart) {
      prevWeekByCat[tx.categoryId] =
        (prevWeekByCat[tx.categoryId] ?? 0) + tx.amount;
    }
  }

  const entries = Object.entries(thisWeekByCat);
  if (entries.length === 0) return null;

  const budgetByCat = Object.fromEntries(
    params.currentMonthBudgets.map((b) => [b.categoryId, b])
  );

  let topCatId: string | null = null;
  let bestDelta = 0;
  let topExpected = 0;
  let topActual = 0;

  for (const [catId, actual] of entries) {
    const budget = budgetByCat[catId];
    const expected = budget ? budget.limitAmount / 4 : (prevWeekByCat[catId] ?? 0);
    if (expected <= 0) continue;
    const delta = actual - expected;
    if (delta >= 15000 && delta > bestDelta) {
      bestDelta = delta;
      topCatId = catId;
      topExpected = expected;
      topActual = actual;
    }
  }

  if (topCatId) {
    const cat = getCategoryById(topCatId);
    const curBudget = budgetByCat[topCatId];
    const suggestedMonthly = curBudget
      ? Math.ceil((curBudget.limitAmount + bestDelta) / 5000) * 5000
      : Math.ceil((topActual * 4) / 10000) * 10000;

    return {
      weekKey,
      categoryId: topCatId,
      categoryLabel: cat.label,
      thisWeekSpent: topActual,
      expectedWeeklySpent: topExpected,
      deltaAmount: bestDelta,
      suggestedNextMonthlyBudget: suggestedMonthly,
      headline: `Biaya ${cat.label} minggu ini lebih tinggi dari perkiraan.`,
      detail:
        "Tandai sebagai kejadian sekali saja atau sesuaikan target bulanan agar rencana tetap akurat.",
      isOverspend: true,
      voucherSavedThisWeek,
    };
  }

  entries.sort((a, b) => b[1] - a[1]);
  const [catId, actual] = entries[0];
  const cat = getCategoryById(catId);
  const curBudget = budgetByCat[catId];
  const expected = curBudget ? curBudget.limitAmount / 4 : actual;
  const suggestedMonthly = curBudget
    ? curBudget.limitAmount
    : Math.ceil((actual * 4) / 10000) * 10000;

  return {
    weekKey,
    categoryId: catId,
    categoryLabel: cat.label,
    thisWeekSpent: actual,
    expectedWeeklySpent: expected,
    deltaAmount: Math.max(0, actual - expected),
    suggestedNextMonthlyBudget: suggestedMonthly,
    headline:
      voucherSavedThisWeek > 0
        ? "Pengeluaran minggu ini terkendali dan hemat voucher."
        : `Pengeluaran terbesar minggu ini di ${cat.label}.`,
    detail: !curBudget
      ? `Belum ada patokan budget ${cat.label}. Mau jadikan pola minggu ini sebagai target bulanan?`
      : "Semua kategori masih sesuai ritme rencana minggu ini.",
    isOverspend: false,
    voucherSavedThisWeek,
  };
}
