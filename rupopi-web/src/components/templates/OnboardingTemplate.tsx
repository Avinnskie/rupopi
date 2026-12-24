"use client";

import React, { useState } from "react";
import { ArrowRight, CalendarDays, Sparkles, User } from "lucide-react";

import { AppInput, CurrencyInput, GlassSurface, PillButton } from "@/components/atoms";
import { useAuth, useFinance } from "@/components/providers";
import { parseRupiahInput } from "@/lib/formatters";

export function OnboardingTemplate() {
  const { profile, user, isLoading, completeOnboarding, skipOnboarding } =
    useAuth();
  const { setInitialMainBalance, syncAllowanceCycleDay } = useFinance();

  const [fullName, setFullName] = useState(
    profile?.fullName || user?.displayName || ""
  );
  const [incomeText, setIncomeText] = useState("");
  const [balanceText, setBalanceText] = useState("");
  const [cycleDay, setCycleDay] = useState(profile?.allowanceCycleDay ?? 25);

  const handleFinish = async (e: React.FormEvent) => {
    e.preventDefault();
    const ok = await completeOnboarding({
      fullName: fullName.trim() || "Pengguna Rupopi",
      monthlyIncomeTarget: parseRupiahInput(incomeText),
      allowanceCycleDay: cycleDay,
    });
    if (ok) {
      syncAllowanceCycleDay(cycleDay);
      const initBal = parseRupiahInput(balanceText);
      if (initBal > 0) {
        await setInitialMainBalance(initBal);
      }
    }
  };

  return (
    <div className="min-h-[100dvh] rupopi-ambient-bg flex flex-col justify-center px-5 py-8 pt-safe pb-safe">
      <div className="w-full max-w-[440px] mx-auto space-y-5">
        <div className="text-center">
          <div className="w-14 h-14 mx-auto rounded-2xl bg-[#D4F872] text-[#111315] flex items-center justify-center shadow-sm">
            <Sparkles className="w-7 h-7" />
          </div>
          <h1 className="mt-4 text-[24px] font-extrabold tracking-[-0.03em] text-[#111315]">
            Atur Ruang Rupopi Kamu
          </h1>
          <p className="mt-1 text-xs font-medium text-[#4B5563]">
            Satu langkah singkat agar hitungan Sisa Aman langsung akurat.
          </p>
        </div>

        <GlassSurface showMeshGlow className="p-5">
          <form onSubmit={handleFinish} className="space-y-4">
            <AppInput
              label="Nama Panggilan"
              prefixIcon={<User className="w-4 h-4" />}
              value={fullName}
              onChange={(e) => setFullName(e.target.value)}
              placeholder="Contoh: Avin"
              required
            />

            <CurrencyInput
              label="Target Pemasukan / Kiriman Bulanan (opsional)"
              value={incomeText}
              onChange={setIncomeText}
              placeholder="5.000.000"
            />

            <CurrencyInput
              label="Saldo Awal Dompet Utama (opsional)"
              value={balanceText}
              onChange={setBalanceText}
              placeholder="0"
            />

            <div>
              <label className="flex items-center justify-between text-xs font-semibold text-[#7B838F] mb-1.5">
                <span className="inline-flex items-center gap-1.5">
                  <CalendarDays className="w-3.5 h-3.5" /> Tanggal Gajian / Kiriman Rutin
                </span>
                <span className="font-extrabold text-[#111315]">
                  Setiap tanggal {cycleDay}
                </span>
              </label>
              <input
                type="range"
                min={1}
                max={28}
                value={cycleDay}
                onChange={(e) => setCycleDay(Number(e.target.value))}
                className="w-full accent-[#111315] cursor-pointer"
              />
            </div>

            <div className="pt-2 space-y-2.5">
              <PillButton
                type="submit"
                label="Mulai Pakai Rupopi"
                icon={<ArrowRight className="w-4 h-4" />}
                variant="lime"
                expand
                isLoading={isLoading}
              />
              <button
                type="button"
                onClick={skipOnboarding}
                className="w-full py-2 text-xs font-bold text-[#7B838F] hover:text-[#111315] cursor-pointer"
              >
                Lewati untuk sekarang
              </button>
            </div>
          </form>
        </GlassSurface>
      </div>
    </div>
  );
}
