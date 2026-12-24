"use client";

import React from "react";

import { ReceiptScannerPanel } from "@/components/organisms";
import { useFinance } from "@/components/providers";
import { formatCompactRupiah } from "@/lib/formatters";

interface ScannerTemplateProps {
  onBack: () => void;
}

export function ScannerTemplate({ onBack }: ScannerTemplateProps) {
  const {
    wallets,
    walletsById,
    scannerDraft,
    consumeScannerDraft,
    addTransaction,
    markPlannedPurchaseStatus,
    showSuccessOverlay,
  } = useFinance();

  return (
    <ReceiptScannerPanel
      wallets={wallets}
      prefillDraft={scannerDraft}
      onBack={onBack}
      onSaveReceipt={async (payload) => {
        const draft = consumeScannerDraft();
        await addTransaction({
          walletId: payload.walletId,
          title: payload.title,
          merchant: payload.merchant,
          categoryId: payload.categoryId,
          type: "expense",
          amount: payload.amount,
          discountAmount: payload.discountAmount,
          note: payload.note || null,
          occurredAt: payload.occurredAt,
          isFromReceipt: true,
          receiptItems: payload.items,
          receiptRawText: payload.rawText,
        });

        if (draft?.plannedPurchaseId) {
          await markPlannedPurchaseStatus(draft.plannedPurchaseId, "bought");
        }

        const walletName = walletsById[payload.walletId]?.name ?? "Dompet";
        const discountNote =
          payload.discountAmount > 0
            ? ` - Hemat ${formatCompactRupiah(payload.discountAmount)}`
            : "";

        showSuccessOverlay({
          amount: payload.amount,
          title: "Struk Berhasil Disimpan",
          subtitle: `${payload.merchant} (${walletName})${discountNote}`,
        });
        onBack();
      }}
    />
  );
}
