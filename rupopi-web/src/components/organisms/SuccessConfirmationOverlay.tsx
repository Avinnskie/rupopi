"use client";

import React, { useEffect } from "react";
import { Check } from "lucide-react";

import { formatRupiah } from "@/lib/formatters";

interface SuccessConfirmationOverlayProps {
  amount: number;
  title: string;
  subtitle: string;
  onDismiss: () => void;
}

export function SuccessConfirmationOverlay({
  amount,
  title,
  subtitle,
  onDismiss,
}: SuccessConfirmationOverlayProps) {
  useEffect(() => {
    const timer = window.setTimeout(onDismiss, 2600);
    return () => window.clearTimeout(timer);
  }, [onDismiss]);

  return (
    <div
      role="status"
      aria-live="polite"
      onClick={onDismiss}
      className="fixed inset-0 z-[100] bg-gradient-to-b from-[#16A34A] via-[#15803D] to-[#0F5132] flex flex-col items-center justify-center p-6 text-center text-white cursor-pointer select-none"
    >
      <div className="animate-pop-in flex flex-col items-center max-w-[340px]">
        <div className="w-20 h-20 rounded-full bg-[#D4F872] text-[#111315] flex items-center justify-center shadow-[0_14px_34px_rgba(0,0,0,0.22)]">
          <Check className="w-10 h-10 stroke-[3]" />
        </div>

        <p className="mt-6 text-xs font-bold uppercase tracking-[0.14em] text-[#D4F872]">
          Berhasil Dicatat
        </p>

        <p className="mt-2 text-[34px] font-extrabold tracking-[-0.03em] tabular-nums-rupopi leading-tight">
          {formatRupiah(amount)}
        </p>

        <h2 className="mt-3 text-lg font-extrabold">{title}</h2>
        <p className="mt-1 text-sm text-white/80 leading-relaxed">{subtitle}</p>

        <span className="mt-8 rounded-full bg-white/15 px-4 py-1.5 text-xs font-semibold text-white/90">
          Ketuk di mana saja untuk tutup
        </span>
      </div>
    </div>
  );
}
