"use client";

import React from "react";

import {
  TX_TYPE_LABELS,
  WALLET_THEME_STYLES,
  type TransactionModel,
  type WalletModel,
} from "@/data";
import { CategoryIcon } from "@/components/atoms";
import {
  formatCompactRupiah,
  formatRupiah,
  relativeDay,
} from "@/lib/formatters";

interface TransactionRowProps {
  transaction: TransactionModel;
  wallet?: WalletModel;
  onClick?: () => void;
}

export function TransactionRow({
  transaction,
  wallet,
  onClick,
}: TransactionRowProps) {
  const isIncome = transaction.type === "income";
  const isSavings = transaction.type === "savings";
  const amountColor = isIncome
    ? "text-[#15803D]"
    : isSavings
      ? "text-[#1D6FE0]"
      : "text-[#111315]";

  const walletColor = wallet
    ? WALLET_THEME_STYLES[wallet.themeKey].accent
    : undefined;

  return (
    <button
      type="button"
      onClick={onClick}
      className="w-full py-3 flex items-center gap-3 text-left hover:bg-[#F8F9F6] rounded-xl px-1 -mx-1 transition-colors cursor-pointer"
    >
      <CategoryIcon
        categoryId={transaction.categoryId}
        walletDotColor={walletColor}
      />
      <div className="min-w-0 flex-1">
        <p className="text-[14px] font-bold text-[#111315] truncate">
          {transaction.title}
        </p>
        <p className="text-[11.5px] font-medium text-[#7B838F] truncate">
          {wallet?.name ?? "Dompet"} - {relativeDay(transaction.occurredAt)}
        </p>
      </div>
      <div className="text-right shrink-0">
        <p
          className={[
            "text-[14px] font-extrabold tabular-nums-rupopi",
            amountColor,
          ].join(" ")}
        >
          {formatRupiah(transaction.amount, {
            withSign: true,
            isPositive: isIncome,
          })}
        </p>
        {transaction.discountAmount > 0 ? (
          <span className="inline-block mt-0.5 rounded-full bg-[#D8F5E5] px-2 py-0.5 text-[10px] font-bold text-[#15803D]">
            Hemat {formatCompactRupiah(transaction.discountAmount)}
          </span>
        ) : (
          <p
            className={[
              "text-[11px] font-semibold",
              transaction.isFromReceipt
                ? "text-[#1D6FE0]"
                : "text-[#7B838F]",
            ].join(" ")}
          >
            {transaction.isFromReceipt
              ? "Scan OCR"
              : TX_TYPE_LABELS[transaction.type]}
          </p>
        )}
      </div>
    </button>
  );
}
