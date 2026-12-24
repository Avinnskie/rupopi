"use client";

import React from "react";

interface CircleActionButtonProps {
  icon: React.ReactNode;
  label: string;
  highlighted?: boolean;
  onClick: () => void;
}

export function CircleActionButton({
  icon,
  label,
  highlighted = false,
  onClick,
}: CircleActionButtonProps) {
  return (
    <button
      type="button"
      onClick={onClick}
      className="flex flex-col items-center gap-1.5 group cursor-pointer active:scale-95 transition-transform"
    >
      <div
        className={[
          "w-[52px] h-[52px] rounded-full flex items-center justify-center border transition-all",
          highlighted
            ? "bg-[#D4F872] border-transparent text-[#111315] shadow-[0_8px_20px_rgba(127,166,27,0.24)]"
            : "bg-white border-[#E7EAE3] text-[#111315] shadow-[0_4px_14px_rgba(17,19,21,0.04)] group-hover:bg-[#F8F9F6]",
        ].join(" ")}
      >
        {icon}
      </div>
      <span className="text-[11.5px] font-semibold text-[#111315] leading-tight">
        {label}
      </span>
    </button>
  );
}
