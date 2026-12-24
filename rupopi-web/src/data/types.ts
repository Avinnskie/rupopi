export type WalletType = "cash" | "bank" | "ewallet";
export type WalletCardTheme = "yellow" | "mint" | "blue" | "violet" | "coral";

export interface WalletModel {
  id: string;
  name: string;
  type: WalletType;
  accountSuffix: string;
  balance: number;
  themeKey: WalletCardTheme;
  isFrozen: boolean;
  isActive: boolean;
  sortOrder: number;
  updatedAt?: string;
}

export type TransactionType = "expense" | "income" | "transfer" | "savings";

export interface ReceiptLineItem {
  name: string;
  quantity: number;
  price: number;
}

export interface TransactionModel {
  id: string;
  walletId: string;
  destinationWalletId?: string | null;
  title: string;
  merchant?: string | null;
  categoryId: string;
  type: TransactionType;
  amount: number;
  discountAmount: number;
  isEntrusted: boolean;
  note?: string | null;
  occurredAt: string; // ISO string
  isFromReceipt: boolean;
  receiptItems: ReceiptLineItem[];
  receiptRawText?: string | null;
  createdAt: string; // ISO string
}

export interface SavingsContribution {
  id: string;
  goalId: string;
  walletId?: string | null;
  amount: number;
  note?: string | null;
  contributedAt: string;
}

export interface SavingsGoalModel {
  id: string;
  title: string;
  targetAmount: number;
  currentAmount: number;
  deadline?: string | null;
  colorHex: string;
  iconKey: string;
  note?: string | null;
  contributions: SavingsContribution[];
  updatedAt?: string;
}

export interface BudgetModel {
  id: string;
  categoryId: string;
  monthKey: string; // YYYY-MM
  limitAmount: number;
  warningThreshold: number;
  updatedAt?: string;
}

export type BillDebtKind = "bill" | "debt" | "receivable";
export type SettlementStatus = "pending" | "partial" | "paid";

export interface BillDebtModel {
  id: string;
  kind: BillDebtKind;
  title: string;
  counterparty: string;
  categoryId: string;
  amount: number;
  paidAmount: number;
  dueDate: string;
  isRecurring: boolean;
  recurrenceDay?: number | null;
  status: SettlementStatus;
  note?: string | null;
  updatedAt?: string;
}

export type EntrustedPurpose =
  | "sharedBill"
  | "groupCash"
  | "eventFund"
  | "familyErrand"
  | "other";

export interface EntrustedFundModel {
  id: string;
  walletId: string;
  title: string;
  ownerName: string;
  purpose: EntrustedPurpose;
  amount: number;
  releasedAmount: number;
  isSettled: boolean;
  note?: string | null;
  createdAt: string;
  updatedAt: string;
}

export type PlannedPurchaseStatus = "saved" | "bought" | "cancelled";

export interface PlannedPurchaseModel {
  id: string;
  title: string;
  categoryId: string;
  price: number;
  alternativePrice?: number | null;
  reviewDate: string;
  status: PlannedPurchaseStatus;
  note?: string | null;
  createdAt: string;
  updatedAt: string;
}

export type SubscriptionTier = "free" | "pro";

export interface UserProfileModel {
  uid: string;
  fullName: string;
  email?: string | null;
  photoUrl?: string | null;
  currency: string;
  monthlyIncomeTarget: number;
  allowanceCycleDay: number;
  authProvider: "google" | "password";
  planTier: SubscriptionTier;
  onboardingCompleted: boolean;
  createdAt?: string | null;
  lastLoginAt?: string | null;
  updatedAt?: string | null;
}

export interface ReceiptScanResult {
  merchant: string;
  totalAmount: number;
  discountAmount: number;
  categoryId: string;
  detectedDate: string;
  items: ReceiptLineItem[];
  rawText: string;
  confidence: number;
  imageDataUrl?: string | null;
  isSimulated?: boolean;
}

export interface ScannerPrefillDraft {
  title: string;
  categoryId: string;
  expectedPrice: number;
  plannedPurchaseId?: string;
}

export interface FinanceSnapshot {
  wallets: WalletModel[];
  transactions: TransactionModel[];
  savingsGoals: SavingsGoalModel[];
  budgets: BudgetModel[];
  billsDebts: BillDebtModel[];
  entrustedFunds: EntrustedFundModel[];
  plannedPurchases: PlannedPurchaseModel[];
}

export const WALLET_THEME_STYLES: Record<
  WalletCardTheme,
  {
    gradient: string;
    accent: string;
    fg: string;
    mutedFg: string;
    chipBg: string;
  }
> = {
  yellow: {
    gradient: "linear-gradient(135deg, #FFE640 0%, #F5C400 100%)",
    accent: "#FFE640",
    fg: "#111315",
    mutedFg: "rgba(17,19,21,0.68)",
    chipBg: "rgba(17,19,21,0.12)",
  },
  mint: {
    gradient: "linear-gradient(135deg, #2CF5B8 0%, #14D6A0 100%)",
    accent: "#2CF5B8",
    fg: "#111315",
    mutedFg: "rgba(17,19,21,0.68)",
    chipBg: "rgba(17,19,21,0.12)",
  },
  blue: {
    gradient: "linear-gradient(135deg, #33A8FF 0%, #1A85FF 100%)",
    accent: "#33A8FF",
    fg: "#FFFFFF",
    mutedFg: "rgba(255,255,255,0.82)",
    chipBg: "rgba(255,255,255,0.22)",
  },
  violet: {
    gradient: "linear-gradient(135deg, #A78BFA 0%, #7C3AED 100%)",
    accent: "#A78BFA",
    fg: "#FFFFFF",
    mutedFg: "rgba(255,255,255,0.84)",
    chipBg: "rgba(255,255,255,0.22)",
  },
  coral: {
    gradient: "linear-gradient(135deg, #FF8A65 0%, #FF5252 100%)",
    accent: "#FF8A65",
    fg: "#FFFFFF",
    mutedFg: "rgba(255,255,255,0.84)",
    chipBg: "rgba(255,255,255,0.22)",
  },
};

export const WALLET_TYPE_LABELS: Record<WalletType, string> = {
  bank: "Rekening Bank",
  ewallet: "E-Wallet",
  cash: "Tunai",
};

export const TX_TYPE_LABELS: Record<TransactionType, string> = {
  expense: "Pengeluaran",
  income: "Pemasukan",
  transfer: "Transfer",
  savings: "Tabungan",
};

export const ENTRUSTED_PURPOSE_LABELS: Record<EntrustedPurpose, string> = {
  sharedBill: "Patungan Kos / Tagihan",
  groupCash: "Uang Kas Kelompok",
  eventFund: "Dana Acara",
  familyErrand: "Titipan Keluarga",
  other: "Titipan Lainnya",
};
