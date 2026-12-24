import * as XLSX from "xlsx";

import {
  getCategoryById,
  TX_TYPE_LABELS,
  type FinanceSnapshot,
  type TransactionModel,
  type WalletModel,
} from "@/data";
import { shortDate } from "./formatters";

export function buildCsvContent(
  transactions: TransactionModel[],
  walletsById: Record<string, WalletModel>
): string {
  const header = [
    "Tanggal",
    "Judul",
    "Merchant",
    "Tipe",
    "Kategori",
    "Dompet",
    "Nominal",
    "Hemat Voucher",
    "Catatan",
  ];

  const escapeCsv = (val: string | number | null | undefined) => {
    const s = String(val ?? "");
    if (s.includes(",") || s.includes('"') || s.includes("\n")) {
      return `"${s.replace(/"/g, '""')}"`;
    }
    return s;
  };

  const rows = transactions.map((tx) => {
    const cat = getCategoryById(tx.categoryId);
    const wallet = walletsById[tx.walletId];
    return [
      shortDate(tx.occurredAt),
      tx.title,
      tx.merchant ?? "",
      TX_TYPE_LABELS[tx.type],
      cat.label,
      wallet?.name ?? "-",
      Math.round(tx.amount),
      Math.round(tx.discountAmount ?? 0),
      tx.note ?? "",
    ]
      .map(escapeCsv)
      .join(",");
  });

  return [header.join(","), ...rows].join("\n");
}

export function downloadCsvReport(
  transactions: TransactionModel[],
  walletsById: Record<string, WalletModel>
): string {
  const csv = buildCsvContent(transactions, walletsById);
  const blob = new Blob([csv], { type: "text/csv;charset=utf-8;" });
  const fileName = `rupopi-laporan-${new Date().toISOString().slice(0, 10)}.csv`;
  const url = URL.createObjectURL(blob);
  const a = document.createElement("a");
  a.href = url;
  a.download = fileName;
  document.body.appendChild(a);
  a.click();
  document.body.removeChild(a);
  URL.revokeObjectURL(url);
  return fileName;
}

export function downloadExcelReport(
  snapshot: FinanceSnapshot,
  walletsById: Record<string, WalletModel>
): string {
  const wb = XLSX.utils.book_new();

  const txRows = snapshot.transactions.map((tx) => ({
    Tanggal: shortDate(tx.occurredAt),
    Judul: tx.title,
    Merchant: tx.merchant ?? "",
    Tipe: TX_TYPE_LABELS[tx.type],
    Kategori: getCategoryById(tx.categoryId).label,
    Dompet: walletsById[tx.walletId]?.name ?? "-",
    Nominal: Math.round(tx.amount),
    "Hemat Voucher": Math.round(tx.discountAmount ?? 0),
    Catatan: tx.note ?? "",
  }));

  const walletRows = snapshot.wallets.map((w) => ({
    Dompet: w.name,
    Tipe: w.type,
    Suffix: w.accountSuffix,
    Saldo: Math.round(w.balance),
    Status: w.isFrozen ? "Dibekukan" : w.isActive ? "Aktif" : "Nonaktif",
  }));

  const goalRows = snapshot.savingsGoals.map((g) => ({
    Target: g.title,
    Terkumpul: Math.round(g.currentAmount),
    NominalTarget: Math.round(g.targetAmount),
    Progress: `${Math.min(100, Math.round((g.currentAmount / Math.max(1, g.targetAmount)) * 100))}%`,
  }));

  const budgetRows = snapshot.budgets.map((b) => ({
    Bulan: b.monthKey,
    Kategori: getCategoryById(b.categoryId).label,
    Batas: Math.round(b.limitAmount),
  }));

  const billRows = snapshot.billsDebts.map((b) => ({
    Judul: b.title,
    Pihak: b.counterparty,
    Jenis: b.kind,
    Total: Math.round(b.amount),
    Terbayar: Math.round(b.paidAmount),
    JatuhTempo: shortDate(b.dueDate),
    Status: b.status,
  }));

  XLSX.utils.book_append_sheet(wb, XLSX.utils.json_to_sheet(txRows), "Transaksi");
  XLSX.utils.book_append_sheet(wb, XLSX.utils.json_to_sheet(walletRows), "Dompet");
  XLSX.utils.book_append_sheet(wb, XLSX.utils.json_to_sheet(goalRows), "Tabungan");
  XLSX.utils.book_append_sheet(wb, XLSX.utils.json_to_sheet(budgetRows), "Budget");
  XLSX.utils.book_append_sheet(wb, XLSX.utils.json_to_sheet(billRows), "Tagihan");

  const fileName = `rupopi-laporan-${new Date().toISOString().slice(0, 10)}.xlsx`;
  XLSX.writeFile(wb, fileName);
  return fileName;
}
