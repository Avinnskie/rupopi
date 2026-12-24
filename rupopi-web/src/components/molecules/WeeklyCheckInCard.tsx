"use client";

import React from "react";
import { Sparkles, TrendingUp } from "lucide-react";

import { GlassSurface, PillButton } from "@/components/atoms";
import type { WeeklyCheckInInsight } from "@/lib/financePlannerEngine";
import { formatCompactRupiah } from "@/lib/formatters";

interface WeeklyCheckInCardProps {
  insight: WeeklyCheckInInsight;
  onMarkOneTime: () => void;
  onAdoptPlan: () => void;
}

export function WeeklyCheckInCard({
  insight,
  onMarkOneTime,
  onAdoptPlan,
}: WeeklyCheckInCardProps) {
  return (
    <GlassSurface className="p-4">
      <div className="flex items-start gap-3">
        <div
          className={[
            "w-9 h-9 rounded-xl flex items-center justify-center shrink-0",
            insight.isOverspend
              ? "bg-[#FAE2D4] text-[#D97706]"
              : "bg-[#D8F5E5] text-[#15803D]",
          ].join(" ")}
        >
          {insight.isOverspend ? (
            <TrendingUp className="w-4 h-4" />
          ) : (
            <Sparkles className="w-4 h-4" />
          )}
        </div>
        <div className="min-w-0 flex-1">
          <p className="text-[11px] font-bold uppercase tracking-wider text-[#7B838F]">
            Check-in Mingguan
          </p>
          <p className="mt-0.5 text-[13.5px] font-extrabold text-[#111315] leading-snug">
            {insight.headline}
          </p>
          <p className="mt-1 text-xs text-[#4B5563] leading-relaxed">
            {insight.detail}
          </p>
        </div>
      </div>

      <div className="mt-3 grid grid-cols-2 gap-2">
        <PillButton
          label="Sekali Saja"
          variant="light"
          compact
          expand
          onClick={onMarkOneTime}
        />
        <PillButton
          label={`Atur ${formatCompactRupiah(insight.suggestedNextMonthlyBudget)}`}
          variant="darkSolid"
          compact
          expand
          onClick={onAdoptPlan}
        />
      </div>
    </GlassSurface>
  );
}
