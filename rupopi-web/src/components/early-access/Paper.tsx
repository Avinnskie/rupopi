import React from "react";

import { RupiMascot, type RupiMood } from "@/components/landing/RupiMascot";

/** Tepi bawah kertas struk yang bergerigi. */
const TORN =
  "[mask:conic-gradient(from_-45deg_at_bottom,#0000,#000_1deg_89deg,#0000_90deg)_50%/20px_100%]";

/** Garis putus-putus pemisah antarbagian, seperti di struk. */
export const RULE = "border-t-2 border-dashed border-ink-main/15";

/** Selembar struk, dengan Rupi mengintip dari baliknya. */
export function Paper({ mood = "calm", children }: Readonly<{ mood?: RupiMood; children: React.ReactNode }>) {
  return (
    <div className="relative mx-auto w-full max-w-[600px] pt-[88px]">
      <RupiMascot mood={mood} className="absolute right-6 top-0 w-[118px] tab:right-10" aria-hidden />
      <div className={`relative rounded-t-[14px] bg-card px-5 pb-12 pt-7 text-ink-main transition-colors duration-300 tab:px-10 tab:pt-10 ${TORN}`}>{children}</div>
    </div>
  );
}
