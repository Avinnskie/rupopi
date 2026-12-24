"use client";

import React from "react";

interface AppInputProps extends React.InputHTMLAttributes<HTMLInputElement> {
  label?: string;
  prefixIcon?: React.ReactNode;
  suffix?: React.ReactNode;
  errorText?: string | null;
}

export function AppInput({
  label,
  prefixIcon,
  suffix,
  errorText,
  className = "",
  ...rest
}: AppInputProps) {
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
        {prefixIcon && (
          <span className="text-[#7B838F] shrink-0">{prefixIcon}</span>
        )}
        <input
          className="w-full bg-transparent text-[14.5px] font-semibold text-[#111315] placeholder:text-[#7B838F]/60 outline-none"
          {...rest}
        />
        {suffix && <span className="shrink-0">{suffix}</span>}
      </div>
      {errorText && (
        <p className="mt-1 text-xs font-semibold text-[#DC2626]">{errorText}</p>
      )}
    </div>
  );
}
