"use client";

import React from "react";

interface StatusBadgeProps {
  label: string;
  tone?: "positive" | "warning" | "danger" | "info" | "neutral";
  icon?: React.ReactNode;
  className?: string;
}

const TONE_CLASSES: Record<NonNullable<StatusBadgeProps["tone"]>, string> = {
  positive: "bg-[#D8F5E5] text-[#15803D]",
  warning: "bg-[#FAE2D4] text-[#D97706]",
  danger: "bg-[#FEE2E2] text-[#DC2626]",
  info: "bg-[#D9EEFF] text-[#1D6FE0]",
  neutral: "bg-[#F1F3EE] text-[#4B5563]",
};

export function StatusBadge({
  label,
  tone = "neutral",
  icon,
  className = "",
}: StatusBadgeProps) {
  return (
    <span
      className={[
        "inline-flex items-center gap-1 rounded-full px-2.5 py-1 text-[11px] font-bold leading-none whitespace-nowrap",
        TONE_CLASSES[tone],
        className,
      ].join(" ")}
    >
      {icon}
      {label}
    </span>
  );
}
