"use client";

import React from "react";

import { evaluatePasswordStrength } from "@/lib/authValidators";

interface PasswordStrengthMeterProps {
  password: string;
}

const SCORE_COLORS: Record<number, string> = {
  0: "#E7EAE3",
  1: "#DC2626",
  2: "#D97706",
  3: "#15803D",
  4: "#0F766E",
};

export function PasswordStrengthMeter({ password }: PasswordStrengthMeterProps) {
  const result = evaluatePasswordStrength(password);
  const color = SCORE_COLORS[result.score] ?? "#E7EAE3";

  return (
    <div className="mt-2">
      <div className="grid grid-cols-4 gap-1.5">
        {[1, 2, 3, 4].map((seg) => (
          <div
            key={seg}
            className="h-1.5 rounded-full transition-colors duration-200"
            style={{
              backgroundColor: result.score >= seg ? color : "#E7EAE3",
            }}
          />
        ))}
      </div>
      <div className="mt-1.5 flex items-center justify-between gap-2 text-[11px]">
        <span className="font-bold" style={{ color: result.score === 0 ? "#7B838F" : color }}>
          {result.label}
        </span>
        <span className="font-medium text-[#7B838F] truncate">{result.hint}</span>
      </div>
    </div>
  );
}
