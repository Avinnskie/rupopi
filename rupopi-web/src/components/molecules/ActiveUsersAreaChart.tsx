"use client";

import React, { useId, useState } from "react";

export interface DailySeriesPoint {
  dateKey: string;
  label: string;
  activeUsers: number;
}

export interface ActiveUsersAreaChartProps {
  data: readonly DailySeriesPoint[];
  hasData: boolean;
}

export function ActiveUsersAreaChart({
  data,
  hasData,
}: Readonly<ActiveUsersAreaChartProps>) {
  const gradientId = useId();
  const [hoveredIdx, setHoveredIdx] = useState<number | null>(null);

  if (!hasData || data.length === 0) {
    return (
      <div className="flex min-h-[210px] flex-col items-center justify-center rounded-[16px] border border-dashed border-line bg-mist/40 px-5 py-8 text-center">
        <p className="text-[15px] font-semibold text-ink-main">
          Belum ada aktivitas harian masuk
        </p>
        <p className="mt-1 max-w-md text-[13.5px] leading-relaxed text-ink-soft">
          Grafik 14 hari akan terisi otomatis begitu peserta beta menyalakan analitik anonim
          dan mulai mencatat di Android maupun PWA.
        </p>
      </div>
    );
  }

  const width = 640;
  const height = 210;
  const pad = { top: 22, right: 18, bottom: 30, left: 32 };
  const plotW = width - pad.left - pad.right;
  const plotH = height - pad.top - pad.bottom;

  const maxVal = Math.max(4, ...data.map((d) => d.activeUsers));
  const yMax = maxVal <= 5 ? 5 : Math.ceil(maxVal / 5) * 5;
  const yTicks = [0, Math.round(yMax / 2), yMax];

  const stepX = data.length > 1 ? plotW / (data.length - 1) : plotW;
  const points = data.map((d, i) => {
    const x = pad.left + i * stepX;
    const y = pad.top + plotH - (d.activeUsers / yMax) * plotH;
    return { ...d, x, y, i };
  });

  const linePath = points
    .map((p, i) => `${i === 0 ? "M" : "L"} ${p.x.toFixed(1)} ${p.y.toFixed(1)}`)
    .join(" ");

  const areaPath =
    points.length > 0
      ? `${linePath} L ${points[points.length - 1].x.toFixed(1)} ${(pad.top + plotH).toFixed(1)} L ${points[0].x.toFixed(1)} ${(pad.top + plotH).toFixed(1)} Z`
      : "";

  const activePoint =
    hoveredIdx !== null ? points[hoveredIdx] : points[points.length - 1];

  return (
    <div className="flex flex-col gap-3">
      <div className="flex flex-wrap items-center justify-between gap-2 rounded-[14px] bg-mist/60 px-3.5 py-2 text-[13px]">
        <span className="font-semibold text-ink-soft">
          {hoveredIdx !== null ? "Tanggal disorot" : "Hari ini (WIB)"}:{" "}
          <strong className="text-ink-main tabular-nums">{activePoint.dateKey}</strong>
        </span>
        <span className="font-bold text-ink-main tabular-nums">
          {activePoint.activeUsers} user aktif
        </span>
      </div>

      <div className="w-full overflow-x-auto">
        <svg
          viewBox={`0 0 ${width} ${height}`}
          role="img"
          aria-label="Grafik tren user aktif harian 14 hari terakhir"
          className="h-[210px] w-full min-w-[460px] select-none"
          onMouseLeave={() => setHoveredIdx(null)}
        >
          <defs>
            <linearGradient id={gradientId} x1="0" y1="0" x2="0" y2="1">
              <stop offset="0%" stopColor="#ffc546" stopOpacity="0.40" />
              <stop offset="100%" stopColor="#ffc546" stopOpacity="0.02" />
            </linearGradient>
          </defs>

          {/* Gridlines & Y ticks */}
          {yTicks.map((tick) => {
            const y = pad.top + plotH - (tick / yMax) * plotH;
            return (
              <g key={tick}>
                <line
                  x1={pad.left}
                  x2={width - pad.right}
                  y1={y}
                  y2={y}
                  stroke="currentColor"
                  strokeOpacity={tick === 0 ? 0.2 : 0.1}
                  strokeDasharray={tick === 0 ? undefined : "4 4"}
                />
                <text
                  x={pad.left - 8}
                  y={y + 4}
                  textAnchor="end"
                  className="fill-ink-soft text-[10.5px] font-medium"
                >
                  {tick}
                </text>
              </g>
            );
          })}

          {/* Area & Line */}
          <path d={areaPath} fill={`url(#${gradientId})`} />
          <path
            d={linePath}
            fill="none"
            stroke="#ffc546"
            strokeWidth="2.75"
            strokeLinecap="round"
            strokeLinejoin="round"
          />

          {/* Vertical hover guide */}
          {activePoint && (
            <line
              x1={activePoint.x}
              x2={activePoint.x}
              y1={pad.top}
              y2={pad.top + plotH}
              stroke="currentColor"
              strokeOpacity="0.22"
              strokeDasharray="3 3"
            />
          )}

          {/* Data nodes + interactive hit targets */}
          {points.map((p) => {
            const isSelected = activePoint?.i === p.i;
            const showLabel = p.i === 0 || p.i === points.length - 1 || p.i % 2 === 1;
            return (
              <g
                key={p.dateKey}
                className="cursor-pointer"
                onMouseEnter={() => setHoveredIdx(p.i)}
                onClick={() => setHoveredIdx(p.i)}
              >
                <rect
                  x={p.x - stepX / 2}
                  y={pad.top}
                  width={Math.max(24, stepX)}
                  height={plotH + pad.bottom}
                  fill="transparent"
                />
                <circle
                  cx={p.x}
                  cy={p.y}
                  r={isSelected ? 5.5 : 3.2}
                  className={isSelected ? "fill-rupi stroke-ink-main" : "fill-card stroke-rupi"}
                  strokeWidth={isSelected ? 2.5 : 2}
                />
                {showLabel && (
                  <text
                    x={p.x}
                    y={height - 8}
                    textAnchor="middle"
                    className={`text-[10.5px] ${
                      isSelected ? "fill-ink-main font-bold" : "fill-ink-soft font-medium"
                    }`}
                  >
                    {p.label}
                  </text>
                )}
              </g>
            );
          })}
        </svg>
      </div>
    </div>
  );
}
