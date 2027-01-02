"use client";

import React, { useState } from "react";
import { useRouter } from "next/navigation";
import { Lock } from "lucide-react";
import { deleteApp, initializeApp } from "firebase/app";
import {
  connectAuthEmulator,
  GoogleAuthProvider,
  inMemoryPersistence,
  initializeAuth,
  browserPopupRedirectResolver,
  signInWithCredential,
  signInWithPopup,
} from "firebase/auth";

import { ThemeToggle } from "@/components/atoms";
import { RupiMascot } from "@/components/landing/RupiMascot";
import { BUTTON, HEADING } from "@/components/landing/styles";
import { ApiError, post } from "@/lib/early-access/client";
import type { WebConfig } from "@/server/early-access/config";

/** Browser hanya meminjam token Google sebentar, sesinya disimpan server di cookie. */
async function signIn({ emulator, ...config }: WebConfig): Promise<void> {
  const app = initializeApp(config, `control-center-${Date.now()}`);
  try {
    const auth = initializeAuth(app, {
      persistence: inMemoryPersistence,
      popupRedirectResolver: browserPopupRedirectResolver,
    });
    if (emulator) connectAuthEmulator(auth, emulator.url, { disableWarnings: true });
    const { user } = emulator
      ? await signInWithCredential(
          auth,
          GoogleAuthProvider.credential(JSON.stringify({ sub: "admin", email: emulator.email, email_verified: true }))
        )
      : await signInWithPopup(auth, new GoogleAuthProvider());
    await post("/api/cica/session/", { idToken: await user.getIdToken() });
  } finally {
    await deleteApp(app);
  }
}

export function SignIn({
  config,
  missingHint,
}: Readonly<{ config: WebConfig | null; missingHint?: string }>) {
  const router = useRouter();
  const [problem, setProblem] = useState("");
  const [isBusy, setBusy] = useState(false);

  const start = async () => {
    if (!config || isBusy) return;
    setBusy(true);
    setProblem("");
    try {
      await signIn(config);
      router.refresh();
    } catch (e) {
      const isCancelled = String((e as { code?: string }).code).includes("popup-closed");
      setProblem(e instanceof ApiError ? e.message : isCancelled ? "" : "Tidak bisa masuk lewat Google. Coba lagi.");
      setBusy(false);
    }
  };

  return (
    <main className="relative flex min-h-svh flex-col items-center justify-center px-gutter py-16">
      <div className="absolute right-gutter top-[max(16px,env(safe-area-inset-top,0px))]">
        <ThemeToggle variant="surface" />
      </div>
      <div className="flex w-full max-w-[440px] flex-col items-center gap-6 rounded-[28px] border border-line bg-card px-7 py-10 text-center shadow-sm">
        <span className="inline-flex items-center gap-1.5 rounded-full bg-mist px-3 py-1 text-[12px] font-bold uppercase tracking-wider text-ink-soft">
          <Lock className="size-3.5" aria-hidden />
          Khusus Pengelola
        </span>
        <RupiMascot mood={config ? "calm" : "shy"} className="w-[120px]" />
        <div className="flex flex-col gap-2">
          <h1 className={`${HEADING} text-[clamp(1.85rem,5vw,2.35rem)]`}>
            Rupopi Control Center
          </h1>
          <p className="text-[15.5px] leading-relaxed text-ink-soft">
            {config
              ? "Masuk dengan akun Google admin yang sudah didaftarkan untuk memantau analitik, beta, dan feature flag."
              : missingHint || "Penyimpanan Early Access belum disiapkan di server ini."}
          </p>
        </div>
        {config && (
          <button
            type="button"
            onClick={start}
            aria-disabled={isBusy}
            className={`${BUTTON} w-full cursor-pointer bg-ink-fill text-white transition-opacity disabled:opacity-50`}
          >
            {isBusy
              ? "Memeriksa sesi..."
              : config.emulator
                ? "Masuk sebagai admin percobaan"
                : "Masuk dengan Google"}
          </button>
        )}
        {problem && (
          <p
            role="alert"
            className="w-full rounded-[14px] bg-danger-bg px-4 py-3 text-[14px] font-semibold text-danger-text"
          >
            {problem}
          </p>
        )}
      </div>
    </main>
  );
}
