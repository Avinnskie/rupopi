"use client";

import React, { useState } from "react";

import { ApiError, post } from "@/lib/early-access/client";
import {
  COHORTS,
  COMMITMENTS,
  FEATURES,
  FREQUENCIES,
  INTERVIEWS,
  labelOf,
  METHODS,
  OBSTACLES,
  PLATFORMS,
  SEATED,
  STATUSES,
  TRANSITIONS,
  type Cohort,
  type Status,
} from "@/lib/early-access/options";
import type { AdminRegistration, AuditEntry, Quota } from "@/lib/early-access/types";

const BUTTON = "min-h-12 cursor-pointer rounded-full px-5 text-[16px] font-semibold";
const PRIMARY = `${BUTTON} bg-ink-fill text-white`;
const SECONDARY = `${BUTTON} bg-mist text-ink-main`;

const date = (ms: number) =>
  new Date(ms).toLocaleString("id-ID", { day: "numeric", month: "short", year: "numeric", hour: "2-digit", minute: "2-digit" });

const ACTIONS: Record<AuditEntry["action"], string> = {
  register: "Mendaftar",
  duplicate: "Email yang sama didaftarkan lagi, diabaikan",
  status: "Status diubah",
  cohort: "Pindah batch",
  verification: "Tautan verifikasi dibuat",
  verify: "Email dipastikan pemiliknya",
  invite: "Kode undangan dibuat",
  redeem: "Undangan ditukarkan & akun diaktifkan",
  device_register: "Perangkat aktif didaftarkan/diganti",
  device_reset: "Ikatan perangkat direset admin",
  entitlement_sync: "Akses beta disinkronkan",
  delete_request: "Permintaan hapus akun dicatat",
  release: "Kursi dibebaskan",
  erase: "Data dihapus",
  quota: "Kuota diubah",
};
const ACTORS: Record<string, string> = { form: "formulir", participant: "peserta", retention: "masa simpan" };

const verificationMessage = (nickname: string, link: string) => `Halo${nickname ? ` ${nickname}` : ""},

Ini dari Rupopi. Kamu terpilih untuk ikut uji coba Early Access selama 14 hari.

Sebelum undangannya dikirim, pastikan dulu email ini milikmu lewat tautan berikut. Berlaku 7 hari dan hanya bisa dipakai sekali:
${link}

Kalau bukan kamu yang mendaftar, buka tautan yang sama lalu pilih "Bukan aku". Datanya langsung dihapus.

Rupopi tidak pernah meminta kata sandi, PIN, atau nomor rekening.`;

const inviteCodeMessage = (nickname: string, platform: string, code: string) => `Halo${nickname ? ` ${nickname}` : ""},

Emailmu sudah terverifikasi! Berikut kode undangan beta Rupopi sekali pakai (berlaku 7 hari):
${code}

Cara mulai:
${platform === "iphone" ? "1. Buka https://app.rupopi.com di Safari iPhone lalu Tambah ke Layar Utama.\n2. Masuk dengan email yang sama, lalu masukkan kode undangan di atas." : "1. Pasang aplikasi beta Rupopi di Android (atau buka https://app.rupopi.com).\n2. Masuk dengan email yang sama, lalu masukkan kode undangan di atas."}

Kode ini terikat ke alamat emailmu dan hanya berlaku untuk 1 perangkat aktif.`;

type Confirming = { label: string; question: string; body: Record<string, unknown> };

interface DetailProps {
  registration: AdminRegistration;
  quota: Quota;
  onChange: (id: string, registration: AdminRegistration | null, quota: Quota) => void;
}

