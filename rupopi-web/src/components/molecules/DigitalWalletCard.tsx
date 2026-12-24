"use client";

import React from "react";
import {
  Banknote,
  Eye,
  EyeOff,
  Landmark,
  Smartphone,
  Snowflake,
  Trash2,
} from "lucide-react";

import {
  WALLET_THEME_STYLES,
  WALLET_TYPE_LABELS,
  type WalletModel,
} from "@/data";
import { formatRupiah } from "@/lib/formatters";

interface DigitalWalletCardProps {
  wallet: WalletModel;
  isBalanceHidden: boolean;
  canDelete: boolean;
  onToggleHidden: () => void;
  onToggleFreeze: () => void;
  onToggleActive: () => void;
  onDelete: () => void;
}

export function DigitalWalletCard({
  wallet,
  isBalanceHidden,
  canDelete,
  onToggleHidden,
  onToggleFreeze,
  onToggleActive,
  onDelete,
}: DigitalWalletCardProps) {
  const theme = WALLET_THEME_STYLES[wallet.themeKey];
  const TypeIcon =
    wallet.type === "bank"
      ? Landmark
      : wallet.type === "ewallet"
        ? Smartphone
        : Banknote;

  return (
    <div
      className={[
        "rounded-[26px] p-5 transition-all relative overflow-hidden",
        !wallet.isActive ? "opacity-60 grayscale-[35%]" : "",
      ].join(" ")}
      style={{ background: theme.gradient, color: theme.fg }}
    >
      <div className="flex items-center justify-between gap-2">
        <div className="flex items-center gap-2 min-w-0">
          <TypeIcon className="w-4 h-4 shrink-0" />
          <span className="text-[15px] font-extrabold truncate">
            {wallet.name}
          </span>
        </div>
        <span
          className="rounded-full px-3 py-1 text-[11px] font-bold tracking-wider shrink-0"
          style={{ backgroundColor: theme.chipBg }}
        >
          **** {wallet.accountSuffix}
        </span>
      </div>

      <p
        className="mt-4 text-xs font-semibold"
        style={{ color: theme.mutedFg }}
      >
        {WALLET_TYPE_LABELS[wallet.type]}
        {wallet.isFrozen ? " - Dibekukan" : ""}
      </p>

      <div className="mt-1 text-[26px] font-extrabold tracking-[-0.03em] tabular-nums-rupopi truncate">
        {isBalanceHidden ? "Rp ******" : formatRupiah(wallet.balance)}
      </div>

      <div className="mt-5 flex items-center justify-between gap-2">
        <div className="flex items-center gap-2">
          <button
            type="button"
            onClick={onToggleFreeze}
            title={wallet.isFrozen ? "Buka beku dompet" : "Bekukan dompet"}
            className="w-9 h-9 rounded-full flex items-center justify-center transition-transform active:scale-90 cursor-pointer"
            style={{
              backgroundColor: wallet.isFrozen ? "#111315" : theme.chipBg,
              color: wallet.isFrozen ? "#D4F872" : theme.fg,
            }}
          >
            <Snowflake className="w-4 h-4" />
          </button>
          <button
            type="button"
            onClick={onToggleHidden}
            title={
              isBalanceHidden
                ? `Tampilkan saldo ${wallet.name}`
                : `Sembunyikan saldo ${wallet.name}`
            }
            className="w-9 h-9 rounded-full flex items-center justify-center transition-transform active:scale-90 cursor-pointer"
            style={{ backgroundColor: theme.chipBg }}
          >
            {isBalanceHidden ? (
              <EyeOff className="w-4 h-4" />
            ) : (
              <Eye className="w-4 h-4" />
            )}
          </button>
          {canDelete && (
            <button
              type="button"
              onClick={onDelete}
              title={`Hapus ${wallet.name}`}
              className="w-9 h-9 rounded-full flex items-center justify-center transition-transform active:scale-90 cursor-pointer"
              style={{ backgroundColor: theme.chipBg }}
            >
              <Trash2 className="w-4 h-4" />
            </button>
          )}
        </div>

        <button
          type="button"
          onClick={onToggleActive}
          role="switch"
          aria-checked={wallet.isActive}
          aria-label={`Aktifkan ${wallet.name}`}
          className="w-12 h-7 rounded-full p-1 transition-colors cursor-pointer flex items-center"
          style={{
            backgroundColor: wallet.isActive
              ? "rgba(17,19,21,0.34)"
              : "rgba(17,19,21,0.16)",
            justifyContent: wallet.isActive ? "flex-end" : "flex-start",
          }}
        >
          <span className="w-5 h-5 rounded-full bg-white shadow-sm block" />
        </button>
      </div>
    </div>
  );
}
