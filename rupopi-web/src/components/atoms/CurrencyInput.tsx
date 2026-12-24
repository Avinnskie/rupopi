"use client";

import React from "react";

import { formatRupiahInputLive } from "@/lib/formatters";

interface CurrencyInputProps {
  label?: string;
  value: string;
  onChange: (formatted: string) => void;
  placeholder?: string;
  allowNegative?: boolean;
  prefixIcon?: React.ReactNode;
  errorText?: string | null;
  className?: string;
}

export function CurrencyInput({
  label,
  value,
  onChange,
  placeholder = "0",
  allowNegative = false,
  prefixIcon,
  errorText,
  className = "",
}: CurrencyInputProps) {
  return (
    <div className={className}>
      {label && (
        <label className="block text-xs font-semibold text-[#7B838F] mb-1.5">
          {label}
        </label>
      )}
      <div
        className={[
          "flex items-center gap-2.5 rounded-2xl bg-[#F1F3EE] px-3.5 py-3 border transition-colors focus-within:border-[#111315] focus-within:bg-white",
          errorText ? "border-[#DC2626]" : "border-transparent",
        ].join(" ")}
      >
        {prefixIcon ? (
          <span className="text-[#7B838F] shrink-0">{prefixIcon}</span>
        ) : (
          <span className="text-xs font-bold text-[#7B838F] shrink-0">Rp</span>
        )}
        <input
          type="text"
          inputMode="numeric"
          value={value}
          onChange={(e) =>
            onChange(formatRupiahInputLive(e.target.value, allowNegative))
          }
          placeholder={placeholder}
          className="w-full bg-transparent text-[15px] font-bold text-[#111315] placeholder:text-[#7B838F]/60 outline-none tabular-nums-rupopi"
        />
      </div>
      {errorText && (
        <p className="mt-1 text-xs font-semibold text-[#DC2626]">{errorText}</p>
      )}
    </div>
  );
}
