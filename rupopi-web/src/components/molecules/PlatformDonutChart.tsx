"use client";

import React from "react";

export interface DonutSlice {
  key: string;
  label: string;
  value: number;
  color: string;
}

export interface PlatformDonutChartProps {
  slices: readonly DonutSlice[];
  centerLabel: string;
  emptyText?: string;
}

export function PlatformDonutChart({
  slices,
  centerLabel,
  emptyText = "Belum ada data distribusi platform.",
}: Readonly<PlatformDonutChartProps>) {
  const nonZero = slices.filter((s) => s.value > 0);
  const total = nonZero.reduce((sum, s) => sum + s.value, 0);

  if (total === 0) {
    return (
      <div className="flex min-h-[180px] flex-col items-center justify-center rounded-[16px] border border-dashed border-line bg-mist/40 px-4 py-6 text-center">
        <p className="text-[13.5px] text-ink-soft">{emptyText}</p>
      </div>
    );
  }

  const radius = 52;
  const stroke = 16;
  const circumference = 2 * Math.PI * radius;
  const segments = nonZero.reduce<
    (DonutSlice & { dash: number; offset: number; pct: number })[]
  >((acc, slice) => {
    const prevSum = acc.reduce((sum, item) => sum + item.value, 0);
    const ratio = slice.value / total;
    const dash = ratio * circumference;
    const offset = -(prevSum / total) * circumference;
    acc.push({
      ...slice,
      dash,
      offset,
      pct: Math.round(ratio * 100),
    });
    return acc;
  }, []);

  return (
    <div className="flex flex-col items-center gap-5 sm:flex-row sm:items-center">
      <div className="relative shrink-0">
        <svg
          width="140"
          height="140"
          viewBox="0 0 140 140"
          role="img"
          aria-label={`Distribusi ${centerLabel}: total ${total}`}
          className="-rotate-90"
        >
          <circle
            cx="70"
            cy="70"
            r={radius}
            fill="none"
            stroke="currentColor"
            strokeOpacity="0.1"
            strokeWidth={stroke}
          />
          {segments.map((seg) => (
            <circle
              key={seg.key}
              cx="70"
              cy="70"
              r={radius}
              fill="none"
              stroke={seg.color}
              strokeWidth={stroke}
              strokeDasharray={`${Math.max(0, seg.dash - 2)} ${circumference}`}
              strokeDashoffset={seg.offset}
              strokeLinecap="butt"
            />
          ))}
        </svg>
        <div className="pointer-events-none absolute inset-0 flex flex-col items-center justify-center text-center">
          <span className="text-[24px] font-extrabold leading-none text-ink-main tabular-nums">
            {total}
          </span>
          <span className="mt-1 text-[11px] font-semibold uppercase tracking-wide text-ink-soft">
            {centerLabel}
          </span>
        </div>
      </div>

      <ul className="flex w-full flex-1 flex-col gap-2.5">
        {segments.map((seg) => (
          <li
            key={seg.key}
            className="flex items-center justify-between gap-3 rounded-[12px] bg-mist/60 px-3 py-2 text-[13.5px]"
          >
            <span className="flex min-w-0 items-center gap-2 font-semibold text-ink-main">
              <span
                className="size-2.5 shrink-0 rounded-full"
                style={{ backgroundColor: seg.color }}
                aria-hidden
              />
              <span className="truncate">{seg.label}</span>
            </span>
            <span className="shrink-0 font-bold text-ink-main tabular-nums">
              {seg.value}{" "}
              <span className="font-medium text-ink-soft">({seg.pct}%)</span>
            </span>
          </li>
        ))}
      </ul>
    </div>
  );
}
