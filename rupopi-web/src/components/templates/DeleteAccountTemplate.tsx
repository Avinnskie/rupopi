"use client";

import React, { useState } from "react";
import Link from "next/link";

import { ThemeToggle } from "@/components/atoms";
import { RupiMascot } from "@/components/landing/RupiMascot";
import { BUTTON, HEADING } from "@/components/landing/styles";
import { ApiError, post } from "@/lib/early-access/client";

export function DeleteAccountTemplate() {
  const [email, setEmail] = useState("");
  const [reason, setReason] = useState("");
  const [website, setWebsite] = useState("");
  const [isBusy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [requestId, setRequestId] = useState("");

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (isBusy) return;
    setBusy(true);
    setError("");
    try {
      const res = await post<{ requestId: string }>("/api/account/delete-request/", {
        email,
        reason,
        website,
      });
      setRequestId(res.requestId);
    } catch (err) {
      setError((err as ApiError).message);
    } finally {
      setBusy(false);
    }
  };

  return (
    <main className="mx-auto flex min-h-svh max-w-[680px] flex-col gap-8 px-gutter pb-24 pt-[max(24px,env(safe-area-inset-top,0px))] text-ink-main">
      <header className="flex items-center justify-between gap-4">
        <Link href="/" className={`${HEADING} inline-flex items-center gap-2.5 text-[22px]`}>
          <RupiMascot className="w-[36px]" />
          Rupopi
        </Link>
        <ThemeToggle variant="surface" />
      </header>

      <div>
        <h1 className={`${HEADING} text-[clamp(2.1rem,6vw,3.2rem)]`}>Hapus Akun &amp; Data Rupopi</h1>
        <p className="mt-4 text-[17px] leading-relaxed text-ink-soft">
          Kamu dapat menghapus akun beserta seluruh catatan keuanganmu (dompet, transaksi, budget, tabungan, tagihan,
          titipan, dan profil) secara permanen melalui dua cara berikut.
        </p>
      </div>

      <section className="rounded-[24px] bg-card p-6">
        <h2 className="text-[19px] font-bold">Cara 1: Langsung di dalam aplikasi (otomatis)</h2>
        <ol className="mt-3 list-decimal space-y-1.5 pl-5 text-[16px] leading-relaxed text-ink-soft">
          <li>Buka Rupopi di Android atau PWA (app.rupopi.com).</li>
          <li>Masuk ke tab <strong className="text-ink-main">Profil → Hapus Akun</strong>.</li>
          <li>Konfirmasi identitasmu (kata sandi / login ulang Google), lalu seluruh data cloud dan akun langsung dihapus.</li>
        </ol>
      </section>

      <section className="rounded-[24px] bg-card p-6">
        <h2 className="text-[19px] font-bold">Cara 2: Ajukan penghapusan lewat web</h2>
        <p className="mt-2 text-[15px] leading-relaxed text-ink-soft">
          Gunakan formulir ini jika aplikasi sudah dicopot atau akses closed beta-mu sudah dicabut. Tim kami akan
          memverifikasi kepemilikan email dan menghapus akun serta data cloud-mu maksimal dalam 7 hari kerja.
        </p>

        {requestId ? (
          <div className="mt-5 rounded-[18px] bg-tint-mint p-5 text-[15px] leading-relaxed text-ink-main">
            <strong>Permintaan diterima (ID: {requestId}).</strong>
            <p className="mt-1.5 text-ink-soft">
              Kami akan memproses penghapusan akun yang terhubung dengan email tersebut dan mengonfirmasi setelah
              selesai.
            </p>
          </div>
        ) : (
          <form onSubmit={submit} className="mt-5 flex flex-col gap-4">
            {error && (
              <p role="alert" className="rounded-[14px] bg-danger-bg px-4 py-3 text-[15px] font-semibold">
                {error}
              </p>
            )}
            <label className="flex flex-col gap-1.5 text-[15px] font-semibold">
              Email akun Rupopi
              <input
                type="email"
                required
                value={email}
                onChange={(e) => setEmail(e.target.value)}
                placeholder="nama@email.com"
                className="min-h-12 rounded-[14px] bg-mist px-4 text-[16px] font-medium"
              />
            </label>
            <label className="flex flex-col gap-1.5 text-[15px] font-semibold">
              Catatan tambahan (opsional, jangan tulis nominal atau nomor rekening)
              <textarea
                rows={3}
                maxLength={300}
                value={reason}
                onChange={(e) => setReason(e.target.value)}
                placeholder="Contoh: Aplikasi sudah dihapus dari HP"
                className="rounded-[14px] bg-mist p-3.5 text-[15px] font-medium"
              />
            </label>
            <input
              type="text"
              tabIndex={-1}
              autoComplete="off"
              aria-hidden
              value={website}
              onChange={(e) => setWebsite(e.target.value)}
              className="hidden"
            />
            <button type="submit" disabled={isBusy} className={`${BUTTON} bg-ink-fill text-white`}>
              {isBusy ? "Mengirim..." : "Ajukan Penghapusan Permanen"}
            </button>
          </form>
        )}
      </section>

      <div className="flex flex-wrap gap-4 text-[15px] font-semibold">
        <Link href="/privasi/" className="underline underline-offset-4">
          Baca Kebijakan Privasi
        </Link>
        <Link href="/" className="underline underline-offset-4">
          Kembali ke Halaman Utama
        </Link>
      </div>
    </main>
  );
}
