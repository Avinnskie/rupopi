"use client";

import React from "react";
import { Loader2 } from "lucide-react";

export type PillButtonVariant =
  | "lime"
  | "darkSolid"
  | "light"
  | "accentMint"
  | "danger";

interface PillButtonProps
  extends React.ButtonHTMLAttributes<HTMLButtonElement> {
  label: string;
  icon?: React.ReactNode;
  variant?: PillButtonVariant;
  compact?: boolean;
  expand?: boolean;
  isLoading?: boolean;
}

const VARIANT_CLASSES: Record<PillButtonVariant, string> = {
  lime: "bg-[#D4F872] text-[#111315] hover:bg-[#c9f25c] border-transparent",
  darkSolid: "bg-[#111315] text-white hover:bg-[#23272b] border-transparent",
  light: "bg-white text-[#111315] hover:bg-[#F8F9F6] border-[#E7EAE3]",
  accentMint:
    "bg-[#D8F5E5] text-[#111315] hover:bg-[#c8efda] border-transparent",
  danger: "bg-[#FEE2E2] text-[#DC2626] hover:bg-[#fecaca] border-transparent",
};

export function PillButton({
  label,
  icon,
  variant = "lime",
  compact = false,
  expand = false,
  isLoading = false,
  disabled,
  className = "",
  type = "button",
  ...rest
}: PillButtonProps) {
  return (
    <button
      type={type}
      disabled={disabled || isLoading}
      className={[
        "inline-flex items-center justify-center gap-2 rounded-full border font-bold transition-all active:scale-[0.96] disabled:opacity-50 disabled:cursor-not-allowed cursor-pointer select-none",
        compact ? "px-3.5 py-2 text-xs" : "px-5 py-3 text-sm",
        expand ? "w-full" : "",
        VARIANT_CLASSES[variant],
        className,
      ].join(" ")}
      {...rest}
    >
      {isLoading ? (
        <Loader2 className="w-4 h-4 animate-spin shrink-0" />
      ) : (
        icon && <span className="shrink-0 flex items-center">{icon}</span>
      )}
      <span className="truncate">{label}</span>
    </button>
  );
}
