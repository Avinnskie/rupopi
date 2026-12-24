"use client";

import React from "react";

import { GlassSurface } from "@/components/atoms";

interface MetricPillCardProps {
  label: string;
  value: string;
  subtitle?: string;
  accentColor?: string;
  icon?: React.ReactNode;
  className?: string;
}

export function MetricPillCard({
  label,
  value,
  subtitle,
  accentColor = "#111315",
  icon,
  className = "",
}: MetricPillCardProps) {
  return (
    <GlassSurface className={`p-4 ${className}`}>
      <div className="flex items-center justify-between gap-2">
        <span className="text-[11.5px] font-semibold text-[#7B838F] truncate">
          {label}
        </span>
        {icon && (
          <span
            className="w-7 h-7 rounded-xl flex items-center justify-center shrink-0"
            style={{ backgroundColor: `${accentColor}16`, color: accentColor }}
          >
            {icon}
          </span>
        )}
      </div>
      <p
        className="mt-2 text-[17px] font-extrabold tracking-[-0.02em] tabular-nums-rupopi truncate"
        style={{ color: accentColor }}
      >
        {value}
      </p>
      {subtitle && (
        <p className="mt-0.5 text-[11px] font-medium text-[#7B838F] truncate">
          {subtitle}
        </p>
      )}
    </GlassSurface>
  );
}
