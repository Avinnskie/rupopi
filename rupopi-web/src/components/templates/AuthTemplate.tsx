"use client";

import React, { useState } from "react";
import {
  AlertCircle,
  CheckCircle2,
  Eye,
  EyeOff,
  Lock,
  Mail,
  Sparkles,
  User,
  X,
} from "lucide-react";

import { AppInput, GlassSurface, PillButton } from "@/components/atoms";
import { PasswordStrengthMeter } from "@/components/molecules";
import { useAuth } from "@/components/providers";

export function AuthTemplate() {
  const {
    isLoading,
    errorMessage,
    infoMessage,
    clearMessages,
    signInWithGoogle,
    signInWithEmail,
    signUpWithEmail,
    sendPasswordReset,
    continueAsGuest,
  } = useAuth();

  const [mode, setMode] = useState<"login" | "signup">("login");
  const [fullName, setFullName] = useState("");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [confirmPassword, setConfirmPassword] = useState("");
  const [showPass, setShowPass] = useState(false);

  const [forgotOpen, setForgotOpen] = useState(false);
  const [resetEmail, setResetEmail] = useState("");

  const switchMode = (next: "login" | "signup") => {
    clearMessages();
    setMode(next);
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (mode === "login") {
      await signInWithEmail(email, password);
    } else {
      await signUpWithEmail(fullName, email, password, confirmPassword);
    }
  };

  const handleResetSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    const ok = await sendPasswordReset(resetEmail || email);
    if (ok) setForgotOpen(false);
  };

  return (
    <div className="min-h-[100dvh] rupopi-ambient-bg flex flex-col justify-center px-5 py-8 pt-safe pb-safe">
      <div className="w-full max-w-[420px] mx-auto space-y-5">
        {/* Brand Header */}
        <div className="text-center">
          <div className="w-16 h-16 mx-auto rounded-[22px] bg-[#111315] text-[#D4F872] flex items-center justify-center shadow-[0_14px_30px_rgba(17,19,21,0.18)]">
            <span className="text-2xl font-extrabold tracking-[-0.04em]">
              Rp
            </span>
          </div>
          <h1 className="mt-4 text-[26px] font-extrabold tracking-[-0.03em] text-[#111315]">
            Rupopi
          </h1>
          <p className="mt-1 text-xs font-medium text-[#4B5563] max-w-[300px] mx-auto leading-relaxed">
            Catat pengeluaran dengan AI Scan Struk, pantau Sisa Aman, dan
            sinkronisasi otomatis di semua perangkat.
          </p>
        </div>

        <GlassSurface showMeshGlow className="p-5 space-y-4">
          {/* Login / Sign Up Switcher */}
          <div className="grid grid-cols-2 gap-1 rounded-full bg-[#F1F3EE] p-1">
            <button
              type="button"
              onClick={() => switchMode("login")}
              className={[
                "rounded-full py-2 text-xs font-extrabold transition-all cursor-pointer",
                mode === "login"
                  ? "bg-[#111315] text-white shadow-sm"
                  : "text-[#4B5563]",
              ].join(" ")}
            >
              Masuk
            </button>
            <button
              type="button"
              onClick={() => switchMode("signup")}
              className={[
                "rounded-full py-2 text-xs font-extrabold transition-all cursor-pointer",
                mode === "signup"
                  ? "bg-[#111315] text-white shadow-sm"
                  : "text-[#4B5563]",
              ].join(" ")}
            >
              Buat Akun
            </button>
          </div>

          {errorMessage && (
            <div className="rounded-2xl bg-[#FEF2F2] border border-[#FECACA] px-3.5 py-2.5 flex items-start gap-2 text-xs font-semibold text-[#DC2626]">
              <AlertCircle className="w-4 h-4 shrink-0 mt-0.5" />
              <span>{errorMessage}</span>
            </div>
          )}

          {infoMessage && (
            <div className="rounded-2xl bg-[#F0FDF4] border border-[#BBF7D0] px-3.5 py-2.5 flex items-start gap-2 text-xs font-semibold text-[#15803D]">
              <CheckCircle2 className="w-4 h-4 shrink-0 mt-0.5" />
              <span>{infoMessage}</span>
            </div>
          )}

          {/* Google OAuth CTA */}
          <button
            type="button"
            disabled={isLoading}
            onClick={signInWithGoogle}
            className="w-full rounded-full bg-white border border-[#E7EAE3] hover:bg-[#F8F9F6] px-4 py-3 flex items-center justify-center gap-2.5 text-sm font-bold text-[#111315] transition-all active:scale-[0.98] disabled:opacity-50 cursor-pointer"
          >
            <svg className="w-4 h-4" viewBox="0 0 24 24" aria-hidden="true">
              <path
                fill="#4285F4"
                d="M23.49 12.27c0-.79-.07-1.54-.2-2.27H12v4.3h6.45a5.52 5.52 0 0 1-2.4 3.62v3h3.88c2.27-2.09 3.56-5.17 3.56-8.65z"
              />
              <path
                fill="#34A853"
                d="M12 24c3.24 0 5.95-1.07 7.93-2.91l-3.88-3c-1.07.72-2.44 1.15-4.05 1.15-3.11 0-5.75-2.1-6.69-4.93H1.3v3.1A12 12 0 0 0 12 24z"
              />
              <path
                fill="#FBBC05"
                d="M5.31 14.31A7.21 7.21 0 0 1 4.94 12c0-.8.14-1.58.37-2.31v-3.1H1.3A12 12 0 0 0 0 12c0 1.94.46 3.77 1.3 5.41l4.01-3.1z"
              />
              <path
                fill="#EA4335"
                d="M12 4.76c1.76 0 3.34.61 4.58 1.8l3.44-3.44C17.95 1.19 15.24 0 12 0A12 12 0 0 0 1.3 6.59l4.01 3.1C6.25 6.86 8.89 4.76 12 4.76z"
              />
            </svg>
            <span>Lanjutkan dengan Google</span>
          </button>

          <div className="flex items-center gap-3 text-[11px] font-semibold text-[#7B838F]">
            <div className="h-px flex-1 bg-[#E7EAE3]" />
            <span>atau email</span>
            <div className="h-px flex-1 bg-[#E7EAE3]" />
          </div>

          <form onSubmit={handleSubmit} className="space-y-3">
            {mode === "signup" && (
              <AppInput
                label="Nama Lengkap"
                prefixIcon={<User className="w-4 h-4" />}
                value={fullName}
                onChange={(e) => setFullName(e.target.value)}
                placeholder="Nama panggilan atau lengkap"
                autoComplete="name"
                required
              />
            )}

            <AppInput
              label="Alamat Email"
              type="email"
              prefixIcon={<Mail className="w-4 h-4" />}
              value={email}
              onChange={(e) => setEmail(e.target.value)}
              placeholder="nama@email.com"
              autoComplete="email"
              required
            />

            <div>
              <AppInput
                label="Kata Sandi"
                type={showPass ? "text" : "password"}
                prefixIcon={<Lock className="w-4 h-4" />}
                suffix={
                  <button
                    type="button"
                    onClick={() => setShowPass((v) => !v)}
                    aria-label={showPass ? "Sembunyikan sandi" : "Lihat sandi"}
                    className="text-[#7B838F] hover:text-[#111315] cursor-pointer"
                  >
                    {showPass ? (
                      <EyeOff className="w-4 h-4" />
                    ) : (
                      <Eye className="w-4 h-4" />
                    )}
                  </button>
                }
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                placeholder={
                  mode === "signup" ? "Minimal 8 karakter" : "Masukkan kata sandi"
                }
                autoComplete={
                  mode === "signup" ? "new-password" : "current-password"
                }
                required
              />
              {mode === "signup" && (
                <PasswordStrengthMeter password={password} />
              )}
            </div>

            {mode === "signup" && (
              <AppInput
                label="Konfirmasi Kata Sandi"
                type={showPass ? "text" : "password"}
                prefixIcon={<Lock className="w-4 h-4" />}
                value={confirmPassword}
                onChange={(e) => setConfirmPassword(e.target.value)}
                placeholder="Ulangi kata sandi"
                autoComplete="new-password"
                required
              />
            )}

            {mode === "login" && (
              <div className="text-right">
                <button
                  type="button"
                  onClick={() => {
                    setResetEmail(email);
                    setForgotOpen(true);
                  }}
                  className="text-xs font-bold text-[#4B5563] hover:text-[#111315] cursor-pointer"
                >
                  Lupa kata sandi?
                </button>
              </div>
            )}

            <div className="pt-1">
              <PillButton
                type="submit"
                label={mode === "login" ? "Masuk ke Rupopi" : "Daftar & Mulai"}
                variant="lime"
                expand
                isLoading={isLoading}
              />
            </div>
          </form>
        </GlassSurface>

        {/* Guest Offline Demo Option */}
        <div className="text-center space-y-2">
          <button
            type="button"
            onClick={continueAsGuest}
            className="inline-flex items-center gap-1.5 rounded-full bg-white/85 border border-[#E7EAE3] px-4 py-2 text-xs font-bold text-[#4B5563] hover:text-[#111315] cursor-pointer"
          >
            <Sparkles className="w-3.5 h-3.5 text-[#15803D]" />
            Coba Mode Tamu (Data Demo Lokal)
          </button>
          <p className="text-[11px] font-medium text-[#7B838F]">
            Sinkron otomatis dengan aplikasi mobile Rupopi lewat Firebase Cloud.
          </p>
        </div>
      </div>

      {/* Forgot Password Modal */}
      {forgotOpen && (
        <div
          className="fixed inset-0 z-50 bg-black/45 backdrop-blur-[2px] flex items-end sm:items-center justify-center"
          onClick={() => setForgotOpen(false)}
        >
          <form
            onSubmit={handleResetSubmit}
            onClick={(e) => e.stopPropagation()}
            className="animate-slide-up w-full max-w-[420px] rounded-t-[28px] sm:rounded-[28px] bg-white p-5 pb-safe shadow-2xl space-y-4"
          >
            <div className="flex items-center justify-between">
              <h2 className="text-base font-extrabold text-[#111315]">
                Reset Kata Sandi
              </h2>
              <button
                type="button"
                onClick={() => setForgotOpen(false)}
                className="w-8 h-8 rounded-full bg-[#F1F3EE] flex items-center justify-center text-[#4B5563] cursor-pointer"
              >
                <X className="w-4 h-4" />
              </button>
            </div>
            <p className="text-xs text-[#4B5563] leading-relaxed">
              Masukkan email akun Rupopi Anda. Kami akan mengirimkan tautan
              untuk mengatur ulang kata sandi.
            </p>
            <AppInput
              label="Email Akun"
              type="email"
              value={resetEmail}
              onChange={(e) => setResetEmail(e.target.value)}
              placeholder="nama@email.com"
              required
            />
            <div className="pb-2">
              <PillButton
                type="submit"
                label="Kirim Tautan Reset"
                variant="darkSolid"
                expand
                isLoading={isLoading}
              />
            </div>
          </form>
        </div>
      )}
    </div>
  );
}
