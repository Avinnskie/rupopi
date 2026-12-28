// Contoh dokumen dengan bentuk yang sama seperti yang dikirim aplikasi.
// Semua nama dan angka di sini karangan.
import { serverTimestamp, Timestamp } from "firebase/firestore";

export const wallet = (id, more = {}) => ({
  id,
  name: "Dompet Tunai",
  type: "cash",
  accountSuffix: "CASH",
  balance: 100000,
  themeKey: "yellow",
  isFrozen: false,
  isActive: true,
  sortOrder: 0,
  updatedAt: serverTimestamp(),
  ...more,
});

export const transaction = (id, more = {}) => ({
  id,
  walletId: "w1",
  destinationWalletId: null,
  title: "Makan siang",
  merchant: null,
  categoryId: "food",
  type: "expense",
  amount: 25000,
  note: null,
  occurredAt: Timestamp.now(),
  isFromReceipt: false,
  receiptItems: [],
  receiptRawText: null,
  createdAt: serverTimestamp(),
  ...more,
});

export const profile = (more = {}) => ({
  fullName: "Penguji Satu",
  email: "uji@contoh.id",
  photoUrl: null,
  currency: "IDR",
  monthlyIncomeTarget: 0,
  allowanceCycleDay: 1,
  authProvider: "password",
  planTier: "free",
  onboardingCompleted: false,
  createdAt: serverTimestamp(),
  lastLoginAt: serverTimestamp(),
  updatedAt: serverTimestamp(),
  ...more,
});

export const goal = (id, more = {}) => ({
  id,
  title: "Dana Darurat",
  targetAmount: 1000000,
  currentAmount: 0,
  deadline: null,
  colorHex: "#FFC546",
  iconKey: "shield",
  note: null,
  updatedAt: serverTimestamp(),
  ...more,
});

export const contribution = (id, goalId, more = {}) => ({
  id,
  goalId,
  walletId: "w1",
  amount: 50000,
  note: null,
  contributedAt: Timestamp.now(),
  ...more,
});

export const budget = (id, more = {}) => ({
  id,
  categoryId: "food",
  monthKey: "2026-12",
  limitAmount: 500000,
  warningThreshold: 0.8,
  updatedAt: serverTimestamp(),
  ...more,
});

export const bill = (id, more = {}) => ({
  id,
  kind: "bill",
  title: "Listrik",
  counterparty: "PLN",
  categoryId: "bills",
  amount: 250000,
  paidAmount: 0,
  dueDate: Timestamp.now(),
  isRecurring: false,
  recurrenceDay: null,
  status: "pending",
  note: null,
  updatedAt: serverTimestamp(),
  ...more,
});

export const member = (name) => ({ name, joinedAt: serverTimestamp() });

export const sharedWallet = (id, uid, more = {}) => ({
  id,
  name: "Rumah Tangga",
  themeKey: "yellow",
  balance: 1000000,
  ownerId: uid,
  memberIds: [uid],
  members: { [uid]: member("Pemilik") },
  createdAt: serverTimestamp(),
  updatedAt: serverTimestamp(),
  ...more,
});

export const invite = (walletId, uid, more = {}) => ({
  walletId,
  walletName: "Rumah Tangga",
  ownerName: "Pemilik",
  createdBy: uid,
  createdAt: serverTimestamp(),
  expiresAt: Timestamp.fromMillis(Date.now() + 24 * 3600 * 1000),
  ...more,
});
