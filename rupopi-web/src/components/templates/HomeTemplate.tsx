"use client";

import React, { useMemo, useState } from "react";

import type { ScannerPrefillDraft } from "@/data";
import {
  AlertsCenterModal,
  HomeHeroHeader,
  ReplanRecoveryModal,
  TransactionCalculatorModal,
  TransactionsSection,
  TryFirstSimulatorModal,
} from "@/components/organisms";
import { useFinance } from "@/components/providers";
import { usePwaInstall } from "@/hooks/usePwaInstall";

interface HomeTemplateProps {
  onOpenPlanning: () => void;
  onOpenWallets: () => void;
  onOpenInsight: (initialTab: "stats" | "history") => void;
  onOpenScannerWithDraft: (draft: ScannerPrefillDraft) => void;
}

export function HomeTemplate({
  onOpenPlanning,
  onOpenWallets,
  onOpenInsight,
  onOpenScannerWithDraft,
}: HomeTemplateProps) {
  const {
    wallets,
    walletsById,
    transactions,
    savingsGoals,
    currentMonthBudgets,
    billsDebts,
    totalBalance,
    totalSavingsCollected,
    totalSavingsTarget,
    currentMonthExpense,
    currentMonthVoucherSavings,
    currentMonthSpendByCategory,
    safeToSpendSummary,
    weeklyCheckInInsight,
    activeAlerts,
    areAllWalletBalancesHidden,
    toggleAllWalletBalancesHidden,
    addTransaction,
    deleteTransaction,
    addPlannedPurchase,
    applyReplanAdjustments,
    dismissWeeklyCheckIn,
    adoptWeeklyCheckInPlan,
    showSuccessOverlay,
    showToast,
  } = useFinance();

  const pwa = usePwaInstall();

  const [selectedWalletId, setSelectedWalletId] = useState<string | null>(null);
  const [calcModalType, setCalcModalType] = useState<
    null | "expense" | "income" | "transfer"
  >(null);
  const [alertsOpen, setAlertsOpen] = useState(false);
  const [tryFirstOpen, setTryFirstOpen] = useState(false);
  const [replanOpen, setReplanOpen] = useState(false);

  const activeWallet = selectedWalletId
    ? (walletsById[selectedWalletId] ?? null)
    : null;
  const displayedBalance = activeWallet ? activeWallet.balance : totalBalance;

  const filteredHomeTransactions = useMemo(() => {
    if (!activeWallet) return transactions;
    return transactions.filter(
      (tx) =>
        tx.walletId === activeWallet.id ||
        tx.destinationWalletId === activeWallet.id
    );
  }, [activeWallet, transactions]);

  const topCategoryIds = useMemo(() => {
    return Object.entries(currentMonthSpendByCategory)
      .sort((a, b) => b[1] - a[1])
      .map(([cid]) => cid)
      .slice(0, 2);
  }, [currentMonthSpendByCategory]);

  return (
    <div className="pb-safe-dock space-y-4">
      <HomeHeroHeader
        displayedBalance={displayedBalance}
        activeWallet={activeWallet}
        wallets={wallets}
        totalSavings={totalSavingsCollected}
        totalSavingsTarget={totalSavingsTarget}
        savingsGoals={savingsGoals}
        budgets={currentMonthBudgets}
        spendByCategory={currentMonthSpendByCategory}
        billsDebts={billsDebts}
        safeToSpendSummary={safeToSpendSummary}
        weeklyCheckIn={weeklyCheckInInsight}
        monthlyExpense={currentMonthExpense}
        monthlyVoucherSavings={currentMonthVoucherSavings}
        topCategoryIds={topCategoryIds}
        obscureBalance={areAllWalletBalancesHidden}
        alertCount={activeAlerts.length}
        showInstallBanner={pwa.showBanner}
        isIosSafari={pwa.isIosSafari}
        canPromptNativeInstall={pwa.canPromptNative}
        onInstallNative={pwa.promptInstall}
        onDismissInstallBanner={pwa.dismiss}
        onSelectWalletFilter={setSelectedWalletId}
        onToggleObscure={toggleAllWalletBalancesHidden}
        onAlertsTap={() => setAlertsOpen(true)}
        onAddIncomeTap={() => setCalcModalType("income")}
        onAddExpenseTap={() => setCalcModalType("expense")}
        onTransferTap={() => setCalcModalType("transfer")}
        onSavingsTap={onOpenPlanning}
        onWalletsTap={onOpenWallets}
        onInsightTap={() => onOpenInsight("stats")}
        onTryFirstTap={() => setTryFirstOpen(true)}
        onReplanTap={() => setReplanOpen(true)}
        onDismissCheckIn={(wk) => {
          dismissWeeklyCheckIn(wk);
          showToast("Check-in Disimpan", "Ditandai sebagai kejadian sekali saja");
        }}
        onAdoptCheckIn={async (insight) => {
          await adoptWeeklyCheckInPlan(insight);
          showToast(
            "Budget Diperbarui",
            `Target ${insight.categoryLabel} disesuaikan otomatis`
          );
        }}
      />

      {/* Compact Recent Transactions Preview (max 4 items) -> Opens Insight Riwayat */}
      <div className="px-5">
        <TransactionsSection
          transactions={filteredHomeTransactions}
          walletsById={walletsById}
          compactHomeMode
          onSeeAllTap={() => onOpenInsight("history")}
          onDeleteTransaction={deleteTransaction}
        />
      </div>

      {/* Modals */}
      {calcModalType && (
        <TransactionCalculatorModal
          initialType={calcModalType}
          wallets={wallets}
          onClose={() => setCalcModalType(null)}
          onSave={async (payload) => {
            await addTransaction(payload);
            const walletName = walletsById[payload.walletId]?.name ?? "Dompet";
            showSuccessOverlay({
              amount: payload.amount,
              title:
                payload.type === "income"
                  ? "Saldo Berhasil Ditambahkan"
                  : payload.type === "transfer"
                    ? "Transfer Berhasil Dicatat"
                    : "Pengeluaran Tercatat",
              subtitle: `${payload.title} - ${walletName}`,
            });
          }}
        />
      )}

      {alertsOpen && (
        <AlertsCenterModal
          alerts={activeAlerts}
          onClose={() => setAlertsOpen(false)}
        />
      )}

      {tryFirstOpen && (
        <TryFirstSimulatorModal
          safeToSpendSummary={safeToSpendSummary}
          onClose={() => setTryFirstOpen(false)}
          onSavePlanned={async (payload) => {
            await addPlannedPurchase(payload);
            showToast(
              "Rencana Belanja Disimpan",
              "Bisa kamu tinjau lagi di halaman Rencana"
            );
          }}
          onProceedToScan={(draft) => onOpenScannerWithDraft(draft)}
        />
      )}

      {replanOpen && (
        <ReplanRecoveryModal
          baseSummary={safeToSpendSummary}
          billsDebts={billsDebts}
          currentMonthBudgets={currentMonthBudgets}
          currentMonthSpendByCategory={currentMonthSpendByCategory}
          savingsGoals={savingsGoals}
          onClose={() => setReplanOpen(false)}
          onApply={async (params) => {
            await applyReplanAdjustments(params);
            showToast(
              "Rencana Diperbarui",
              "Tanggal kiriman dan batas budget telah disesuaikan"
            );
          }}
        />
      )}
    </div>
  );
}
