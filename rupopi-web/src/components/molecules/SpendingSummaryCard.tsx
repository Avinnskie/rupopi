"use client";

import React from "react";
import { ChevronRight, CircleDot } from "lucide-react";

import { CategoryIcon, GlassSurface } from "@/components/atoms";
import { formatRupiah } from "@/lib/formatters";

interface SpendingSummaryCardProps {
  monthlyExpense: number;
  topCategoryIds: string[];
  onClick: () => void;
}

export function SpendingSummaryCard({
  monthlyExpense,
  topCategoryIds,
  onClick,
}: SpendingSummaryCardProps) {
  return (
    <GlassSurface
      onClick={onClick}
      className="px-4 py-3.5 flex items-center gap-3.5"
    >
      <div className="w-11 h-11 rounded-2xl bg-[#FAE2D4] text-[#D97706] flex items-center justify-center shrink-0">
        <CircleDot className="w-5 h-5" />
      </div>
      <div className="min-w-0 flex-1">
        <p className="text-xs font-medium text-[#7B838F]">
          Pengeluaran bulan ini
        </p>
        <p className="text-[17px] font-extrabold text-[#111315] tracking-[-0.02em] tabular-nums-rupopi truncate">
          {formatRupiah(monthlyExpense)}
        </p>
      </div>
      <div className="flex items-center -space-x-2 shrink-0">
        {topCategoryIds.slice(0, 2).map((cid) => (
          <div key={cid} className="rounded-xl ring-2 ring-white">
            <CategoryIcon categoryId={cid} size="sm" />
          </div>
        ))}
      </div>
      <ChevronRight className="w-4 h-4 text-[#7B838F] shrink-0" />
    </GlassSurface>
  );
}
