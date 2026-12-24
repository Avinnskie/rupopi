"use client";

import React from "react";

import { splitHeroRupiah } from "@/lib/formatters";

interface HeroBalanceTextProps {
  amount: number;
  obscured?: boolean;
  className?: string;
}

export function HeroBalanceText({
  amount,
  obscured = false,
  className = "",
}: HeroBalanceTextProps) {
  if (obscured) {
    return (
      <div
        className={[
          "text-[31px] sm:text-[34px] font-extrabold tracking-[0.08em] text-[#111315] leading-tight tabular-nums-rupopi",
          className,
        ].join(" ")}
      >
        Rp ******
      </div>
    );
  }

  const { major, minor } = splitHeroRupiah(amount);
  return (
    <div
      className={[
        "text-[31px] sm:text-[34px] font-extrabold tracking-[-0.035em] text-[#111315] leading-tight tabular-nums-rupopi truncate",
        className,
      ].join(" ")}
    >
      <span>{major}</span>
      <span className="text-[#7B838F] text-[22px] sm:text-[24px] font-bold">
        {minor}
      </span>
    </div>
  );
}
