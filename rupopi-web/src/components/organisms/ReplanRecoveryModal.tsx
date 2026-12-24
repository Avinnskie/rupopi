"use client";

import React, { useMemo, useState } from "react";
import {
  AlertTriangle,
  Check,
  CheckCircle2,
  SlidersHorizontal,
  X,
} from "lucide-react";

import {
  getCategoryById,
  type BillDebtModel,
  type BudgetModel,
  type SavingsGoalModel,
} from "@/data";
import { CurrencyInput, PillButton, StatusBadge } from "@/components/atoms";
import {
  computeReplanPreview,
  getSuggestedMonthlyDeposit,
  type SafeToSpendSummary,
} from "@/lib/financePlannerEngine";
import {
  formatCompactRupiah,
  formatRupiah,
  parseRupiahInput,
  shortDate,
} from "@/lib/formatters";

interface ReplanRecoveryModalProps {
  baseSummary: SafeToSpendSummary;
  billsDebts: BillDebtModel[];
  currentMonthBudgets: BudgetModel[];
  currentMonthSpendByCategory: Record<string, number>;
  savingsGoals: SavingsGoalModel[];
  onClose: () => void;
  onApply: (params: {
    newAllowanceDate: Date;
    budgetTrimById: Record<string, number>;
  }) => Promise<void>;
}

