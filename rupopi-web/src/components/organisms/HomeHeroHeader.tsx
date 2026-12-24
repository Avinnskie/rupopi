"use client";

import React from "react";
import {
  ArrowDownLeft,
  ArrowLeftRight,
  ArrowUpRight,
  Bell,
  FlaskConical,
  PiggyBank,
  SlidersHorizontal,
} from "lucide-react";

import type {
  BillDebtModel,
  BudgetModel,
  SavingsGoalModel,
  WalletModel,
} from "@/data";
import { CircleActionButton } from "@/components/atoms";
import {
  HomeHeroCarousel,
  IosInstallBanner,
  SpendingSummaryCard,
  WeeklyCheckInCard,
} from "@/components/molecules";
import type {
  SafeToSpendSummary,
  WeeklyCheckInInsight,
} from "@/lib/financePlannerEngine";
import { fullDayDate } from "@/lib/formatters";

interface HomeHeroHeaderProps {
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
  weeklyCheckIn: WeeklyCheckInInsight | null;
  monthlyExpense: number;
  monthlyVoucherSavings: number;
  topCategoryIds: string[];
  obscureBalance: boolean;
  alertCount: number;
  showInstallBanner: boolean;
  isIosSafari: boolean;
  canPromptNativeInstall: boolean;
  onInstallNative: () => void;
  onDismissInstallBanner: () => void;
  onSelectWalletFilter: (walletId: string | null) => void;
  onToggleObscure: () => void;
  onAlertsTap: () => void;
  onAddIncomeTap: () => void;
  onAddExpenseTap: () => void;
  onTransferTap: () => void;
  onSavingsTap: () => void;
  onWalletsTap: () => void;
  onInsightTap: () => void;
  onTryFirstTap: () => void;
  onReplanTap: () => void;
  onDismissCheckIn: (weekKey: string) => void;
  onAdoptCheckIn: (insight: WeeklyCheckInInsight) => void;
}

