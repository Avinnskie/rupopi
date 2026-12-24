"use client";

import React, { useMemo, useState } from "react";
import {
  ArrowDownLeft,
  ArrowUpRight,
  Copy,
  Download,
  FileSpreadsheet,
  PiggyBank,
  Tag,
  TrendingUp,
} from "lucide-react";

import {
  getCategoryById,
  type FinanceSnapshot,
  type TransactionModel,
  type WalletModel,
} from "@/data";
import { CategoryIcon, GlassSurface, PillButton, StatusBadge } from "@/components/atoms";
import { MetricPillCard } from "@/components/molecules";
import type { MonthlyCashflowPoint } from "@/components/providers";
import { formatCompactRupiah, formatRupiah } from "@/lib/formatters";
import {
  buildCsvContent,
  downloadCsvReport,
  downloadExcelReport,
} from "@/lib/reportExporter";

interface CashflowAnalyticsSectionProps {
  filteredTransactions: TransactionModel[];
  periodHeading: string;
  cashflowLastMonths: MonthlyCashflowPoint[];
  totalAllTimeVoucherSavings: number;
  snapshot: FinanceSnapshot;
  walletsById: Record<string, WalletModel>;
  onToast: (title: string, subtitle?: string) => void;
}

export function CashflowAnalyticsSection({
  filteredTransactions,
  periodHeading,
  cashflowLastMonths,
  totalAllTimeVoucherSavings,
  snapshot,
  walletsById,
  onToast,
}: CashflowAnalyticsSectionProps) {
  const [activeBarIdx, setActiveBarIdx] = useState<number>(
    Math.max(0, cashflowLastMonths.length - 1)
  );

  const metrics = useMemo(() => {
    let income = 0;
    let expense = 0;
    let savings = 0;
    let voucherSaved = 0;
    let voucherCount = 0;
    const byCategory: Record<string, number> = {};

    for (const tx of filteredTransactions) {
      if (tx.type === "income") {
        income += tx.amount;
      } else if (tx.type === "expense" && !tx.isEntrusted) {
        expense += tx.amount;
        byCategory[tx.categoryId] = (byCategory[tx.categoryId] ?? 0) + tx.amount;
        if (tx.discountAmount > 0) {
          voucherSaved += tx.discountAmount;
          voucherCount += 1;
        }
      } else if (tx.type === "savings") {
        savings += tx.amount;
      }
    }

    const net = income - expense;
    const savingsRate =
      income > 0 ? Math.max(0, Math.min(100, Math.round(((income - expense) / income) * 100))) : 0;

    const categories = Object.entries(byCategory)
      .sort((a, b) => b[1] - a[1])
      .map(([categoryId, amount]) => ({
        categoryId,
        amount,
        share: expense > 0 ? Math.round((amount / expense) * 100) : 0,
      }));

    return {
      income,
      expense,
      savings,
      net,
      savingsRate,
      voucherSaved,
      voucherCount,
      categories,
    };
  }, [filteredTransactions]);

  const maxBarValue = useMemo(() => {
    const vals = cashflowLastMonths.flatMap((m) => [m.income, m.expense]);
    return Math.max(100_000, ...vals);
  }, [cashflowLastMonths]);

  const selectedMonthPoint =
    cashflowLastMonths[activeBarIdx] ??
    cashflowLastMonths[cashflowLastMonths.length - 1] ??
    null;

  const handleDownloadCsv = () => {
    const file = downloadCsvReport(filteredTransactions, walletsById);
    onToast("CSV Diunduh", file);
  };

  const handleCopyCsv = async () => {
    const csv = buildCsvContent(filteredTransactions, walletsById);
    try {
      await navigator.clipboard.writeText(csv);
      onToast("CSV Disalin", "Siap ditempel ke Excel atau Google Sheets");
    } catch {
      onToast("Gagal menyalin", "Gunakan tombol Unduh CSV");
    }
  };

  const handleDownloadExcel = () => {
    const file = downloadExcelReport(snapshot, walletsById);
    onToast("Excel Diunduh", file);
  };

  return (
    <div className="space-y-4">
      {/* KPI 2x2 Grid */}
      <div className="grid grid-cols-2 gap-3">
        <MetricPillCard
          label={`Pemasukan (${periodHeading})`}
          value={formatCompactRupiah(metrics.income)}
          subtitle={formatRupiah(metrics.income)}
          accentColor="#15803D"
          icon={<ArrowDownLeft className="w-4 h-4" />}
        />
        <MetricPillCard
          label={`Pengeluaran (${periodHeading})`}
          value={formatCompactRupiah(metrics.expense)}
          subtitle={formatRupiah(metrics.expense)}
          accentColor="#111315"
          icon={<ArrowUpRight className="w-4 h-4" />}
        />
        <MetricPillCard
          label="Arus Bersih"
          value={formatCompactRupiah(metrics.net)}
          subtitle={metrics.net >= 0 ? "Surplus" : "Defisit"}
          accentColor={metrics.net >= 0 ? "#15803D" : "#DC2626"}
          icon={<TrendingUp className="w-4 h-4" />}
        />
        <MetricPillCard
          label="Rasio Hemat"
          value={`${metrics.savingsRate}%`}
          subtitle={
            metrics.savings > 0
              ? `Nabung ${formatCompactRupiah(metrics.savings)}`
              : "Dari total pemasukan"
          }
          accentColor="#1D6FE0"
          icon={<PiggyBank className="w-4 h-4" />}
        />
      </div>

      {/* Voucher Savings Tracker Card */}
      <GlassSurface className="p-4 bg-gradient-to-br from-white via-[#F5FBF6] to-[#EAF9EE]">
        <div className="flex items-center justify-between gap-2">
          <div className="flex items-center gap-2">
            <span className="w-9 h-9 rounded-xl bg-[#D8F5E5] text-[#15803D] flex items-center justify-center shrink-0">
              <Tag className="w-4 h-4" />
            </span>
            <div>
              <p className="text-xs font-bold text-[#15803D]">
                Total Hemat Voucher & Diskon
              </p>
              <p className="text-[11px] font-medium text-[#4B5563]">
                {metrics.voucherCount > 0
                  ? `${metrics.voucherCount} transaksi berdiskon di ${periodHeading}`
                  : `Belum ada diskon tercatat di ${periodHeading}`}
              </p>
            </div>
          </div>
          <StatusBadge
            label={`Total ${formatCompactRupiah(totalAllTimeVoucherSavings)}`}
            tone="positive"
          />
        </div>
        <p className="mt-3 text-[26px] font-extrabold tracking-[-0.03em] text-[#15803D] tabular-nums-rupopi">
          {formatRupiah(metrics.voucherSaved)}
        </p>
      </GlassSurface>

      {/* Interactive 4-Month Cashflow Bar Chart (High-Contrast Tooltip) */}
      <GlassSurface className="p-4">
        <div className="flex items-center justify-between gap-2">
          <div>
            <h3 className="text-[15px] font-extrabold text-[#111315]">
              Tren 4 Bulan Terakhir
            </h3>
            <p className="text-[11.5px] font-medium text-[#7B838F]">
              Ketuk batang bulan untuk melihat detail nominal
            </p>
          </div>
          <div className="flex items-center gap-3 text-[11px] font-bold">
            <span className="inline-flex items-center gap-1.5 text-[#111315]">
              <span className="w-2.5 h-2.5 rounded-full bg-[#15803D]" /> Masuk
            </span>
            <span className="inline-flex items-center gap-1.5 text-[#111315]">
              <span className="w-2.5 h-2.5 rounded-full bg-[#111315]" /> Keluar
            </span>
          </div>
        </div>

        {/* Always-legible Dark Summary Tooltip */}
        {selectedMonthPoint && (
          <div className="mt-3 rounded-2xl bg-[#111315] text-white px-3.5 py-2.5 flex items-center justify-between gap-3 text-xs">
            <span className="font-extrabold text-[#D4F872]">
              {selectedMonthPoint.label} {selectedMonthPoint.year}
            </span>
            <div className="flex items-center gap-3 tabular-nums-rupopi">
              <span className="font-bold text-[#86EFAC]">
                +{formatCompactRupiah(selectedMonthPoint.income)}
              </span>
              <span className="font-bold text-white">
                -{formatCompactRupiah(selectedMonthPoint.expense)}
              </span>
            </div>
          </div>
        )}

        <div className="mt-4 grid grid-cols-4 gap-3 items-end h-[156px] pt-2">
          {cashflowLastMonths.map((pt, idx) => {
            const incH = Math.max(8, Math.round((pt.income / maxBarValue) * 116));
            const expH = Math.max(8, Math.round((pt.expense / maxBarValue) * 116));
            const selected = idx === activeBarIdx;
            return (
              <button
                key={`${pt.year}-${pt.month}`}
                type="button"
                onClick={() => setActiveBarIdx(idx)}
                onMouseEnter={() => setActiveBarIdx(idx)}
                className={[
                  "flex flex-col items-center justify-end gap-2 rounded-2xl p-2 transition-colors cursor-pointer",
                  selected ? "bg-[#F1F3EE]" : "hover:bg-[#F8F9F6]",
                ].join(" ")}
              >
                <div className="flex items-end gap-1.5 h-[118px]">
                  <div
                    className="w-4 rounded-t-lg bg-[#15803D] transition-all duration-300"
                    style={{ height: `${incH}px` }}
                  />
                  <div
                    className="w-4 rounded-t-lg bg-[#111315] transition-all duration-300"
                    style={{ height: `${expH}px` }}
                  />
                </div>
                <span
                  className={[
                    "text-[11px] font-bold",
                    selected ? "text-[#111315]" : "text-[#7B838F]",
                  ].join(" ")}
                >
                  {pt.label}
                </span>
              </button>
            );
          })}
        </div>
      </GlassSurface>

      {/* Category Spending Breakdown */}
      <GlassSurface className="p-4">
        <div className="flex items-center justify-between gap-2 mb-3">
          <h3 className="text-[15px] font-extrabold text-[#111315]">
            Distribusi Kategori
          </h3>
          <span className="text-xs font-semibold text-[#7B838F]">
            {periodHeading}
          </span>
        </div>

        {metrics.categories.length === 0 ? (
          <p className="py-6 text-center text-xs font-semibold text-[#7B838F]">
            Belum ada pengeluaran pribadi pada rentang waktu ini.
          </p>
        ) : (
          <div className="space-y-3.5">
            {metrics.categories.map((row) => {
              const cat = getCategoryById(row.categoryId);
              return (
                <div key={row.categoryId} className="space-y-1.5">
                  <div className="flex items-center justify-between gap-2">
                    <div className="flex items-center gap-2.5 min-w-0">
                      <CategoryIcon categoryId={row.categoryId} size="sm" />
                      <span className="text-xs font-bold text-[#111315] truncate">
                        {cat.label}
                      </span>
                    </div>
                    <div className="text-right shrink-0">
                      <span className="text-xs font-extrabold text-[#111315] tabular-nums-rupopi">
                        {formatRupiah(row.amount)}
                      </span>
                      <span className="ml-1.5 text-[11px] font-bold text-[#7B838F]">
                        {row.share}%
                      </span>
                    </div>
                  </div>
                  <div className="h-2 w-full rounded-full bg-[#F1F3EE] overflow-hidden">
                    <div
                      className="h-full rounded-full transition-all duration-500"
                      style={{
                        width: `${Math.max(4, row.share)}%`,
                        backgroundColor: cat.color,
                      }}
                    />
                  </div>
                </div>
              );
            })}
          </div>
        )}
      </GlassSurface>

      {/* Export Reports */}
      <GlassSurface className="p-4">
        <h3 className="text-[15px] font-extrabold text-[#111315]">
          Ekspor Laporan Keuangan
        </h3>
        <p className="mt-0.5 text-xs text-[#7B838F]">
          Unduh ringkasan transaksi sesuai filter aktif atau buku kerja Excel lengkap.
        </p>
        <div className="mt-3.5 grid grid-cols-3 gap-2">
          <PillButton
            label="CSV"
            icon={<Download className="w-3.5 h-3.5" />}
            variant="light"
            compact
            expand
            onClick={handleDownloadCsv}
          />
          <PillButton
            label="Salin"
            icon={<Copy className="w-3.5 h-3.5" />}
            variant="light"
            compact
            expand
            onClick={handleCopyCsv}
          />
          <PillButton
            label="Excel"
            icon={<FileSpreadsheet className="w-3.5 h-3.5" />}
            variant="darkSolid"
            compact
            expand
            onClick={handleDownloadExcel}
          />
        </div>
      </GlassSurface>
    </div>
  );
}
