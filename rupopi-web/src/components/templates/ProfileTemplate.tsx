"use client";

import React, { useEffect, useState } from "react";
import {
  AlertCircle,
  Check,
  CheckCircle2,
  Cloud,
  Download,
  KeyRound,
  LogIn,
  LogOut,
  MailCheck,
  PlusSquare,
  RefreshCw,
  RotateCcw,
  Share,
  ShieldCheck,
  Smartphone,
  Trash2,
  X,
} from "lucide-react";

import {
  AppInput,
  CurrencyInput,
  GlassSurface,
  PillButton,
  StatusBadge,
} from "@/components/atoms";
import { PasswordStrengthMeter } from "@/components/molecules";
import { useAuth, useFinance } from "@/components/providers";
import { usePwaInstall } from "@/hooks/usePwaInstall";
import { formatPlainNumber, parseRupiahInput } from "@/lib/formatters";

export function ProfileTemplate() {
  const {
    profile,
    isSignedInCloud,
    isLoading,
    displayName,
    emailLabel,
    syncStatusLabel,
    isEmailVerified,
    hasPasswordProvider,
    planTier,
    errorMessage,
    infoMessage,
    clearMessages,
    exitGuestToAuth,
    updateProfile,
    sendVerificationEmail,
    refreshEmailVerification,
    changePassword,
    signOut,
    deleteAccount,
  } = useAuth();

  const {
    isSyncing,
    syncNow,
    resetDemoData,
    deleteAllCloudData,
    syncAllowanceCycleDay,
    showToast,
  } = useFinance();

  const pwa = usePwaInstall();

  const [fullName, setFullName] = useState(profile?.fullName ?? displayName);
  const [incomeText, setIncomeText] = useState(
    profile?.monthlyIncomeTarget
      ? formatPlainNumber(profile.monthlyIncomeTarget)
      : ""
  );
  const [cycleDay, setCycleDay] = useState(profile?.allowanceCycleDay ?? 25);

  const [passModalOpen, setPassModalOpen] = useState(false);
  const [curPass, setCurPass] = useState("");
  const [newPass, setNewPass] = useState("");
  const [confirmPass, setConfirmPass] = useState("");

  const [deleteModalOpen, setDeleteModalOpen] = useState(false);
  const [deletePass, setDeletePass] = useState("");

  useEffect(() => {
    if (!profile) return;
    const timer = window.setTimeout(() => {
      setFullName(profile.fullName);
      setIncomeText(
        profile.monthlyIncomeTarget > 0
          ? formatPlainNumber(profile.monthlyIncomeTarget)
          : ""
      );
      setCycleDay(profile.allowanceCycleDay || 1);
    }, 0);
    return () => window.clearTimeout(timer);
  }, [profile]);

  const initialLetter = (displayName.trim()[0] || "R").toUpperCase();

  const handleSaveProfile = async (e: React.FormEvent) => {
    e.preventDefault();
    const ok = await updateProfile({
      fullName: fullName.trim() || displayName,
      monthlyIncomeTarget: parseRupiahInput(incomeText),
      allowanceCycleDay: cycleDay,
    });
    if (ok) {
      syncAllowanceCycleDay(cycleDay);
      showToast("Profil Tersimpan", "Perubahan akun sudah disinkronkan");
    }
  };

  const handleChangePass = async (e: React.FormEvent) => {
    e.preventDefault();
    const ok = await changePassword({
      currentPassword: curPass,
      newPassword: newPass,
      confirmPassword: confirmPass,
    });
    if (ok) {
      setCurPass("");
      setNewPass("");
      setConfirmPass("");
      setPassModalOpen(false);
      showToast("Kata Sandi Diperbarui");
    }
  };

  const handleDeleteAccount = async (e: React.FormEvent) => {
    e.preventDefault();
    const ok = await deleteAccount({
      currentPassword: hasPasswordProvider ? deletePass : undefined,
      onDeleteCloudData: deleteAllCloudData,
    });
    if (ok) {
      setDeleteModalOpen(false);
    }
  };

  return (
    <div className="px-5 pt-4 pb-safe-dock space-y-4">
      <header>
        <h1 className="text-[22px] font-extrabold tracking-[-0.03em] text-[#111315]">
          Profil & Akun
        </h1>
        <p className="text-xs font-medium text-[#7B838F]">
          Keamanan akun cloud, preferensi siklus, dan pemasangan PWA iPhone
        </p>
      </header>

      {errorMessage && (
        <div className="rounded-2xl bg-[#FEF2F2] border border-[#FECACA] px-4 py-3 flex items-start gap-2 text-xs font-semibold text-[#DC2626]">
          <AlertCircle className="w-4 h-4 shrink-0 mt-0.5" />
          <span className="flex-1">{errorMessage}</span>
          <button type="button" onClick={clearMessages} className="cursor-pointer">
            <X className="w-4 h-4" />
          </button>
        </div>
      )}

      {infoMessage && (
        <div className="rounded-2xl bg-[#F0FDF4] border border-[#BBF7D0] px-4 py-3 flex items-start gap-2 text-xs font-semibold text-[#15803D]">
          <CheckCircle2 className="w-4 h-4 shrink-0 mt-0.5" />
          <span className="flex-1">{infoMessage}</span>
          <button type="button" onClick={clearMessages} className="cursor-pointer">
            <X className="w-4 h-4" />
          </button>
        </div>
      )}

      {/* Identity Hero Card */}
      <GlassSurface showMeshGlow className="p-5">
        <div className="flex items-center gap-3.5">
          <div className="w-14 h-14 rounded-full bg-[#111315] text-[#D4F872] flex items-center justify-center text-xl font-extrabold shrink-0 ring-2 ring-[#D4F872]">
            {initialLetter}
          </div>
          <div className="min-w-0 flex-1">
            <div className="flex items-center gap-2 flex-wrap">
              <h2 className="text-base font-extrabold text-[#111315] truncate">
                {displayName}
              </h2>
              <StatusBadge
                label={planTier === "pro" ? "Pro" : "Gratis"}
                tone={planTier === "pro" ? "positive" : "neutral"}
              />
            </div>
            <p className="text-xs font-medium text-[#4B5563] truncate mt-0.5">
              {emailLabel}
            </p>
            <div className="mt-1.5 inline-flex items-center gap-1.5 text-[11px] font-bold text-[#15803D]">
              <Cloud className="w-3.5 h-3.5" />
              <span>{syncStatusLabel}</span>
            </div>
          </div>
        </div>

        {!isSignedInCloud ? (
          <div className="mt-4 grid grid-cols-2 gap-2">
            <PillButton
              label="Masuk Cloud"
              icon={<LogIn className="w-3.5 h-3.5" />}
              variant="lime"
              compact
              expand
              onClick={exitGuestToAuth}
            />
            <PillButton
              label="Reset Demo"
              icon={<RotateCcw className="w-3.5 h-3.5" />}
              variant="light"
              compact
              expand
              onClick={resetDemoData}
            />
          </div>
        ) : (
          <div className="mt-4">
            <PillButton
              label={isSyncing ? "Menyinkronkan..." : "Sinkronkan Cloud Sekarang"}
              icon={<RefreshCw className={`w-3.5 h-3.5 ${isSyncing ? "animate-spin" : ""}`} />}
              variant="light"
              compact
              expand
              disabled={isSyncing}
              onClick={async () => {
                await syncNow();
                showToast("Sinkronisasi Selesai", "Data terbaru dimuat dari Firebase");
              }}
            />
          </div>
        )}
      </GlassSurface>

      {/* Email Verification Prompt */}
      {isSignedInCloud && hasPasswordProvider && !isEmailVerified && (
        <GlassSurface className="p-4 bg-[#FFFBEB] border-[#FDE68A]">
          <div className="flex items-start gap-3">
            <MailCheck className="w-5 h-5 text-[#D97706] shrink-0 mt-0.5" />
            <div className="min-w-0 flex-1">
              <p className="text-xs font-extrabold text-[#111315]">
                Email belum diverifikasi
              </p>
              <p className="mt-0.5 text-xs text-[#4B5563] leading-relaxed">
                Verifikasi alamat email Anda untuk menjaga keamanan akun dan
                pemulihan kata sandi.
              </p>
              <div className="mt-3 flex items-center gap-2">
                <PillButton
                  label="Kirim Ulang"
                  variant="darkSolid"
                  compact
                  isLoading={isLoading}
                  onClick={sendVerificationEmail}
                />
                <PillButton
                  label="Cek Status"
                  variant="light"
                  compact
                  onClick={async () => {
                    const verified = await refreshEmailVerification();
                    showToast(
                      verified ? "Email Terverifikasi" : "Belum Terverifikasi",
                      verified
                        ? "Terima kasih, akun Anda kini terverifikasi"
                        : "Klik tautan di email Anda terlebih dahulu"
                    );
                  }}
                />
              </div>
            </div>
          </div>
        </GlassSurface>
      )}

      {/* Edit Cloud Profile Form */}
      {isSignedInCloud && (
        <GlassSurface className="p-4">
          <h3 className="text-sm font-extrabold text-[#111315] mb-3">
            Preferensi Profil & Siklus
          </h3>
          <form onSubmit={handleSaveProfile} className="space-y-3.5">
            <AppInput
              label="Nama Lengkap"
              value={fullName}
              onChange={(e) => setFullName(e.target.value)}
              required
            />
            <CurrencyInput
              label="Target Pemasukan Bulanan"
              value={incomeText}
              onChange={setIncomeText}
              placeholder="0"
            />
            <div>
              <div className="flex items-center justify-between text-xs font-semibold text-[#7B838F] mb-1.5">
                <span>Tanggal Gajian / Kiriman Rutin</span>
                <span className="font-extrabold text-[#111315]">
                  Tanggal {cycleDay}
                </span>
              </div>
              <input
                type="range"
                min={1}
                max={28}
                value={cycleDay}
                onChange={(e) => setCycleDay(Number(e.target.value))}
                className="w-full accent-[#111315] cursor-pointer"
              />
            </div>
            <PillButton
              type="submit"
              label="Simpan Perubahan"
              icon={<Check className="w-4 h-4" />}
              variant="darkSolid"
              compact
              expand
              isLoading={isLoading}
            />
          </form>
        </GlassSurface>
      )}

      {/* iPhone / iOS PWA Installation Guide Card */}
      <GlassSurface className="p-4 space-y-3">
        <div className="flex items-center gap-2.5">
          <span className="w-9 h-9 rounded-xl bg-[#111315] text-[#D4F872] flex items-center justify-center shrink-0">
            <Smartphone className="w-4 h-4" />
          </span>
          <div>
            <h3 className="text-sm font-extrabold text-[#111315]">
              Aplikasi Web (PWA) di iPhone & Android
            </h3>
            <p className="text-[11px] font-medium text-[#7B838F]">
              {pwa.isStandalone
                ? "Sudah berjalan dalam mode aplikasi layar penuh"
                : "Buka tanpa kabel, tanpa sideload, dan tanpa App Store"}
            </p>
          </div>
        </div>

        <div className="rounded-2xl bg-[#F5F6F2] p-3.5 space-y-2 text-xs text-[#4B5563]">
          <p className="font-bold text-[#111315]">Cara pasang di iPhone (Safari):</p>
          <p className="flex items-center gap-2">
            <span className="w-5 h-5 rounded-full bg-white text-[#111315] font-extrabold text-[11px] inline-flex items-center justify-center shrink-0">
              1
            </span>
            <span>
              Buka tautan Rupopi di <strong>Safari</strong>, lalu ketuk ikon{" "}
              <Share className="w-3.5 h-3.5 inline text-[#1D6FE0] mx-0.5" />{" "}
              <strong>Share</strong> di bagian bawah.
            </span>
          </p>
          <p className="flex items-center gap-2">
            <span className="w-5 h-5 rounded-full bg-white text-[#111315] font-extrabold text-[11px] inline-flex items-center justify-center shrink-0">
              2
            </span>
            <span>
              Gulir ke bawah dan pilih{" "}
              <PlusSquare className="w-3.5 h-3.5 inline text-[#111315] mx-0.5" />{" "}
              <strong>Tambah ke Layar Utama</strong>, lalu ketuk{" "}
              <strong>Tambah</strong>.
            </span>
          </p>
        </div>

        {pwa.canPromptNative && (
          <PillButton
            label="Pasang Aplikasi Sekarang"
            icon={<Download className="w-4 h-4" />}
            variant="lime"
            compact
            expand
            onClick={pwa.promptInstall}
          />
        )}
      </GlassSurface>

      {/* Account Security & Session Controls */}
      {isSignedInCloud && (
        <GlassSurface className="p-4 space-y-2.5">
          <div className="flex items-center gap-2 mb-1">
            <ShieldCheck className="w-4 h-4 text-[#111315]" />
            <h3 className="text-sm font-extrabold text-[#111315]">
              Keamanan & Sesi
            </h3>
          </div>

          {hasPasswordProvider && (
            <PillButton
              label="Ubah Kata Sandi"
              icon={<KeyRound className="w-4 h-4" />}
              variant="light"
              compact
              expand
              onClick={() => setPassModalOpen(true)}
            />
          )}

          <PillButton
            label="Keluar dari Akun"
            icon={<LogOut className="w-4 h-4" />}
            variant="light"
            compact
            expand
            onClick={signOut}
          />

          <PillButton
            label="Hapus Akun Permanen"
            icon={<Trash2 className="w-4 h-4" />}
            variant="danger"
            compact
            expand
            onClick={() => setDeleteModalOpen(true)}
          />
        </GlassSurface>
      )}

      {/* Change Password Modal */}
      {passModalOpen && (
        <div
          className="fixed inset-0 z-50 bg-black/45 backdrop-blur-[2px] flex items-end sm:items-center justify-center"
          onClick={() => setPassModalOpen(false)}
        >
          <form
            onSubmit={handleChangePass}
            onClick={(e) => e.stopPropagation()}
            className="animate-slide-up w-full max-w-[440px] rounded-t-[28px] sm:rounded-[28px] bg-white p-5 pb-safe shadow-2xl space-y-3.5"
          >
            <div className="flex items-center justify-between">
              <h3 className="text-base font-extrabold text-[#111315]">
                Ubah Kata Sandi
              </h3>
              <button
                type="button"
                onClick={() => setPassModalOpen(false)}
                className="w-8 h-8 rounded-full bg-[#F1F3EE] flex items-center justify-center text-[#4B5563] cursor-pointer"
              >
                <X className="w-4 h-4" />
              </button>
            </div>
            <AppInput
              label="Kata Sandi Saat Ini"
              type="password"
              value={curPass}
              onChange={(e) => setCurPass(e.target.value)}
              required
            />
            <div>
              <AppInput
                label="Kata Sandi Baru"
                type="password"
                value={newPass}
                onChange={(e) => setNewPass(e.target.value)}
                required
              />
              <PasswordStrengthMeter password={newPass} />
            </div>
            <AppInput
              label="Konfirmasi Kata Sandi Baru"
              type="password"
              value={confirmPass}
              onChange={(e) => setConfirmPass(e.target.value)}
              required
            />
            <div className="pb-2">
              <PillButton
                type="submit"
                label="Simpan Kata Sandi"
                variant="lime"
                expand
                isLoading={isLoading}
              />
            </div>
          </form>
        </div>
      )}

      {/* Delete Account Confirmation Modal */}
      {deleteModalOpen && (
        <div
          className="fixed inset-0 z-50 bg-black/45 backdrop-blur-[2px] flex items-end sm:items-center justify-center"
          onClick={() => setDeleteModalOpen(false)}
        >
          <form
            onSubmit={handleDeleteAccount}
            onClick={(e) => e.stopPropagation()}
            className="animate-slide-up w-full max-w-[440px] rounded-t-[28px] sm:rounded-[28px] bg-white p-5 pb-safe shadow-2xl space-y-4"
          >
            <div className="flex items-center justify-between">
              <h3 className="text-base font-extrabold text-[#DC2626]">
                Hapus Akun Permanen?
              </h3>
              <button
                type="button"
                onClick={() => setDeleteModalOpen(false)}
                className="w-8 h-8 rounded-full bg-[#F1F3EE] flex items-center justify-center text-[#4B5563] cursor-pointer"
              >
                <X className="w-4 h-4" />
              </button>
            </div>
            <p className="text-xs text-[#4B5563] leading-relaxed">
              Seluruh data dompet, transaksi, tabungan, budget, tagihan, dan
              akun cloud Anda akan dihapus permanen dan tidak bisa dikembalikan.
            </p>
            {hasPasswordProvider && (
              <AppInput
                label="Konfirmasi Kata Sandi Anda"
                type="password"
                value={deletePass}
                onChange={(e) => setDeletePass(e.target.value)}
                required
              />
            )}
            <div className="pb-2 grid grid-cols-2 gap-2.5">
              <PillButton
                label="Batal"
                variant="light"
                compact
                expand
                onClick={() => setDeleteModalOpen(false)}
              />
              <PillButton
                type="submit"
                label="Hapus Permanen"
                variant="danger"
                compact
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
