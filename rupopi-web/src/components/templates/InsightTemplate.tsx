"use client";

import React, { useMemo, useState } from "react";
import {
  ArrowLeft,
  BarChart3,
  Calendar,
  Check,
  ChevronDown,
  ReceiptText,
  X,
} from "lucide-react";

import { AppInput, PillButton } from "@/components/atoms";
import {
  CashflowAnalyticsSection,
  TransactionsSection,
} from "@/components/organisms";
import { useFinance } from "@/components/providers";
import { monthLabel } from "@/lib/formatters";
import {
  createAllTimeFilter,
  createCustomRangeFilter,
  createLast30DaysFilter,
  createLast3MonthsFilter,
  createLast7DaysFilter,
  createMonthFilter,
  createThisMonthFilter,
  getInsightChipLabel,
  getInsightPeriodHeading,
  getRecentMonths,
  matchesInsightFilter,
  type InsightDateFilter,
} from "@/lib/insightDateFilter";

interface InsightTemplateProps {
  initialTab: "stats" | "history";
  onBack: () => void;
}

export function InsightTemplate({ initialTab, onBack }: InsightTemplateProps) {
  const {
    snapshot,
    transactions,
    walletsById,
    cashflowLastMonths,
    totalAllTimeVoucherSavings,
    deleteTransaction,
    showToast,
  } = useFinance();

  const [activeTab, setActiveTab] = useState<"stats" | "history">(initialTab);
  const [dateFilter, setDateFilter] = useState<InsightDateFilter>(() =>
    createThisMonthFilter()
  );
  const [filterSheetOpen, setFilterSheetOpen] = useState(false);

  const [customStart, setCustomStart] = useState(() => {
    const d = new Date();
    d.setDate(1);
    return d.toISOString().slice(0, 10);
  });
  const [customEnd, setCustomEnd] = useState(() =>
    new Date().toISOString().slice(0, 10)
  );

  const filteredTransactions = useMemo(
    () =>
      transactions.filter((tx) =>
        matchesInsightFilter(dateFilter, tx.occurredAt)
      ),
    [dateFilter, transactions]
  );

  const chipLabel = getInsightChipLabel(dateFilter);
  const periodHeading = getInsightPeriodHeading(dateFilter);
  const recentMonths = useMemo(() => getRecentMonths(new Date(), 6), []);

  const applyFilter = (next: InsightDateFilter) => {
    setDateFilter(next);
    setFilterSheetOpen(false);
  };

  return (
    <div className="min-h-[100dvh] flex flex-col justify-start">
      {/* Top-Aligned Sticky Insight Header */}
      <header className="sticky top-0 z-20 bg-[#F5F6F2]/92 backdrop-blur-md px-5 pt-safe pb-3 space-y-3">
        <div className="pt-3 flex items-center justify-between gap-2">
          <button
            type="button"
            onClick={onBack}
            aria-label="Kembali ke beranda"
            className="w-10 h-10 rounded-full bg-white border border-[#E7EAE3] flex items-center justify-center text-[#111315] active:scale-95 transition-transform cursor-pointer shrink-0"
          >
            <ArrowLeft className="w-5 h-5" />
          </button>

          <h1 className="text-[17px] font-extrabold tracking-[-0.02em] text-[#111315]">
            Insight
          </h1>

          {/* Interactive Filter Rentang Waktu Chip */}
          <button
            type="button"
            onClick={() => setFilterSheetOpen(true)}
            className="inline-flex items-center gap-1.5 rounded-full bg-white border border-[#E7EAE3] px-3 py-2 text-xs font-bold text-[#111315] shadow-[0_2px_10px_rgba(17,19,21,0.04)] hover:bg-[#F8F9F6] active:scale-95 transition-all cursor-pointer max-w-[148px]"
          >
            <Calendar className="w-3.5 h-3.5 text-[#4B5563] shrink-0" />
            <span className="truncate">{chipLabel}</span>
            <ChevronDown className="w-3.5 h-3.5 text-[#7B838F] shrink-0" />
          </button>
        </div>

        {/* 2-Way Segmented Switcher: Statistik | Riwayat */}
        <div className="grid grid-cols-2 gap-1 rounded-full bg-white border border-[#E7EAE3] p-1">
          <button
            type="button"
            onClick={() => setActiveTab("stats")}
            className={[
              "rounded-full py-2.5 text-xs font-extrabold inline-flex items-center justify-center gap-1.5 transition-all cursor-pointer",
              activeTab === "stats"
                ? "bg-[#111315] text-white shadow-sm"
                : "text-[#7B838F] hover:text-[#111315]",
            ].join(" ")}
          >
            <BarChart3
              className={`w-4 h-4 ${activeTab === "stats" ? "text-[#D4F872]" : ""}`}
            />
            Statistik
          </button>
          <button
            type="button"
            onClick={() => setActiveTab("history")}
            className={[
              "rounded-full py-2.5 text-xs font-extrabold inline-flex items-center justify-center gap-1.5 transition-all cursor-pointer",
              activeTab === "history"
                ? "bg-[#111315] text-white shadow-sm"
                : "text-[#7B838F] hover:text-[#111315]",
            ].join(" ")}
          >
            <ReceiptText
              className={`w-4 h-4 ${activeTab === "history" ? "text-[#D4F872]" : ""}`}
            />
            Riwayat
          </button>
        </div>
      </header>

      {/* Strictly Top-Aligned Content Area */}
      <main className="px-5 pt-1 pb-10 pb-safe flex-1">
        {activeTab === "stats" ? (
          <CashflowAnalyticsSection
            filteredTransactions={filteredTransactions}
            periodHeading={periodHeading}
            cashflowLastMonths={cashflowLastMonths}
            totalAllTimeVoucherSavings={totalAllTimeVoucherSavings}
            snapshot={snapshot}
            walletsById={walletsById}
            onToast={showToast}
          />
        ) : (
          <TransactionsSection
            transactions={filteredTransactions}
            walletsById={walletsById}
            compactHomeMode={false}
            onDeleteTransaction={deleteTransaction}
          />
        )}
      </main>

      {/* Filter Rentang Waktu Bottom Sheet */}
      {filterSheetOpen && (
        <div
          className="fixed inset-0 z-50 bg-black/45 backdrop-blur-[2px] flex items-end sm:items-center justify-center"
          onClick={() => setFilterSheetOpen(false)}
        >
          <div
            onClick={(e) => e.stopPropagation()}
            className="animate-slide-up w-full max-w-[460px] rounded-t-[28px] sm:rounded-[28px] bg-white p-5 pb-safe max-h-[88dvh] overflow-y-auto shadow-2xl space-y-5"
          >
            <div className="flex items-center justify-between">
              <div>
                <h2 className="text-base font-extrabold text-[#111315]">
                  Filter Rentang Waktu
                </h2>
                <p className="text-xs text-[#7B838F]">
                  Berlaku untuk Statistik dan Riwayat transaksi
                </p>
              </div>
              <button
                type="button"
                onClick={() => setFilterSheetOpen(false)}
                className="w-8 h-8 rounded-full bg-[#F1F3EE] flex items-center justify-center text-[#4B5563] cursor-pointer"
              >
                <X className="w-4 h-4" />
              </button>
            </div>

            {/* Quick Presets */}
            <div>
              <p className="text-[11px] font-bold uppercase tracking-wider text-[#7B838F] mb-2">
                Pilihan Cepat
              </p>
              <div className="flex flex-wrap gap-2">
                {(
                  [
                    {
                      key: "thisMonth",
                      label: "Bulan Ini",
                      fn: () => createThisMonthFilter(),
                    },
                    {
                      key: "last7Days",
                      label: "7 Hari Terakhir",
                      fn: () => createLast7DaysFilter(),
                    },
                    {
                      key: "last30Days",
                      label: "30 Hari Terakhir",
                      fn: () => createLast30DaysFilter(),
                    },
                    {
                      key: "last3Months",
                      label: "3 Bulan Terakhir",
                      fn: () => createLast3MonthsFilter(),
                    },
                    {
                      key: "allTime",
                      label: "Semua Waktu",
                      fn: () => createAllTimeFilter(),
                    },
                  ] as const
                ).map((preset) => {
                  const active = dateFilter.preset === preset.key;
                  return (
                    <button
                      key={preset.key}
                      type="button"
                      onClick={() => applyFilter(preset.fn())}
                      className={[
                        "rounded-full px-3.5 py-2 text-xs font-bold border transition-colors cursor-pointer",
                        active
                          ? "bg-[#111315] text-white border-[#111315]"
                          : "bg-[#F5F6F2] text-[#111315] border-transparent hover:bg-[#ebeee7]",
                      ].join(" ")}
                    >
                      {preset.label}
                    </button>
                  );
                })}
              </div>
            </div>

            {/* Recent 6 Months Picker */}
            <div>
              <p className="text-[11px] font-bold uppercase tracking-wider text-[#7B838F] mb-2">
                Pilih Bulan
              </p>
              <div className="grid grid-cols-3 gap-2">
                {recentMonths.map((mDate) => {
                  const active =
                    (dateFilter.preset === "thisMonth" ||
                      dateFilter.preset === "specificMonth") &&
                    dateFilter.monthAnchor?.getFullYear() ===
                      mDate.getFullYear() &&
                    dateFilter.monthAnchor?.getMonth() === mDate.getMonth();
                  return (
                    <button
                      key={mDate.toISOString()}
                      type="button"
                      onClick={() =>
                        applyFilter(
                          createMonthFilter(
                            mDate.getFullYear(),
                            mDate.getMonth()
                          )
                        )
                      }
                      className={[
                        "rounded-2xl py-2.5 text-xs font-bold border transition-colors cursor-pointer",
                        active
                          ? "bg-[#D4F872] text-[#111315] border-transparent"
                          : "bg-white text-[#4B5563] border-[#E7EAE3] hover:text-[#111315]",
                      ].join(" ")}
                    >
                      {monthLabel(mDate)}
                    </button>
                  );
                })}
              </div>
            </div>

            {/* Custom Date Range */}
            <div className="pt-1 border-t border-[#F1F3EE] space-y-3">
              <p className="text-[11px] font-bold uppercase tracking-wider text-[#7B838F]">
                Rentang Tanggal Kustom
              </p>
              <div className="grid grid-cols-2 gap-3">
                <AppInput
                  label="Dari Tanggal"
                  type="date"
                  value={customStart}
                  onChange={(e) => setCustomStart(e.target.value)}
                />
                <AppInput
                  label="Sampai Tanggal"
                  type="date"
                  value={customEnd}
                  onChange={(e) => setCustomEnd(e.target.value)}
                />
              </div>
              <div className="pb-2">
                <PillButton
                  label="Terapkan Rentang Tanggal"
                  icon={<Check className="w-4 h-4" />}
                  variant="darkSolid"
                  compact
                  expand
                  onClick={() => {
                    const s = new Date(`${customStart}T00:00:00`);
                    const e = new Date(`${customEnd}T00:00:00`);
                    if (!Number.isNaN(s.getTime()) && !Number.isNaN(e.getTime())) {
                      applyFilter(createCustomRangeFilter(s, e));
                    }
                  }}
                />
              </div>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
