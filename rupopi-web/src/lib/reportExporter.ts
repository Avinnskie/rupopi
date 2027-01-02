import {
  getCategoryById,
  TX_TYPE_LABELS,
  type FinanceSnapshot,
  type TransactionModel,
  type WalletModel,
} from "@/data";
import { shortDate } from "./formatters";

const escapeCsv = (val: string | number | null | undefined) => {
  const s = String(val ?? "");
  // Cegah formula injection saat dibuka di Excel/Sheets.
  const safe = /^[=+\-@\t\r]/.test(s) ? `'${s}` : s;
  if (safe.includes(",") || safe.includes('"') || safe.includes("\n")) {
    return `"${safe.replace(/"/g, '""')}"`;
  }
  return safe;
};

const escapeXml = (val: string | number | null | undefined) => {
  const s = String(val ?? "");
  const safe = /^[=+\-@\t\r]/.test(s) ? `'${s}` : s;
  return safe
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&apos;");
};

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

function buildWorksheetXml(name: string, headers: string[], rows: (string | number)[][]): string {
  const cell = (v: string | number) =>
    typeof v === "number" && Number.isFinite(v)
      ? `<Cell><Data ss:Type="Number">${v}</Data></Cell>`
      : `<Cell><Data ss:Type="String">${escapeXml(v)}</Data></Cell>`;
  const allRows = [headers, ...rows]
    .map((row) => `<Row>${row.map(cell).join("")}</Row>`)
    .join("");
  return `<Worksheet ss:Name="${escapeXml(name)}"><Table>${allRows}</Table></Worksheet>`;
}

/**
 * Ekspor workbook multi-sheet berformat SpreadsheetML XML (`.xls`) tanpa
 * bergantung pada pustaka `xlsx` yang memiliki kerentanan Prototype Pollution & ReDoS.
 */
export function downloadExcelReport(
  snapshot: FinanceSnapshot,
  walletsById: Record<string, WalletModel>
): string {
  const sheets = [
    buildWorksheetXml(
      "Transaksi",
      ["Tanggal", "Judul", "Merchant", "Tipe", "Kategori", "Dompet", "Nominal", "Hemat Voucher", "Catatan"],
      snapshot.transactions.map((tx) => [
        shortDate(tx.occurredAt),
        tx.title,
        tx.merchant ?? "",
        TX_TYPE_LABELS[tx.type],
        getCategoryById(tx.categoryId).label,
        walletsById[tx.walletId]?.name ?? "-",
        Math.round(tx.amount),
        Math.round(tx.discountAmount ?? 0),
        tx.note ?? "",
      ])
    ),
    buildWorksheetXml(
      "Dompet",
      ["Dompet", "Tipe", "Suffix", "Saldo", "Status"],
      snapshot.wallets.map((w) => [
        w.name,
        w.type,
        w.accountSuffix,
        Math.round(w.balance),
        w.isFrozen ? "Dibekukan" : w.isActive ? "Aktif" : "Nonaktif",
      ])
    ),
    buildWorksheetXml(
      "Tabungan",
      ["Target", "Terkumpul", "NominalTarget", "Progress"],
      snapshot.savingsGoals.map((g) => [
        g.title,
        Math.round(g.currentAmount),
        Math.round(g.targetAmount),
        `${Math.min(100, Math.round((g.currentAmount / Math.max(1, g.targetAmount)) * 100))}%`,
      ])
    ),
    buildWorksheetXml(
      "Budget",
      ["Bulan", "Kategori", "Batas"],
      snapshot.budgets.map((b) => [
        b.monthKey,
        getCategoryById(b.categoryId).label,
        Math.round(b.limitAmount),
      ])
    ),
    buildWorksheetXml(
      "Tagihan",
      ["Judul", "Pihak", "Jenis", "Total", "Terbayar", "JatuhTempo", "Status"],
      snapshot.billsDebts.map((b) => [
        b.title,
        b.counterparty,
        b.kind,
        Math.round(b.amount),
        Math.round(b.paidAmount),
        shortDate(b.dueDate),
        b.status,
      ])
    ),
  ];

  const xml = `<?xml version="1.0" encoding="UTF-8"?>
<?mso-application progid="Excel.Sheet"?>
<Workbook xmlns="urn:schemas-microsoft-com:office:spreadsheet" xmlns:ss="urn:schemas-microsoft-com:office:spreadsheet">${sheets.join("")}</Workbook>`;

  const blob = new Blob([xml], { type: "application/vnd.ms-excel;charset=utf-8;" });
  const fileName = `rupopi-laporan-${new Date().toISOString().slice(0, 10)}.xls`;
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
