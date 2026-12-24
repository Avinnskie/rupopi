"use client";

import React, { useRef, useState } from "react";
import {
  ArrowRight,
  BarChart3,
  CheckCircle2,
  ChevronDown,
  ChevronRight,
  Eye,
  EyeOff,
  FlaskConical,
  Handshake,
  Landmark,
  PieChart,
  PiggyBank,
  PlusCircle,
  Receipt,
  SlidersHorizontal,
  ShieldCheck,
  AlertTriangle,
} from "lucide-react";

import {
  WALLET_THEME_STYLES,
  type BillDebtModel,
  type BudgetModel,
  type SavingsGoalModel,
  type WalletModel,
} from "@/data";
import {
  GlassSurface,
  HeroBalanceText,
  PillButton,
  StatusBadge,
} from "@/components/atoms";
import type { SafeToSpendSummary } from "@/lib/financePlannerEngine";
import { formatCompactRupiah, formatRupiah } from "@/lib/formatters";

interface HomeHeroCarouselProps {
  displayedBalance: number;
  activeWallet: WalletModel | null;
  wallets: WalletModel[];
  totalSavings: number;
  totalSavingsTarget: number;
  savingsGoals: SavingsGoalModel[];
  budgets: BudgetModel[];
  spendByCategory: Record<string, number>;
  billsDebts: BillDebtModel[];
  safeToSpendSummary: SafeToSpendSummary;
  monthlyVoucherSavings: number;
  obscureBalance: boolean;
  onSelectWalletFilter: (walletId: string | null) => void;
  onToggleObscure: () => void;
  onAddIncomeTap: () => void;
  onSavingsTap: () => void;
  onWalletsTap: () => void;
  onInsightTap: () => void;
  onTryFirstTap: () => void;
  onReplanTap: () => void;
}

const SLIDE_LABELS = ["Saldo", "Sisa Aman", "Tabungan", "Budget & Tagihan"];