export function ReplanRecoveryModal({
  baseSummary,
  billsDebts,
  currentMonthBudgets,
  currentMonthSpendByCategory,
  savingsGoals,
  onClose,
  onApply,
}: ReplanRecoveryModalProps) {
  const [delayDays, setDelayDays] = useState(3);
  const [unexpectedText, setUnexpectedText] = useState("");
  const [budgetTrimById, setBudgetTrimById] = useState<Record<string, number>>(
    {}
  );
  const [pausedSavingsGoalIds, setPausedSavingsGoalIds] = useState<Set<string>>(
    new Set()
  );
  const [isApplying, setIsApplying] = useState(false);

  const unexpectedExpense = parseRupiahInput(unexpectedText);

  const preview = useMemo(
    () =>
      computeReplanPreview({
        baseSummary,
        billsDebts,
        currentMonthBudgets,
        currentMonthSpendByCategory,
        savingsGoals,
        delayDays,
        unexpectedExpense,
        budgetTrimById,
        pausedSavingsGoalIds,
      }),
    [
      baseSummary,
      billsDebts,
      budgetTrimById,
      currentMonthBudgets,
      currentMonthSpendByCategory,
      delayDays,
      pausedSavingsGoalIds,
      savingsGoals,
      unexpectedExpense,
    ]
  );

  const togglePauseGoal = (goalId: string) => {
    setPausedSavingsGoalIds((prev) => {
      const next = new Set(prev);
      if (next.has(goalId)) next.delete(goalId);
      else next.add(goalId);
      return next;
    });
  };

  const handleApply = async () => {
    setIsApplying(true);
    try {
      await onApply({
        newAllowanceDate: preview.newAllowanceDate,
        budgetTrimById,
      });
      onClose();
    } finally {
      setIsApplying(false);
    }
  };

  const activeGoals = savingsGoals.filter(
    (g) => g.currentAmount < g.targetAmount
  );

  return (
    <div
      className="fixed inset-0 z-50 bg-black/45 backdrop-blur-[2px] flex items-end sm:items-center justify-center"
      onClick={onClose}
    >
      <div
        onClick={(e) => e.stopPropagation()}
        className="animate-slide-up w-full max-w-[460px] rounded-t-[30px] sm:rounded-[30px] bg-white max-h-[90dvh] flex flex-col overflow-hidden shadow-2xl"
      >
        <div className="px-5 pt-4 pb-3 border-b border-[#F1F3EE] flex items-center justify-between">
          <div className="flex items-center gap-2">
            <span className="w-8 h-8 rounded-xl bg-[#E6DFFD] text-[#111315] flex items-center justify-center">
              <SlidersHorizontal className="w-4 h-4" />
            </span>
            <div>
              <h2 className="text-base font-extrabold text-[#111315]">
                Susun Ulang Rencana
              </h2>
              <p className="text-[11px] font-medium text-[#7B838F]">
                Lihat efek sebelum menyimpan perubahan rencana
              </p>
            </div>
          </div>
          <button
            type="button"
            onClick={onClose}
            aria-label="Tutup susun ulang"
            className="w-8 h-8 rounded-full bg-[#F1F3EE] flex items-center justify-center text-[#4B5563] cursor-pointer"
          >
            <X className="w-4 h-4" />
          </button>
        </div>

        <div className="flex-1 overflow-y-auto px-5 py-4 space-y-4">
          {/* Scenario Inputs */}
          <div className="rounded-2xl bg-[#F5F6F2] p-4 space-y-3">
            <div>
              <div className="flex items-center justify-between text-xs">
                <span className="font-bold text-[#111315]">
                  Kiriman mundur berapa hari?
                </span>
                <span className="font-extrabold text-[#111315]">
                  +{delayDays} hari ({shortDate(preview.newAllowanceDate)})
                </span>
              </div>
              <input
                type="range"
                min={0}
                max={14}
                value={delayDays}
                onChange={(e) => setDelayDays(Number(e.target.value))}
                className="mt-2 w-full accent-[#111315] cursor-pointer"
              />
            </div>

            <CurrencyInput
              label="Pengeluaran mendadak (opsional)"
              value={unexpectedText}
              onChange={setUnexpectedText}
              placeholder="0"
            />
          </div>

          {/* First Impacted Obligation */}
          {preview.firstImpacted && (
            <div className="rounded-2xl bg-[#FEF2F2] border border-[#FECACA] p-3.5 flex items-start gap-2.5">
              <AlertTriangle className="w-4 h-4 text-[#DC2626] mt-0.5 shrink-0" />
              <div className="min-w-0">
                <p className="text-xs font-extrabold text-[#111315]">
                  Terdampak pertama: {preview.firstImpacted.title}
                </p>
                <p className="text-[11.5px] text-[#4B5563] mt-0.5">
                  {preview.firstImpacted.subtitle} - selisih{" "}
                  <strong className="text-[#DC2626]">
                    {formatRupiah(preview.firstImpacted.shortfallAmount)}
                  </strong>
                </p>
              </div>
            </div>
          )}

          {/* Before / After Live Preview */}
          <div className="grid grid-cols-2 gap-2.5">
            <div className="rounded-2xl border border-[#E7EAE3] p-3">
              <p className="text-[11px] font-semibold text-[#7B838F]">
                Sebelum Penyesuaian
              </p>
              <p
                className={[
                  "mt-1 text-base font-extrabold tabular-nums-rupopi",
                  preview.beforeBalance < 0
                    ? "text-[#DC2626]"
                    : "text-[#111315]",
                ].join(" ")}
              >
                {formatRupiah(preview.beforeBalance)}
              </p>
            </div>
            <div
              className={[
                "rounded-2xl border p-3",
                preview.isRecovered
                  ? "bg-[#F0FDF4] border-[#BBF7D0]"
                  : "bg-[#FFFBEB] border-[#FDE68A]",
              ].join(" ")}
            >
              <div className="flex items-center justify-between gap-1">
                <p className="text-[11px] font-semibold text-[#4B5563]">
                  Sesudah Susun Ulang
                </p>
                {preview.isRecovered && (
                  <CheckCircle2 className="w-3.5 h-3.5 text-[#15803D]" />
                )}
              </div>
              <p
                className={[
                  "mt-1 text-base font-extrabold tabular-nums-rupopi",
                  preview.isRecovered ? "text-[#15803D]" : "text-[#D97706]",
                ].join(" ")}
              >
                {formatRupiah(preview.afterBalance)}
              </p>
            </div>
          </div>

          {/* Flexible Budget Trims */}
          {currentMonthBudgets.length > 0 && (
            <div>
              <p className="text-xs font-extrabold text-[#111315] mb-2">
                Longgarkan Budget Fleksibel
              </p>
              <div className="space-y-2.5">
                {currentMonthBudgets.map((b) => {
                  const spent = currentMonthSpendByCategory[b.categoryId] ?? 0;
                  const maxTrim = Math.max(0, Math.floor((b.limitAmount - spent) / 10000) * 10000);
                  const trim = budgetTrimById[b.id] ?? 0;
                  const cat = getCategoryById(b.categoryId);
                  return (
                    <div
                      key={b.id}
                      className="rounded-2xl border border-[#E7EAE3] p-3"
                    >
                      <div className="flex items-center justify-between text-xs">
                        <span className="font-bold text-[#111315]">
                          {cat.label}
                        </span>
                        <span className="font-extrabold text-[#15803D] tabular-nums-rupopi">
                          {trim > 0 ? `Hemat ${formatCompactRupiah(trim)}` : `Sisa ${formatCompactRupiah(maxTrim)}`}
                        </span>
                      </div>
                      {maxTrim > 0 && (
                        <input
                          type="range"
                          min={0}
                          max={maxTrim}
                          step={10000}
                          value={trim}
                          onChange={(e) =>
                            setBudgetTrimById((prev) => ({
                              ...prev,
                              [b.id]: Number(e.target.value),
                            }))
                          }
                          className="mt-2 w-full accent-[#15803D] cursor-pointer"
                        />
                      )}
                    </div>
                  );
                })}
              </div>
            </div>
          )}

          {/* Pause Savings Contribution Option */}
          {activeGoals.length > 0 && (
            <div>
              <p className="text-xs font-extrabold text-[#111315] mb-2">
                Tunda Sementara Setoran Tabungan
              </p>
              <div className="space-y-2">
                {activeGoals.map((g) => {
                  const paused = pausedSavingsGoalIds.has(g.id);
                  const monthly = getSuggestedMonthlyDeposit(g);
                  return (
                    <button
                      key={g.id}
                      type="button"
                      onClick={() => togglePauseGoal(g.id)}
                      className={[
                        "w-full rounded-2xl border px-3.5 py-3 flex items-center justify-between gap-2 text-left transition-colors cursor-pointer",
                        paused
                          ? "bg-[#111315] text-white border-[#111315]"
                          : "bg-white text-[#111315] border-[#E7EAE3]",
                      ].join(" ")}
                    >
                      <div className="min-w-0">
                        <p className="text-xs font-extrabold truncate">
                          {g.title}
                        </p>
                        <p
                          className={[
                            "text-[11px]",
                            paused ? "text-white/75" : "text-[#7B838F]",
                          ].join(" ")}
                        >
                          Est. setoran {formatCompactRupiah(monthly)} / bulan
                        </p>
                      </div>
                      <StatusBadge
                        label={paused ? "Ditunda" : "Aktif"}
                        tone={paused ? "warning" : "neutral"}
                      />
                    </button>
                  );
                })}
              </div>
            </div>
          )}
        </div>

        <div className="px-5 pt-3 pb-safe border-t border-[#F1F3EE] bg-white">
          <div className="pb-2">
            <PillButton
              label="Terapkan Perubahan Rencana"
              icon={<Check className="w-4 h-4" />}
              variant="lime"
              expand
              isLoading={isApplying}
              onClick={handleApply}
            />
          </div>
        </div>
      </div>
    </div>
  );
}
