"use client";

import React, { useCallback, useEffect, useState } from "react";

import type { ScannerPrefillDraft } from "@/data";
import { FloatingNavDock, type AppTab } from "@/components/organisms";
import { useFinance } from "@/components/providers";
import { HomeTemplate } from "./HomeTemplate";
import { InsightTemplate } from "./InsightTemplate";
import { PlanningTemplate } from "./PlanningTemplate";
import { ProfileTemplate } from "./ProfileTemplate";
import { ScannerTemplate } from "./ScannerTemplate";
import { WalletsTemplate } from "./WalletsTemplate";

interface NavEntry {
  tab: AppTab;
  insightTab: "stats" | "history" | null;
}

export function AppShellTemplate() {
  const { setScannerDraft } = useFinance();
  const [stack, setStack] = useState<NavEntry[]>([
    { tab: "home", insightTab: null },
  ]);

  const current = stack[stack.length - 1];

  const pushNav = useCallback((next: NavEntry) => {
    setStack((prev) => {
      const top = prev[prev.length - 1];
      if (top.tab === next.tab && top.insightTab === next.insightTab) {
        return prev;
      }
      if (typeof window !== "undefined") {
        window.history.pushState({ rupopiDepth: prev.length }, "");
      }
      return [...prev, next];
    });
    if (typeof window !== "undefined") {
      window.scrollTo({ top: 0, behavior: "instant" as ScrollBehavior });
    }
  }, []);

  const popNav = useCallback(() => {
    setStack((prev) => (prev.length > 1 ? prev.slice(0, -1) : prev));
    if (typeof window !== "undefined") {
      window.scrollTo({ top: 0, behavior: "instant" as ScrollBehavior });
    }
  }, []);

  // Support browser / iOS swipe-back returning cleanly to previous screen
  useEffect(() => {
    const onPopState = () => {
      setStack((prev) => (prev.length > 1 ? prev.slice(0, -1) : prev));
    };
    window.addEventListener("popstate", onPopState);
    return () => window.removeEventListener("popstate", onPopState);
  }, []);

  const handleSelectTab = useCallback(
    (tab: AppTab) => {
      if (tab === "home") {
        pushNav({ tab: "home", insightTab: null });
      } else {
        pushNav({ tab, insightTab: null });
      }
    },
    [pushNav]
  );

  const handleOpenInsight = useCallback(
    (initialTab: "stats" | "history") => {
      pushNav({ tab: "home", insightTab: initialTab });
    },
    [pushNav]
  );

  const handleOpenScannerWithDraft = useCallback(
    (draft: ScannerPrefillDraft) => {
      setScannerDraft(draft);
      pushNav({ tab: "scanner", insightTab: null });
    },
    [pushNav, setScannerDraft]
  );

  const showBottomDock =
    current.tab !== "scanner" && current.insightTab === null;

  return (
    <div className="min-h-[100dvh] rupopi-ambient-bg">
      <div className="mx-auto max-w-[520px] min-h-[100dvh] pt-safe sm:border-x sm:border-[#E7EAE3]/70 sm:bg-[#F5F6F2]/70 sm:shadow-[0_0_60px_rgba(17,19,21,0.04)]">
        {current.insightTab !== null ? (
          <InsightTemplate
            initialTab={current.insightTab}
            onBack={popNav}
          />
        ) : current.tab === "scanner" ? (
          <ScannerTemplate onBack={popNav} />
        ) : current.tab === "planning" ? (
          <PlanningTemplate
            onOpenScannerWithDraft={handleOpenScannerWithDraft}
          />
        ) : current.tab === "wallets" ? (
          <WalletsTemplate />
        ) : current.tab === "profile" ? (
          <ProfileTemplate />
        ) : (
          <HomeTemplate
            onOpenPlanning={() => handleSelectTab("planning")}
            onOpenWallets={() => handleSelectTab("wallets")}
            onOpenInsight={handleOpenInsight}
            onOpenScannerWithDraft={handleOpenScannerWithDraft}
          />
        )}
      </div>

      {showBottomDock && (
        <FloatingNavDock
          activeTab={current.tab}
          onSelectTab={handleSelectTab}
        />
      )}
    </div>
  );
}
