"use client";

import React, { useState } from "react";
import { useRouter } from "next/navigation";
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
    <main className="relative flex min-h-svh flex-col items-center justify-center gap-6 px-gutter py-16 text-center">
      <div className="absolute right-gutter top-[max(16px,env(safe-area-inset-top,0px))]">
        <ThemeToggle variant="surface" />
      </div>
      <RupiMascot mood={config ? "calm" : "shy"} className="w-[140px]" />
      <div className="flex max-w-[26rem] flex-col gap-3">
        <h1 className={`${HEADING} text-[clamp(2.1rem,7vw,3rem)]`}>Rupopi Control Center</h1>
        <p className="text-[17px] leading-relaxed text-ink-soft">
          {config
            ? "Khusus pengelola. Masuk dengan akun Google yang sudah didaftarkan."
            : missingHint || "Penyimpanan Early Access belum disiapkan di server ini."}
        </p>
      </div>
      {config && (
        <button
          type="button"
          onClick={start}
          aria-disabled={isBusy}
          className={`${BUTTON} cursor-pointer bg-ink-fill text-white`}
        >
          {isBusy ? "Memeriksa..." : config.emulator ? "Masuk sebagai admin percobaan" : "Masuk dengan Google"}
        </button>
      )}
      {problem && (
        <p role="alert" className="max-w-[26rem] text-[16px] font-semibold text-danger-text">
          {problem}
        </p>
      )}
    </main>
  );
}
