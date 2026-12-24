"use client";

import React from "react";

import { WalletsSection } from "@/components/organisms";
import { useFinance } from "@/components/providers";

export function WalletsTemplate() {
  const {
    wallets,
    totalBalance,
    hiddenWalletIds,
    areAllWalletBalancesHidden,
    toggleWalletBalanceHidden,
    toggleAllWalletBalancesHidden,
    addWallet,
    toggleWalletFreeze,
    toggleWalletActive,
    deleteWallet,
    showToast,
  } = useFinance();

  return (
    <div className="px-5 pt-4 pb-safe-dock space-y-4">
      <header>
        <h1 className="text-[22px] font-extrabold tracking-[-0.03em] text-[#111315]">
          Dompet
        </h1>
        <p className="text-xs font-medium text-[#7B838F]">
          Kelola saldo rekening, e-wallet, dan dompet tunai Anda
        </p>
      </header>

      <WalletsSection
        wallets={wallets}
        totalBalance={totalBalance}
        hiddenWalletIds={hiddenWalletIds}
        areAllWalletBalancesHidden={areAllWalletBalancesHidden}
        onToggleWalletHidden={toggleWalletBalanceHidden}
        onToggleAllHidden={toggleAllWalletBalancesHidden}
        onAddWallet={async (params) => {
          await addWallet(params);
          showToast("Dompet Ditambahkan", params.name);
        }}
        onToggleFreeze={async (id) => {
          await toggleWalletFreeze(id);
          showToast("Status Dompet Diperbarui");
        }}
        onToggleActive={async (id) => {
          await toggleWalletActive(id);
          showToast("Perhitungan Saldo Diperbarui");
        }}
        onDeleteWallet={async (id) => {
          await deleteWallet(id);
          showToast("Dompet Dihapus");
        }}
      />
    </div>
  );
}