export function RegistrationDetail({ registration: r, quota, onChange }: Readonly<DetailProps>) {
  const [cohort, setCohort] = useState<Cohort>(
    r.cohort ?? COHORTS.find((c) => quota.used[c.value] < quota.capacity[c.value])?.value ?? COHORTS[0].value
  );
  const [confirming, setConfirming] = useState<Confirming | null>(null);
  const [link, setLink] = useState("");
  const [inviteCode, setInviteCode] = useState("");
  const [isCopied, setCopied] = useState(false);
  const [isInviteCopied, setInviteCopied] = useState(false);
  const [history, setHistory] = useState<AuditEntry[] | null>(null);
  const [problem, setProblem] = useState("");
  const [isBusy, setBusy] = useState(false);

  const url = `/api/admin/registrations/${r.id}/`;
  const next = TRANSITIONS[r.status];
  const isStuckSeat = r.holdsSeat && !SEATED.includes(r.status);

  const send = async (body: Record<string, unknown>) => {
    if (isBusy) return;
    setBusy(true);
    setProblem("");
    setConfirming(null);
    try {
      const result = await post<{
        registration: AdminRegistration | null;
        quota: Quota;
        verifyToken?: string;
        inviteToken?: string;
      }>(url, body);
      if (result.verifyToken) {
        setLink(`${window.location.origin}/early-access/verifikasi/#${result.verifyToken}`);
        setCopied(false);
      }
      if (result.inviteToken) {
        setInviteCode(result.inviteToken);
        setInviteCopied(false);
      }
      onChange(r.id, result.registration, result.quota);
    } catch (e) {
      setProblem((e as ApiError).message);
    } finally {
      setBusy(false);
    }
  };
  const move = (to: Status, extra = {}) => send({ type: "status", from: r.status, to, ...extra });
  const askMove = (to: Status, label: string, question: string) =>
    setConfirming({ label, question, body: { type: "status", from: r.status, to } });

  const loadHistory = async () => {
    try {
      setHistory((await post<{ history: AuditEntry[] }>(url, { type: "history" })).history);
    } catch (e) {
      setProblem((e as ApiError).message);
    }
  };

  const copy = async () => {
    await navigator.clipboard.writeText(verificationMessage(r.nickname, link));
    setCopied(true);
  };

  const copyInvite = async () => {
    await navigator.clipboard.writeText(inviteCodeMessage(r.nickname, r.answers?.platform ?? "android", inviteCode));
    setInviteCopied(true);
  };

  const a = r.answers;
  const facts: [string, string][] = a
    ? [
        ["HP", labelOf(PLATFORMS, a.platform)],
        ["Mencatat pakai", labelOf(METHODS, a.method)],
        ["Dalam seminggu", labelOf(FREQUENCIES, a.frequency)],
        ["Hambatan", a.obstacles.map((o) => labelOf(OBSTACLES, o)).join(", ")],
        ["Ingin mencoba", a.features.map((f) => labelOf(FEATURES, f)).join(", ")],
        ["Uji coba 14 hari", labelOf(COMMITMENTS, a.commitment)],
        ["Wawancara", a.interview ? labelOf(INTERVIEWS, a.interview) : "Tidak dijawab"],
        ["Email", r.isVerified ? "Sudah dipastikan" : "Belum dipastikan"],
        ["Akun & perangkat", r.activatedUid ? (r.hasActiveDevice ? "Terhubung (1 perangkat aktif)" : "Terhubung (belum terikat perangkat)") : "Belum aktivasi"],
        ["Mendaftar", date(r.createdAt)],
        ["Dihapus otomatis", r.purgeAfter ? date(r.purgeAfter) : "-"],
      ]
    : [];

  return (
    <div className="grid gap-8 px-5 pb-7 pt-2 desk:grid-cols-2 desk:gap-12 desk:px-7">
      {a ? (
        <dl className="flex flex-col gap-2.5 text-[16px]">
          {facts.map(([name, value]) => (
            <div key={name} className="grid grid-cols-[9rem_1fr] gap-3">
              <dt className="text-ink-soft">{name}</dt>
              <dd className="font-semibold">{value}</dd>
            </div>
          ))}
        </dl>
      ) : (
        <p className="text-[16px] leading-relaxed text-ink-soft">
          Orangnya sudah menghapus datanya, tetapi ia pernah diundang. Pastikan aksesnya di aplikasi Android (Google
          Play) atau PWA iPhone (app.rupopi.com) sudah dicabut sebelum membebaskan kursinya.
        </p>
      )}

      <div className="flex flex-col gap-4">
        {problem && (
          <p role="alert" className="rounded-[16px] bg-danger-bg px-4 py-3 text-[15px] font-semibold text-ink-main">
            {problem}
          </p>
        )}

        {confirming ? (
          <div className="flex flex-col gap-3">
            <p className="text-[16px] font-semibold leading-relaxed">{confirming.question}</p>
            <div className="flex flex-wrap gap-2">
              <button type="button" autoFocus onClick={() => send(confirming.body)} className={PRIMARY}>
                {confirming.label}
              </button>
              <button type="button" onClick={() => setConfirming(null)} className={SECONDARY}>
                Tidak jadi
              </button>
            </div>
          </div>
        ) : (
          <>
            {!r.isErased && (next.includes("approved") || r.holdsSeat) && !isStuckSeat && (
              <fieldset className="flex flex-wrap items-center gap-2">
                <legend className="mb-2 text-[15px] font-semibold text-ink-soft">Batch</legend>
                {COHORTS.map((c) => (
                  <button
                    key={c.value}
                    type="button"
                    aria-pressed={cohort === c.value}
                    onClick={() => {
                      setCohort(c.value);
                      if (r.holdsSeat && c.value !== r.cohort) void send({ type: "cohort", cohort: c.value });
                    }}
                    className={`${BUTTON} ${(r.holdsSeat ? r.cohort : cohort) === c.value ? "bg-rupi text-night" : "bg-mist text-ink-main"}`}
                  >
                    {c.label}
                  </button>
                ))}
              </fieldset>
            )}

            <div className="flex flex-wrap gap-2">
              {next.includes("approved") && (
                <button type="button" aria-disabled={isBusy} onClick={() => move("approved", { cohort })} className={PRIMARY}>
                  Setujui ke {labelOf(COHORTS, cohort)}
                </button>
              )}
              {r.status === "approved" && !r.isVerified && (
                <button type="button" aria-disabled={isBusy} onClick={() => send({ type: "verification" })} className={PRIMARY}>
                  {r.isLinkPending || link ? "Buat tautan verifikasi baru" : "Buat tautan verifikasi"}
                </button>
              )}
              {r.status === "approved" && r.isVerified && (
                <button type="button" aria-disabled={isBusy} onClick={() => move("invited")} className={PRIMARY}>
                  Undang &amp; buat kode sekali pakai
                </button>
              )}
              {r.status === "invited" && (
                <button type="button" aria-disabled={isBusy} onClick={() => send({ type: "invite" })} className={SECONDARY}>
                  {r.hasInvitePending || inviteCode ? "Buat kode undangan baru" : "Terbitkan kode undangan"}
                </button>
              )}
              {next.includes("activated") && (
                <button type="button" aria-disabled={isBusy} onClick={() => move("activated")} className={PRIMARY}>
                  {r.status === "suspended" ? "Pulihkan akses" : "Tandai sudah aktif"}
                </button>
              )}
              {r.status === "activated" && r.hasActiveDevice && (
                <button
                  type="button"
                  onClick={() =>
                    setConfirming({
                      label: "Reset perangkat",
                      question: "Lepas ikatan perangkat lama peserta ini agar bisa masuk dari HP baru?",
                      body: { type: "reset_device" },
                    })
                  }
                  className={SECONDARY}
                >
                  Reset perangkat
                </button>
              )}
              {next.includes("suspended") && (
                <button
                  type="button"
                  onClick={() =>
                    askMove(
                      "suspended",
                      "Tangguhkan",
                      "Tangguhkan sementara akses beta peserta ini? Kursinya tetap disimpan agar bisa dipulihkan nanti."
                    )
                  }
                  className={SECONDARY}
                >
                  Tangguhkan
                </button>
              )}
              {isStuckSeat && (
                <button
                  type="button"
                  onClick={() =>
                    setConfirming({
                      label: "Bebaskan kursi",
                      question: "Pastikan undangan dan akunnya di aplikasi sudah dicabut. Kursinya lalu bisa dipakai orang lain.",
                      body: { type: "release" },
                    })
                  }
                  className={PRIMARY}
                >
                  Bebaskan kursi
                </button>
              )}
              {next.includes("waitlisted") && !isStuckSeat && (
                <button type="button" aria-disabled={isBusy} onClick={() => move("waitlisted")} className={SECONDARY}>
                  {r.status === "pending_review" ? "Masukkan ke waitlist" : "Kembalikan ke waitlist"}
                </button>
              )}
              {next.includes("rejected") && (
                <button
                  type="button"
                  onClick={() => askMove("rejected", "Tolak", "Tolak pendaftaran ini? Datanya terhapus otomatis setelah 30 hari.")}
                  className={SECONDARY}
                >
                  Tolak
                </button>
              )}
              {next.includes("revoked") && (
                <button
                  type="button"
                  onClick={() =>
                    askMove(
                      "revoked",
                      "Cabut akses",
                      "Cabut akses beta peserta ini? Jika jembatan Firebase keuangan aktif, aksesnya di Firestore langsung diblokir."
                    )
                  }
                  className={SECONDARY}
                >
                  Cabut akses
                </button>
              )}
              {next.includes("withdrawn") && (
                <button
                  type="button"
                  onClick={() => askMove("withdrawn", "Catat mundur", "Catat bahwa peserta ini mengundurkan diri?")}
                  className={SECONDARY}
                >
                  Catat mundur
                </button>
              )}
              {!r.isErased && (
                <button
                  type="button"
                  onClick={() =>
                    setConfirming({
                      label: "Hapus data",
                      question: "Hapus email, nama, dan semua jawabannya sekarang? Ini tidak bisa dibatalkan.",
                      body: { type: "erase" },
                    })
                  }
                  className={SECONDARY}
                >
                  Hapus data
                </button>
              )}
            </div>
          </>
        )}

        {r.status === "approved" && !r.isVerified && (
          <p className="text-[15px] leading-relaxed text-ink-soft">
            {r.isLinkPending
              ? "Menunggu peserta memastikan emailnya. Setelah itu undangannya baru bisa dikirim."
              : "Undangan baru bisa dikirim setelah peserta memastikan emailnya."}
          </p>
        )}

        {link && r.status === "approved" && (
          <div className="flex flex-col gap-3 rounded-[20px] bg-mist p-4">
            <p className="text-[15px] font-semibold">Kirim pesan ini ke {r.email}. Tautannya hanya muncul sekali.</p>
            <textarea
              readOnly
              rows={8}
              value={verificationMessage(r.nickname, link)}
              aria-label="Pesan verifikasi"
              className="w-full resize-y rounded-[14px] bg-card p-3.5 text-[15px] leading-relaxed text-ink-main focus:outline-3 focus:outline-ink-main"
            />
            <div className="flex flex-wrap gap-2">
              <a
                href={`mailto:${encodeURIComponent(r.email)}?subject=${encodeURIComponent("Kamu terpilih untuk Early Access Rupopi")}&body=${encodeURIComponent(verificationMessage(r.nickname, link))}`}
                className={`${PRIMARY} inline-flex items-center`}
              >
                Tulis email
              </a>
              <button type="button" onClick={copy} className={`${BUTTON} bg-card text-ink-main`}>
                {isCopied ? "Tersalin" : "Salin pesan"}
              </button>
            </div>
          </div>
        )}

        {inviteCode && r.status === "invited" && (
          <div className="flex flex-col gap-3 rounded-[20px] bg-mist p-4">
            <p className="text-[15px] font-semibold">
              Kode undangan sekali pakai untuk {r.email} (berlaku 7 hari, hanya tampil sekali):
            </p>
            <textarea
              readOnly
              rows={8}
              value={inviteCodeMessage(r.nickname, r.answers?.platform ?? "android", inviteCode)}
              aria-label="Pesan kode undangan"
              className="w-full resize-y rounded-[14px] bg-card p-3.5 text-[15px] leading-relaxed text-ink-main focus:outline-3 focus:outline-ink-main"
            />
            <div className="flex flex-wrap gap-2">
              <a
                href={`mailto:${encodeURIComponent(r.email)}?subject=${encodeURIComponent("Kode Undangan Beta Rupopi")}&body=${encodeURIComponent(inviteCodeMessage(r.nickname, r.answers?.platform ?? "android", inviteCode))}`}
                className={`${PRIMARY} inline-flex items-center`}
              >
                Kirim kode via email
              </a>
              <button type="button" onClick={copyInvite} className={`${BUTTON} bg-card text-ink-main`}>
                {isInviteCopied ? "Tersalin" : "Salin pesan undangan"}
              </button>
            </div>
          </div>
        )}

        {history ? (
          <ol className="flex flex-col gap-2 text-[15px]">
            {history.map((h) => (
              <li key={h.id}>
                <span className="font-semibold">{ACTIONS[h.action]}</span>
                {h.action === "status" && h.to && ` ke ${labelOf(STATUSES, h.to)}`}
                <span className="block text-ink-soft">
                  {date(h.at)}, oleh {ACTORS[h.actor] ?? "admin"}
                </span>
              </li>
            ))}
          </ol>
        ) : (
          <button
            type="button"
            onClick={loadHistory}
            className="min-h-11 cursor-pointer self-start text-[15px] font-semibold underline decoration-2 underline-offset-[5px]"
          >
            Lihat riwayat
          </button>
        )}
      </div>
    </div>
  );
}
