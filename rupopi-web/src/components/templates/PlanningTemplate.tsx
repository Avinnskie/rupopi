"use client";

import React, { useState } from "react";
import { FlaskConical, SlidersHorizontal } from "lucide-react";

import type { ScannerPrefillDraft } from "@/data";
import { GlassSurface, PillButton, StatusBadge } from "@/components/atoms";
import {
  PlanningSections,
  ReplanRecoveryModal,
  TryFirstSimulatorModal,
  type PlanningTabKey,
} from "@/components/organisms";
import { useFinance } from "@/components/providers";
import { formatCompactRupiah, formatRupiah } from "@/lib/formatters";

interface PlanningTemplateProps {
  onOpenScannerWithDraft: (draft: ScannerPrefillDraft) => void;
}

const SUB_TABS: { key: PlanningTabKey; label: string }[] = [
  { key: "savings", label: "Tabungan" },
  { key: "budget", label: "Budget" },
  { key: "bills", label: "Tagihan" },
  { key: "entrusted", label: "Titipan" },
];

export function PlanningTemplate({
  onOpenScannerWithDraft,
}: PlanningTemplateProps) {
  const {
    wallets,
    walletsById,
    savingsGoals,
    currentMonthBudgets,
    currentMonthSpendByCategory,
    billsDebts,
    entrustedFunds,
    activePlannedPurchases,
    safeToSpendSummary,
    addSavingsGoal,
    contributeToGoal,
    deleteSavingsGoal,
    upsertBudget,
    deleteBudget,
    addBillDebt,
    payBillDebt,
    deleteBillDebt,
    addEntrustedFund,
    releaseEntrustedFund,
    deleteEntrustedFund,
    addPlannedPurchase,
    markPlannedPurchaseStatus,
    applyReplanAdjustments,
    showSuccessOverlay,
    showToast,
  } = useFinance();

  const [subTab, setSubTab] = useState<PlanningTabKey>("savings");
  const [tryFirstOpen, setTryFirstOpen] = useState(false);
  const [replanOpen, setReplanOpen] = useState(false);

  return (
    <div className="px-5 pt-4 pb-safe-dock space-y-4">
      {/* Header */}
      <header className="flex items-center justify-between gap-2">
        <div>
          <h1 className="text-[22px] font-extrabold tracking-[-0.03em] text-[#111315]">
            Rencana
          </h1>
          <p className="text-xs font-medium text-[#7B838F]">
            Tabungan, budget bulanan, tagihan, dan uang titipan
          </p>
        </div>
        <StatusBadge
          label={safeToSpendSummary.isDeficit ? "Perlu Susun Ulang" : "Sisa Aman"}
          tone={safeToSpendSummary.isDeficit ? "danger" : "positive"}
        />
      </header>

      {/* Compact Safe-to-Spend & Quick Tools Card */}
      <GlassSurface showMeshGlow className="p-4">
        <div className="flex items-center justify-between gap-2">
          <div>
            <p className="text-xs font-semibold text-[#7B838F]">
              Sisa Aman ({safeToSpendSummary.daysUntilAllowance} hari lagi)
            </p>
            <p
              className={[
                "mt-0.5 text-[24px] font-extrabold tracking-[-0.03em] tabular-nums-rupopi",
                safeToSpendSummary.isDeficit
                  ? "text-[#DC2626]"
                  : "text-[#111315]",
              ].join(" ")}
            >
              {formatRupiah(safeToSpendSummary.safeToSpend)}
            </p>
          </div>
          <div className="text-right text-[11px] font-semibold text-[#7B838F]">
            <p>Titipan: {formatCompactRupiah(safeToSpendSummary.totalEntrustedHeld)}</p>
            <p>Tagihan: {formatCompactRupiah(safeToSpendSummary.upcomingBillsDue)}</p>
          </div>
        </div>

        <div className="mt-3 grid grid-cols-2 gap-2">
          <PillButton
            label="Coba Dulu"
            icon={<FlaskConical className="w-3.5 h-3.5" />}
            variant="lime"
            compact
            expand
            onClick={() => setTryFirstOpen(true)}
          />
          <PillButton
            label="Susun Ulang"
            icon={<SlidersHorizontal className="w-3.5 h-3.5" />}
            variant="light"
            compact
            expand
            onClick={() => setReplanOpen(true)}
          />
        </div>
      </GlassSurface>

      {/* 4-Way Sub-Tab Switcher */}
      <div className="grid grid-cols-4 gap-1 rounded-full bg-white border border-[#E7EAE3] p-1">
        {SUB_TABS.map((t) => {
          const active = subTab === t.key;
          return (
            <button
              key={t.key}
              type="button"
              onClick={() => setSubTab(t.key)}
              className={[
                "rounded-full py-2 text-[11.5px] font-extrabold transition-all cursor-pointer truncate",
                active
                  ? "bg-[#111315] text-white shadow-sm"
                  : "text-[#4B5563] hover:text-[#111315]",
              ].join(" ")}
            >
              {t.label}
            </button>
          );
        })}
      </div>

      {/* Active Sub-Tab Body */}
      <PlanningSections
        activeSubTab={subTab}
        wallets={wallets}
        walletsById={walletsById}
        savingsGoals={savingsGoals}
        budgets={currentMonthBudgets}
        spendByCategory={currentMonthSpendByCategory}
        billsDebts={billsDebts}
        entrustedFunds={entrustedFunds}
        plannedPurchases={activePlannedPurchases}
        onAddSavingsGoal={async (params) => {
          await addSavingsGoal(params);
          showToast("Target Dibuat", params.title);
        }}
        onContributeGoal={async (params) => {
          await contributeToGoal(params);
          const goalName =
            savingsGoals.find((g) => g.id === params.goalId)?.title ?? "Tabungan";
          showSuccessOverlay({
            amount: params.amount,
            title: "Setoran Tabungan Berhasil",
            subtitle: `Masuk ke target ${goalName}`,
          });
        }}
        onDeleteGoal={async (id) => {
          await deleteSavingsGoal(id);
          showToast("Target Dihapus");
        }}
        onUpsertBudget={async (params) => {
          await upsertBudget(params);
          showToast("Budget Disimpan", "Batas belanja bulan ini diperbarui");
        }}
        onDeleteBudget={async (id) => {
          await deleteBudget(id);
          showToast("Budget Dihapus");
        }}
        onAddBillDebt={async (params) => {
          await addBillDebt(params);
          showToast("Tagihan Ditambahkan", params.title);
        }}
        onPayBillDebt={async (params) => {
          await payBillDebt(params);
          const item = billsDebts.find((b) => b.id === params.itemId);
          showSuccessOverlay({
            amount: params.payAmount,
            title:
              item?.kind === "receivable"
                ? "Piutang Diterima"
                : "Pembayaran Tagihan Berhasil",
            subtitle: item?.title ?? "Tagihan tercatat lunas",
          });
        }}
        onDeleteBillDebt={async (id) => {
          await deleteBillDebt(id);
          showToast("Tagihan Dihapus");
        }}
        onAddEntrusted={async (params) => {
          await addEntrustedFund(params);
          showToast(
            "Titipan Dicatat",
            "Dikecualikan otomatis dari Sisa Aman"
          );
        }}
        onReleaseEntrusted={async (params) => {
          await releaseEntrustedFund(params);
          showToast("Dana Titipan Disalurkan");
        }}
        onDeleteEntrusted={async (id) => {
          await deleteEntrustedFund(id);
          showToast("Catatan Titipan Dihapus");
        }}
        onScanPlannedPurchase={onOpenScannerWithDraft}
        onCancelPlannedPurchase={async (id) => {
          await markPlannedPurchaseStatus(id, "cancelled");
          showToast("Rencana Belanja Dibatalkan");
        }}
      />

      {tryFirstOpen && (
        <TryFirstSimulatorModal
          safeToSpendSummary={safeToSpendSummary}
          onClose={() => setTryFirstOpen(false)}
          onSavePlanned={async (payload) => {
            await addPlannedPurchase(payload);
            showToast("Rencana Belanja Disimpan");
          }}
          onProceedToScan={onOpenScannerWithDraft}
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
            showToast("Rencana Diperbarui");
          }}
        />
      )}
    </div>
  );
}
