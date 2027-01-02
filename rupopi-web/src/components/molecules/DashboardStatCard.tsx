"use client";

import React from "react";

export type StatTone = "neutral" | "accent" | "success" | "warning" | "danger";

export interface DashboardStatCardProps {
  label: string;
  value: string | number;
  suffix?: string;
  subtitle?: string;
  badge?: string;
  tone?: StatTone;
  icon?: React.ReactNode;
  progressPct?: number | null;
}

const BADGE_TONES: Record<StatTone, string> = {
  neutral: "bg-mist text-ink-soft",
  accent: "bg-rupi/25 text-ink-main",
  success: "bg-emerald-500/15 text-emerald-700 dark:text-emerald-300",
  warning: "bg-amber-500/20 text-amber-800 dark:text-amber-300",
  danger: "bg-danger-bg text-danger-text",
};

const ICON_TONES: Record<StatTone, string> = {
  neutral: "bg-mist text-ink-main",
  accent: "bg-rupi/25 text-ink-main",
  success: "bg-emerald-500/15 text-emerald-700 dark:text-emerald-300",
  warning: "bg-amber-500/20 text-amber-700 dark:text-amber-300",
  danger: "bg-danger-bg text-danger-text",
};

export function DashboardStatCard({
  label,
  value,
  suffix,
  subtitle,
  badge,
  tone = "neutral",
  icon,
  progressPct,
}: Readonly<DashboardStatCardProps>) {
  return (
    <div className="flex flex-col justify-between gap-3 rounded-[20px] border border-line bg-card p-5 transition-colors duration-200 hover:border-ink-soft/30">
      <div className="flex items-start justify-between gap-3">
        <p className="text-[12.5px] font-semibold uppercase tracking-wider text-ink-soft">
          {label}
        </p>
        {icon && (
          <span
            className={`inline-flex size-9 shrink-0 items-center justify-center rounded-[12px] ${ICON_TONES[tone]}`}
            aria-hidden
          >
            {icon}
          </span>
        )}
      </div>

      <div>
        <div className="flex flex-wrap items-baseline gap-1.5">
          <span className="text-[30px] font-extrabold leading-none tracking-tight text-ink-main tabular-nums">
            {value}
          </span>
          {suffix && (
            <span className="text-[15px] font-semibold text-ink-soft tabular-nums">
              {suffix}
            </span>
          )}
        </div>

        {(subtitle || badge) && (
          <div className="mt-2.5 flex flex-wrap items-center gap-2">
            {badge && (
              <span
                className={`inline-flex items-center rounded-full px-2.5 py-0.5 text-[11.5px] font-bold tabular-nums ${BADGE_TONES[tone]}`}
              >
                {badge}
              </span>
            )}
            {subtitle && (
              <span className="text-[13px] text-ink-soft">{subtitle}</span>
            )}
          </div>
        )}
      </div>

      {typeof progressPct === "number" && (
        <div className="h-1.5 w-full overflow-hidden rounded-full bg-mist" aria-hidden>
          <div
            className={`h-full rounded-full transition-all duration-300 ${
              tone === "danger"
                ? "bg-danger-text"
                : tone === "success"
                  ? "bg-emerald-500"
                  : "bg-rupi"
            }`}
            style={{ width: `${Math.max(0, Math.min(100, progressPct))}%` }}
          />
        </div>
      )}
    </div>
  );
}