export function HomeHeroHeader({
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
  weeklyCheckIn,
  monthlyExpense,
  monthlyVoucherSavings,
  topCategoryIds,
  obscureBalance,
  alertCount,
  showInstallBanner,
  isIosSafari,
  canPromptNativeInstall,
  onInstallNative,
  onDismissInstallBanner,
  onSelectWalletFilter,
  onToggleObscure,
  onAlertsTap,
  onAddIncomeTap,
  onAddExpenseTap,
  onTransferTap,
  onSavingsTap,
  onWalletsTap,
  onInsightTap,
  onTryFirstTap,
  onReplanTap,
  onDismissCheckIn,
  onAdoptCheckIn,
}: HomeHeroHeaderProps) {
  return (
    <div className="space-y-4">
      {/* Minimalist Top Bar: Rupopi + Date, Notification Bell Only */}
      <header className="px-5 pt-4 flex items-center justify-between gap-3">
        <div className="min-w-0">
          <h1 className="text-[22px] font-extrabold tracking-[-0.03em] text-[#111315] leading-tight">
            Rupopi
          </h1>
          <p className="text-[12.5px] font-medium text-[#7B838F] mt-0.5 truncate">
            {fullDayDate()}
          </p>
        </div>

        <button
          type="button"
          onClick={onAlertsTap}
          aria-label="Notifikasi dan pengingat"
          className="relative w-11 h-11 rounded-full bg-white border border-[#E7EAE3] flex items-center justify-center text-[#111315] shadow-[0_4px_14px_rgba(17,19,21,0.04)] hover:bg-[#F8F9F6] active:scale-95 transition-all cursor-pointer shrink-0"
        >
          <Bell className="w-[19px] h-[19px]" />
          {alertCount > 0 && (
            <span className="absolute top-2.5 right-2.5 w-2.5 h-2.5 rounded-full bg-[#DC2626] ring-2 ring-white" />
          )}
        </button>
      </header>

      {/* 4-Slide Swipeable Hero Carousel */}
      <HomeHeroCarousel
        displayedBalance={displayedBalance}
        activeWallet={activeWallet}
        wallets={wallets}
        totalSavings={totalSavings}
        totalSavingsTarget={totalSavingsTarget}
        savingsGoals={savingsGoals}
        budgets={budgets}
        spendByCategory={spendByCategory}
        billsDebts={billsDebts}
        safeToSpendSummary={safeToSpendSummary}
        monthlyVoucherSavings={monthlyVoucherSavings}
        obscureBalance={obscureBalance}
        onSelectWalletFilter={onSelectWalletFilter}
        onToggleObscure={onToggleObscure}
        onAddIncomeTap={onAddIncomeTap}
        onSavingsTap={onSavingsTap}
        onWalletsTap={onWalletsTap}
        onInsightTap={onInsightTap}
        onTryFirstTap={onTryFirstTap}
        onReplanTap={onReplanTap}
      />

      {/* Quick Action Circles */}
      <div className="px-5 grid grid-cols-4 gap-2 pt-1">
        <CircleActionButton
          icon={<ArrowDownLeft className="w-5 h-5" />}
          label="Isi Saldo"
          highlighted
          onClick={onAddIncomeTap}
        />
        <CircleActionButton
          icon={<ArrowUpRight className="w-5 h-5" />}
          label="Catat"
          onClick={onAddExpenseTap}
        />
        <CircleActionButton
          icon={<ArrowLeftRight className="w-5 h-5" />}
          label="Transfer"
          onClick={onTransferTap}
        />
        <CircleActionButton
          icon={<PiggyBank className="w-5 h-5" />}
          label="Nabung"
          onClick={onSavingsTap}
        />
      </div>

      {/* Coba Dulu & Susun Ulang Quick Strip */}
      <div className="px-5 grid grid-cols-2 gap-2.5">
        <button
          type="button"
          onClick={onTryFirstTap}
          className="flex items-center gap-2.5 rounded-2xl bg-white border border-[#E7EAE3] px-3.5 py-3 text-left shadow-[0_4px_14px_rgba(17,19,21,0.03)] hover:bg-[#F8F9F6] active:scale-[0.98] transition-all cursor-pointer"
        >
          <span className="w-9 h-9 rounded-xl bg-[#D4F872]/55 text-[#111315] flex items-center justify-center shrink-0">
            <FlaskConical className="w-4 h-4" />
          </span>
          <div className="min-w-0">
            <p className="text-[13px] font-extrabold text-[#111315] truncate">
              Coba Dulu
            </p>
            <p className="text-[11px] font-medium text-[#7B838F] truncate">
              Simulasi beli aman
            </p>
          </div>
        </button>

        <button
          type="button"
          onClick={onReplanTap}
          className="flex items-center gap-2.5 rounded-2xl bg-white border border-[#E7EAE3] px-3.5 py-3 text-left shadow-[0_4px_14px_rgba(17,19,21,0.03)] hover:bg-[#F8F9F6] active:scale-[0.98] transition-all cursor-pointer"
        >
          <span className="w-9 h-9 rounded-xl bg-[#E6DFFD] text-[#111315] flex items-center justify-center shrink-0">
            <SlidersHorizontal className="w-4 h-4" />
          </span>
          <div className="min-w-0">
            <p className="text-[13px] font-extrabold text-[#111315] truncate">
              Susun Ulang
            </p>
            <p className="text-[11px] font-medium text-[#7B838F] truncate">
              Pulihkan rencana
            </p>
          </div>
        </button>
      </div>

      {/* iOS / PWA Install Guide Banner (auto-hides once installed) */}
      {showInstallBanner && (
        <div className="px-5">
          <IosInstallBanner
            isIosSafari={isIosSafari}
            canPromptNative={canPromptNativeInstall}
            onInstallNative={onInstallNative}
            onDismiss={onDismissInstallBanner}
          />
        </div>
      )}

      {/* Monthly Spending Summary -> Opens Insight */}
      <div className="px-5">
        <SpendingSummaryCard
          monthlyExpense={monthlyExpense}
          topCategoryIds={topCategoryIds}
          onClick={onInsightTap}
        />
      </div>

      {/* Weekly Check-In Card */}
      {weeklyCheckIn && (
        <div className="px-5">
          <WeeklyCheckInCard
            insight={weeklyCheckIn}
            onMarkOneTime={() => onDismissCheckIn(weeklyCheckIn.weekKey)}
            onAdoptPlan={() => onAdoptCheckIn(weeklyCheckIn)}
          />
        </div>
      )}
    </div>
  );
}