export function HomeHeroCarousel({
  displayedBalance,
  activeWallet,
  wallets,
  totalSavings,
  totalSavingsTarget,
  savingsGoals,
  budgets,
  spendByCategory,
  billsDebts,
  safeToSpendSummary,
  monthlyVoucherSavings,
  obscureBalance,
  onSelectWalletFilter,
  onToggleObscure,
  onAddIncomeTap,
  onSavingsTap,
  onWalletsTap,
  onInsightTap,
  onTryFirstTap,
  onReplanTap,
}: HomeHeroCarouselProps) {
  const scrollRef = useRef<HTMLDivElement>(null);
  const [currentSlide, setCurrentSlide] = useState(0);
  const [walletMenuOpen, setWalletMenuOpen] = useState(false);

  const handleScroll = () => {
    const el = scrollRef.current;
    if (!el || el.clientWidth === 0) return;
    const idx = Math.round(el.scrollLeft / el.clientWidth);
    if (idx !== currentSlide && idx >= 0 && idx < SLIDE_LABELS.length) {
      setCurrentSlide(idx);
    }
  };

  const goToSlide = (idx: number) => {
    const el = scrollRef.current;
    if (!el) return;
    setCurrentSlide(idx);
    el.scrollTo({ left: idx * el.clientWidth, behavior: "smooth" });
  };

  const entrusted = safeToSpendSummary.totalEntrustedHeld;
  const hasEntrusted = !activeWallet && entrusted > 0;

  // Slide 3: Savings progress
  const savingsPct =
    totalSavingsTarget > 0
      ? Math.min(100, Math.round((totalSavings / totalSavingsTarget) * 100))
      : 0;
  const sortedGoals = [...savingsGoals].sort(
    (a, b) =>
      b.currentAmount / Math.max(1, b.targetAmount) -
      a.currentAmount / Math.max(1, a.targetAmount)
  );
  const topGoal = sortedGoals[0] ?? null;

  // Slide 4: Budgets & Bills
  const totalBudgetLimit = budgets.reduce((s, b) => s + b.limitAmount, 0);
  const totalBudgetSpent = budgets.reduce(
    (s, b) => s + (spendByCategory[b.categoryId] ?? 0),
    0
  );
  const budgetPct =
    totalBudgetLimit > 0
      ? Math.round((totalBudgetSpent / totalBudgetLimit) * 100)
      : 0;
  const unpaidBills = billsDebts.filter((b) => b.status !== "paid");
  const unpaidTotal = unpaidBills.reduce(
    (s, b) => s + Math.max(0, b.amount - b.paidAmount),
    0
  );

  return (
    <div>
      <div
        ref={scrollRef}
        onScroll={handleScroll}
        className="flex overflow-x-auto snap-x snap-mandatory no-scrollbar"
      >
        {/* Slide 1: Total Saldo */}
        <div className="w-full shrink-0 snap-center px-5 pt-1 pb-2.5">
          <GlassSurface
            showMeshGlow
            className="p-[18px] h-[228px] flex flex-col justify-between relative"
          >
            <div>
              <div className="flex items-center justify-between gap-2">
                <div className="relative min-w-0">
                  <button
                    type="button"
                    onClick={() => setWalletMenuOpen((v) => !v)}
                    className="inline-flex items-center gap-1 text-[13px] font-semibold text-[#4B5563] hover:text-[#111315] cursor-pointer"
                  >
                    <span className="truncate">
                      {activeWallet ? `Saldo ${activeWallet.name}` : "Total saldo"}
                    </span>
                    <ChevronDown className="w-4 h-4 text-[#7B838F] shrink-0" />
                  </button>
                  {walletMenuOpen && (
                    <div className="absolute left-0 top-7 z-30 w-52 rounded-2xl bg-white border border-[#E7EAE3] shadow-xl p-1.5">
                      <button
                        type="button"
                        onClick={() => {
                          onSelectWalletFilter(null);
                          setWalletMenuOpen(false);
                        }}
                        className={[
                          "w-full text-left px-3 py-2 rounded-xl text-xs font-bold transition-colors cursor-pointer",
                          !activeWallet
                            ? "bg-[#F1F3EE] text-[#111315]"
                            : "text-[#4B5563] hover:bg-[#F8F9F6]",
                        ].join(" ")}
                      >
                        Semua dompet
                      </button>
                      {wallets.map((w) => (
                        <button
                          key={w.id}
                          type="button"
                          onClick={() => {
                            onSelectWalletFilter(w.id);
                            setWalletMenuOpen(false);
                          }}
                          className={[
                            "w-full flex items-center gap-2 px-3 py-2 rounded-xl text-xs font-semibold transition-colors cursor-pointer",
                            activeWallet?.id === w.id
                              ? "bg-[#F1F3EE] text-[#111315] font-bold"
                              : "text-[#4B5563] hover:bg-[#F8F9F6]",
                          ].join(" ")}
                        >
                          <span
                            className="w-2.5 h-2.5 rounded-full shrink-0"
                            style={{
                              backgroundColor:
                                WALLET_THEME_STYLES[w.themeKey].accent,
                            }}
                          />
                          <span className="truncate">{w.name}</span>
                        </button>
                      ))}
                    </div>
                  )}
                </div>
                <button
                  type="button"
                  onClick={onToggleObscure}
                  aria-label={
                    obscureBalance ? "Tampilkan saldo" : "Sembunyikan saldo"
                  }
                  className="p-1.5 rounded-full text-[#7B838F] hover:text-[#111315] hover:bg-black/5 cursor-pointer"
                >
                  {obscureBalance ? (
                    <EyeOff className="w-[18px] h-[18px]" />
                  ) : (
                    <Eye className="w-[18px] h-[18px]" />
                  )}
                </button>
              </div>

              <div className="mt-2">
                <HeroBalanceText
                  amount={displayedBalance}
                  obscured={obscureBalance}
                />
              </div>

              <button
                type="button"
                onClick={() =>
                  displayedBalance <= 0 ? onAddIncomeTap() : goToSlide(1)
                }
                className="mt-2.5 inline-flex items-center gap-1.5 rounded-full bg-[#E6DFFD]/70 px-3 py-1 text-[11.5px] font-bold text-[#111315] max-w-full cursor-pointer active:scale-95 transition-transform"
              >
                {displayedBalance <= 0 ? (
                  <PlusCircle className="w-3.5 h-3.5 shrink-0" />
                ) : hasEntrusted ? (
                  <Handshake className="w-3.5 h-3.5 shrink-0" />
                ) : (
                  <PiggyBank className="w-3.5 h-3.5 shrink-0" />
                )}
                <span className="truncate">
                  {displayedBalance <= 0
                    ? "Ketuk untuk isi saldo awal Anda"
                    : obscureBalance
                      ? hasEntrusted
                        ? "Termasuk uang titipan Rp ******"
                        : "Sisa aman & tabungan Rp ******"
                      : hasEntrusted
                        ? `Titipan ${formatCompactRupiah(entrusted)} - Milikmu ${formatCompactRupiah(safeToSpendSummary.personalBalance)}`
                        : monthlyVoucherSavings > 0
                          ? `Hemat voucher ${formatCompactRupiah(monthlyVoucherSavings)} bulan ini`
                          : `Tabungan terkumpul ${formatCompactRupiah(totalSavings)}`}
                </span>
                <ChevronRight className="w-3.5 h-3.5 text-[#4B5563] shrink-0" />
              </button>
            </div>

            <div className="flex items-center justify-between gap-2 pt-2">
              <PillButton
                label={`Dompet (${wallets.length})`}
                icon={<Landmark className="w-3.5 h-3.5" />}
                variant="light"
                compact
                onClick={onWalletsTap}
              />
              <PillButton
                label="Insight"
                icon={<BarChart3 className="w-3.5 h-3.5" />}
                variant="darkSolid"
                compact
                onClick={onInsightTap}
              />
            </div>
          </GlassSurface>
        </div>

        {/* Slide 2: Sisa Aman Belanja */}
        <div className="w-full shrink-0 snap-center px-5 pt-1 pb-2.5">
          <GlassSurface
            showMeshGlow
            className="p-[18px] h-[228px] flex flex-col justify-between"
          >
            <div>
              <div className="flex items-center justify-between gap-2">
                <div className="flex items-center gap-1.5 min-w-0">
                  {safeToSpendSummary.isDeficit ? (
                    <AlertTriangle className="w-4 h-4 text-[#DC2626] shrink-0" />
                  ) : (
                    <ShieldCheck className="w-4 h-4 text-[#15803D] shrink-0" />
                  )}
                  <span className="text-[12.5px] font-bold text-[#4B5563] truncate">
                    Sisa Aman ({safeToSpendSummary.daysUntilAllowance} hari ke kiriman)
                  </span>
                </div>
                <StatusBadge
                  label={safeToSpendSummary.isDeficit ? "Perlu Atur" : "Aman"}
                  tone={safeToSpendSummary.isDeficit ? "danger" : "positive"}
                />
              </div>

              <div
                className={[
                  "mt-2.5 text-[28px] font-extrabold tracking-[-0.03em] tabular-nums-rupopi truncate",
                  safeToSpendSummary.isDeficit
                    ? "text-[#DC2626]"
                    : "text-[#111315]",
                ].join(" ")}
              >
                {obscureBalance
                  ? "Rp ******"
                  : formatRupiah(safeToSpendSummary.safeToSpend)}
              </div>

              <p className="mt-1 text-[11.5px] font-semibold text-[#7B838F] truncate">
                {obscureBalance
                  ? "Setelah dikurangi titipan, tagihan & budget"
                  : `Titipan ${formatCompactRupiah(safeToSpendSummary.totalEntrustedHeld)} - Tagihan ${formatCompactRupiah(safeToSpendSummary.upcomingBillsDue)}`}
              </p>
            </div>

            <div className="grid grid-cols-2 gap-2">
              <PillButton
                label="Coba Dulu"
                icon={<FlaskConical className="w-3.5 h-3.5" />}
                variant="lime"
                compact
                expand
                onClick={onTryFirstTap}
              />
              <PillButton
                label="Susun Ulang"
                icon={<SlidersHorizontal className="w-3.5 h-3.5" />}
                variant="light"
                compact
                expand
                onClick={onReplanTap}
              />
            </div>
          </GlassSurface>
        </div>

        {/* Slide 3: Progress Tabungan */}
        <div className="w-full shrink-0 snap-center px-5 pt-1 pb-2.5">
          <GlassSurface
            showMeshGlow
            className="p-[18px] h-[228px] flex flex-col justify-between"
          >
            <div>
              <div className="flex items-center justify-between gap-2">
                <div className="flex items-center gap-1.5 min-w-0">
                  <PiggyBank className="w-4 h-4 text-[#111315] shrink-0" />
                  <span className="text-[13px] font-bold text-[#4B5563] truncate">
                    Progress Rencana Tabungan
                  </span>
                </div>
                <StatusBadge
                  label={`${savingsPct}% tercapai`}
                  tone={savingsPct >= 100 ? "positive" : "info"}
                />
              </div>

              <div className="mt-2.5 text-[27px] font-extrabold tracking-[-0.03em] text-[#111315] tabular-nums-rupopi truncate">
                {obscureBalance ? "Rp ******" : formatRupiah(totalSavings)}
              </div>
              <p className="text-xs font-semibold text-[#7B838F] truncate">
                {totalSavingsTarget > 0
                  ? `Target total ${obscureBalance ? "Rp ******" : formatRupiah(totalSavingsTarget)}`
                  : "Belum ada target tabungan aktif"}
              </p>

              <div className="mt-3 h-2.5 w-full rounded-full bg-[#F1F3EE] overflow-hidden">
                <div
                  className="h-full rounded-full bg-gradient-to-r from-[#15803D] to-[#D4F872] transition-all duration-500"
                  style={{ width: `${savingsPct}%` }}
                />
              </div>
            </div>

            <div className="flex items-center justify-between gap-2">
              {topGoal ? (
                <div className="inline-flex items-center gap-1.5 rounded-full bg-[#F1F3EE] px-3 py-1.5 text-xs font-bold text-[#111315] min-w-0">
                  <span
                    className="w-2 h-2 rounded-full shrink-0"
                    style={{ backgroundColor: topGoal.colorHex }}
                  />
                  <span className="truncate">{topGoal.title}</span>
                  <span className="text-[#15803D] shrink-0">
                    {Math.min(
                      100,
                      Math.round(
                        (topGoal.currentAmount /
                          Math.max(1, topGoal.targetAmount)) *
                          100
                      )
                    )}
                    %
                  </span>
                </div>
              ) : (
                <span className="text-xs font-semibold text-[#7B838F]">
                  Buat target pertamamu
                </span>
              )}
              <PillButton
                label={topGoal ? "Lihat" : "Buat"}
                icon={<ArrowRight className="w-3.5 h-3.5" />}
                variant={topGoal ? "light" : "lime"}
                compact
                onClick={onSavingsTap}
              />
            </div>
          </GlassSurface>
        </div>

        {/* Slide 4: Budget & Tagihan */}
        <div className="w-full shrink-0 snap-center px-5 pt-1 pb-2.5">
          <GlassSurface
            showMeshGlow
            className="p-[18px] h-[228px] flex flex-col justify-between"
          >
            <div>
              <div className="flex items-center justify-between gap-2">
                <div className="flex items-center gap-1.5 min-w-0">
                  <PieChart className="w-4 h-4 text-[#111315] shrink-0" />
                  <span className="text-[13px] font-bold text-[#4B5563] truncate">
                    Budget & Tagihan Bulan Ini
                  </span>
                </div>
                <StatusBadge
                  label={
                    budgetPct >= 100
                      ? "Budget Penuh"
                      : unpaidBills.length > 0
                        ? `${unpaidBills.length} Aktif`
                        : "Terkendali"
                  }
                  tone={
                    budgetPct >= 100
                      ? "danger"
                      : unpaidBills.length > 0
                        ? "warning"
                        : "positive"
                  }
                />
              </div>

              <div className="mt-3 flex items-center justify-between gap-2 text-xs">
                <span className="font-semibold text-[#7B838F]">
                  Budget Terpakai
                </span>
                <span className="font-extrabold text-[#111315] tabular-nums-rupopi truncate">
                  {totalBudgetLimit > 0
                    ? obscureBalance
                      ? `${budgetPct}% (Rp ******)`
                      : `${budgetPct}% (${formatCompactRupiah(totalBudgetSpent)} / ${formatCompactRupiah(totalBudgetLimit)})`
                    : "Belum diatur"}
                </span>
              </div>
              <div className="mt-1.5 h-2 w-full rounded-full bg-[#F1F3EE] overflow-hidden">
                <div
                  className="h-full rounded-full transition-all duration-500"
                  style={{
                    width: `${Math.min(100, budgetPct)}%`,
                    backgroundColor:
                      budgetPct >= 100
                        ? "#DC2626"
                        : budgetPct >= 80
                          ? "#D97706"
                          : "#15803D",
                  }}
                />
              </div>

              <div className="mt-3 flex items-center justify-between rounded-2xl bg-[#F1F3EE] px-3 py-2">
                <div className="flex items-center gap-2 min-w-0">
                  {unpaidBills.length === 0 ? (
                    <CheckCircle2 className="w-4 h-4 text-[#15803D] shrink-0" />
                  ) : (
                    <Receipt className="w-4 h-4 text-[#111315] shrink-0" />
                  )}
                  <span className="text-xs font-semibold text-[#4B5563] truncate">
                    Tagihan & Hutang
                  </span>
                </div>
                <span
                  className={[
                    "text-xs font-extrabold tabular-nums-rupopi",
                    unpaidBills.length === 0
                      ? "text-[#15803D]"
                      : "text-[#111315]",
                  ].join(" ")}
                >
                  {unpaidBills.length === 0
                    ? "Semua lunas"
                    : obscureBalance
                      ? "Rp ******"
                      : formatCompactRupiah(unpaidTotal)}
                </span>
              </div>
            </div>

            <div className="flex items-center justify-between text-xs">
              <span className="font-semibold text-[#7B838F]">
                {budgets.length} Budget, {billsDebts.length} Tagihan
              </span>
              <button
                type="button"
                onClick={onSavingsTap}
                className="font-extrabold text-[#111315] inline-flex items-center gap-1 cursor-pointer"
              >
                Kelola
                <ChevronRight className="w-3.5 h-3.5" />
              </button>
            </div>
          </GlassSurface>
        </div>
      </div>

      {/* Indicator Dots */}
      <div className="flex items-center justify-center gap-1.5 mt-0.5">
        {SLIDE_LABELS.map((label, idx) => (
          <button
            key={label}
            type="button"
            aria-label={`Lihat ${label}`}
            onClick={() => goToSlide(idx)}
            className={[
              "h-[7px] rounded-full transition-all duration-200 cursor-pointer",
              idx === currentSlide
                ? "w-[22px] bg-[#111315]"
                : "w-[7px] bg-[#7B838F]/30",
            ].join(" ")}
          />
        ))}
      </div>
    </div>
  );
}
