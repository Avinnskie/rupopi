"use client";

import React from "react";
import { CheckCircle2 } from "lucide-react";

interface ToastBannerProps {
  title: string;
  subtitle?: string;
}

export function ToastBanner({ title, subtitle }: ToastBannerProps) {
  return (
    <div className="fixed top-4 left-1/2 -translate-x-1/2 z-[90] pt-safe pointer-events-none px-4 w-full max-w-[420px]">
      <div className="animate-pop-in flex items-center gap-3 rounded-2xl bg-[#111315] text-white px-4 py-3 shadow-xl border border-white/10">
        <CheckCircle2 className="w-5 h-5 text-[#D4F872] shrink-0" />
        <div className="min-w-0 flex-1">
          <p className="text-xs font-extrabold truncate">{title}</p>
          {subtitle && (
            <p className="text-[11px] text-white/70 truncate">{subtitle}</p>
          )}
        </div>
      </div>
    </div>
  );
}
