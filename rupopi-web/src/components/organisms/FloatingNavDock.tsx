"use client";

import React from "react";
import { Home, PiggyBank, ScanLine, User, Wallet } from "lucide-react";

export type AppTab = "home" | "planning" | "scanner" | "wallets" | "profile";

interface FloatingNavDockProps {
  activeTab: AppTab;
  onSelectTab: (tab: AppTab) => void;
}

const LEFT_ITEMS: { id: AppTab; label: string; icon: React.ComponentType<{ className?: string }> }[] = [
  { id: "home", label: "Beranda", icon: Home },
  { id: "planning", label: "Rencana", icon: PiggyBank },
];

const RIGHT_ITEMS: { id: AppTab; label: string; icon: React.ComponentType<{ className?: string }> }[] = [
  { id: "wallets", label: "Dompet", icon: Wallet },
  { id: "profile", label: "Profil", icon: User },
];

export function FloatingNavDock({
  activeTab,
  onSelectTab,
}: FloatingNavDockProps) {
  const renderNavBtn = (item: {
    id: AppTab;
    label: string;
    icon: React.ComponentType<{ className?: string }>;
  }) => {
    const Icon = item.icon;
    const isActive = activeTab === item.id;
    return (
      <button
        key={item.id}
        type="button"
        onClick={() => onSelectTab(item.id)}
        aria-current={isActive ? "page" : undefined}
        className={[
          "flex flex-col items-center justify-center gap-0.5 rounded-full px-3 py-1.5 min-w-[60px] transition-all cursor-pointer active:scale-95",
          isActive
            ? "bg-[#D4F872] text-[#111315]"
            : "text-[#7B838F] hover:text-[#111315]",
        ].join(" ")}
      >
        <Icon className="w-[18px] h-[18px]" />
        <span className="text-[10.5px] font-bold leading-tight">
          {item.label}
        </span>
      </button>
    );
  };

  return (
    <nav
      aria-label="Navigasi utama Rupopi"
      className="fixed bottom-0 inset-x-0 z-40 pointer-events-none px-4 pb-safe"
    >
      <div className="mx-auto max-w-[430px] mb-3 pointer-events-auto">
        <div className="flex items-center justify-between rounded-full bg-white/95 backdrop-blur-xl border border-[#E7EAE3] px-2.5 py-2 shadow-[0_14px_38px_rgba(17,19,21,0.12)]">
          <div className="flex items-center gap-1">
            {LEFT_ITEMS.map(renderNavBtn)}
          </div>

          <button
            type="button"
            onClick={() => onSelectTab("scanner")}
            aria-label="Scan AI Struk"
            className="w-[50px] h-[50px] -my-1 rounded-full bg-[#111315] text-[#D4F872] flex items-center justify-center shadow-[0_8px_20px_rgba(17,19,21,0.28)] hover:bg-[#1f2327] transition-transform active:scale-90 cursor-pointer shrink-0"
          >
            <ScanLine className="w-[22px] h-[22px]" />
          </button>

          <div className="flex items-center gap-1">
            {RIGHT_ITEMS.map(renderNavBtn)}
          </div>
        </div>
      </div>
    </nav>
  );
}
