"use client";

import React from "react";
import { Loader2 } from "lucide-react";

import { ToastBanner } from "@/components/atoms";
import { SuccessConfirmationOverlay } from "@/components/organisms";
import { useAuth, useFinance } from "@/components/providers";
import { AppShellTemplate } from "./AppShellTemplate";
import { AuthTemplate } from "./AuthTemplate";
import { OnboardingTemplate } from "./OnboardingTemplate";

export function AppEntryTemplate() {
  const { isInitializing, shouldShowAuthGate, needsOnboarding } = useAuth();
  const { isLoading, toast, successOverlay, dismissSuccessOverlay } =
    useFinance();

  const content = isInitializing ? (
    <div className="min-h-[100dvh] rupopi-ambient-bg flex flex-col items-center justify-center p-6 text-center">
      <div className="w-16 h-16 rounded-[22px] bg-[#111315] text-[#D4F872] flex items-center justify-center shadow-lg">
        <span className="text-2xl font-extrabold tracking-[-0.04em]">Rp</span>
      </div>
      <div className="mt-5 inline-flex items-center gap-2 text-xs font-bold text-[#4B5563]">
        <Loader2 className="w-4 h-4 animate-spin text-[#111315]" />
        <span>Memuat ruang Rupopi...</span>
      </div>
    </div>
  ) : shouldShowAuthGate ? (
    <AuthTemplate />
  ) : needsOnboarding ? (
    <OnboardingTemplate />
  ) : isLoading ? (
    <div className="min-h-[100dvh] rupopi-ambient-bg flex flex-col items-center justify-center p-6 text-center">
      <div className="w-14 h-14 rounded-2xl bg-[#111315] text-[#D4F872] flex items-center justify-center">
        <span className="text-xl font-extrabold">Rp</span>
      </div>
      <p className="mt-4 text-xs font-bold text-[#4B5563]">
        Menyinkronkan data keuangan Anda...
      </p>
    </div>
  ) : (
    <AppShellTemplate />
  );

  return (
    <>
      {content}
      {toast && <ToastBanner title={toast.title} subtitle={toast.subtitle} />}
      {successOverlay && (
        <SuccessConfirmationOverlay
          amount={successOverlay.amount}
          title={successOverlay.title}
          subtitle={successOverlay.subtitle}
          onDismiss={dismissSuccessOverlay}
        />
      )}
    </>
  );
}
