"use client";

import React, { useState } from "react";

import { ApiError, post } from "@/lib/early-access/client";
import type { AdminRegistration, Quota } from "@/lib/early-access/types";
import type {
  DeletionRequestRow,
  ResearchItemStatus,
  ResearchItemType,
  ResearchSeverity,
  UxResearchItem,
} from "@/server/early-access/research";
import type { BetaTargets, TelemetryDashboardData } from "@/server/early-access/telemetry";

export interface ControlCenterInsightsProps {
  tab: "overview" | "retention" | "reliability";
  registrations: AdminRegistration[];
  quota: Quota;
  telemetry: TelemetryDashboardData;
  initialResearch: UxResearchItem[];
  deletionRequests: DeletionRequestRow[];
  financeBridgeReady: boolean;
}

const fmtDate = (ms: number) =>
  new Date(ms).toLocaleString("id-ID", {
    day: "numeric",
    month: "short",
    hour: "2-digit",
    minute: "2-digit",
  });

const pct = (n: number, d: number): string => (d > 0 ? `${Math.round((n / d) * 100)}%` : "N/A");

const CARD = "rounded-[24px] bg-card p-5 tab:p-6";
const LABEL = "text-[13px] font-semibold uppercase tracking-wide text-ink-soft";

export function ControlCenterInsights({
  tab,
  registrations,
  quota,
  telemetry,
  initialResearch,
  deletionRequests,
  financeBridgeReady,
}: Readonly<ControlCenterInsightsProps>) {
  const [targets, setTargets] = useState<BetaTargets>(telemetry.targets);
  const [savingTargets, setSavingTargets] = useState(false);
  const [targetNotice, setTargetNotice] = useState("");

  const [research, setResearch] = useState<UxResearchItem[]>(initialResearch);
  const [participantRef, setParticipantRef] = useState("");
  const [type, setType] = useState<ResearchItemType>("feedback");
  const [severity, setSeverity] = useState<ResearchSeverity>("medium");
  const [feature, setFeature] = useState("receipt");
  const [summary, setSummary] = useState("");
  const [notes, setNotes] = useState("");
  const [researchBusy, setResearchBusy] = useState(false);
  const [researchNotice, setResearchNotice] = useState("");
  const [deletions, setDeletions] = useState<DeletionRequestRow[]>(deletionRequests);
  const [deletingReqId, setDeletingReqId] = useState<string | null>(null);
  const [deletionNotice, setDeletionNotice] = useState("");

  async function handleCompleteDeletion(id: string) {
    setDeletingReqId(id);
    setDeletionNotice("");
    try {
      const verifiedEmail = window.prompt("Konfirmasi kepemilikan lewat email dulu. Masukkan alamat lengkap yang sudah diverifikasi.");
      if (!verifiedEmail) return;
      await post(`/api/admin/deletion-requests/${id}/`, { verifiedEmail });
      setDeletions((prev) => prev.map((r) => (r.id === id ? { ...r, emailHint: "", reason: "", status: "completed" } : r)));
      setDeletionNotice("Permintaan hapus akun telah diproses & data dibersihkan.");
    } catch (err) {
      setDeletionNotice(err instanceof ApiError ? err.message : "Gagal memproses penghapusan.");
    } finally {
      setDeletingReqId(null);
    }
  }

  const totalRegistered = registrations.length;
  const approvedOrBeyond = registrations.filter((r) =>
    ["approved", "invited", "activated", "suspended"].includes(r.status)
  ).length;
  const invitedOrBeyond = registrations.filter((r) =>
    ["invited", "activated", "suspended"].includes(r.status)
  ).length;
  const activatedCount = registrations.filter((r) => r.status === "activated").length;
  const usedSeats = quota.used["batch-1"] + quota.used["batch-2"];
  const remainingSeats = Math.max(0, quota.total - usedSeats);

  const funnelSteps = [
    { label: "Daftar Early Access", count: totalRegistered, base: totalRegistered },
    { label: "Disetujui (Approved+)", count: approvedOrBeyond, base: totalRegistered },
    { label: "Diundang (Invited+)", count: invitedOrBeyond, base: approvedOrBeyond },
    { label: "Akun Diaktifkan", count: activatedCount, base: invitedOrBeyond },
    {
      label: "Onboarding Selesai",
      count: telemetry.funnelCounts.onboardingCompleted,
      base: Math.max(activatedCount, telemetry.totalTrackedUsers),
    },
    {
      label: "Setup Dompet Awal",
      count: telemetry.funnelCounts.walletSetupCompleted,
      base: Math.max(activatedCount, telemetry.totalTrackedUsers),
    },
    {
      label: "Transaksi Pertama",
      count: telemetry.funnelCounts.firstTransaction,
      base: Math.max(activatedCount, telemetry.totalTrackedUsers),
    },
  ];

  const handleSaveTargets = async (e: React.FormEvent) => {
    e.preventDefault();
    setSavingTargets(true);
    setTargetNotice("");
    try {
      const res = await post<{ targets: BetaTargets }>("/api/admin/targets/", targets as unknown as Record<string, unknown>);
      setTargets(res.targets);
      setTargetNotice("Target eksploratif beta berhasil diperbarui.");
    } catch (err) {
      setTargetNotice((err as ApiError).message);
    } finally {
      setSavingTargets(false);
    }
  };

  const handleCreateResearch = async (e: React.FormEvent) => {
    e.preventDefault();
    setResearchBusy(true);
    setResearchNotice("");
    try {
      const res = await post<{ item: UxResearchItem }>("/api/admin/research/", {
        action: "create",
        participantRef,
        type,
        severity,
        feature,
        summary,
        notes,
      });
      setResearch((prev) => [res.item, ...prev]);
      setParticipantRef("");
      setSummary("");
      setNotes("");
      setResearchNotice("Catatan riset tersimpan.");
    } catch (err) {
      setResearchNotice((err as ApiError).message);
    } finally {
      setResearchBusy(false);
    }
  };

  const handleStatusChange = async (id: string, nextStatus: ResearchItemStatus) => {
    try {
      await post("/api/admin/research/", { action: "status", id, status: nextStatus });
      setResearch((prev) => prev.map((item) => (item.id === id ? { ...item, status: nextStatus } : item)));
    } catch (err) {
      setResearchNotice((err as ApiError).message);
    }
  };

  if (tab === "overview") {
    const platformEntries = Object.entries(telemetry.platformCounts);
    return (
      <div className="flex flex-col gap-6">
        <div className="grid gap-3 tab:grid-cols-2 desk:grid-cols-4">
          <div className={CARD}>
            <p className={LABEL}>Terdaftar</p>
            <p className="mt-2 text-[32px] font-bold tabular-nums">{totalRegistered}</p>
            <p className="mt-1 text-[14px] text-ink-soft">Disetujui: {approvedOrBeyond} · Aktif: {activatedCount}</p>
          </div>
          <div className={CARD}>
            <p className={LABEL}>Sisa Kuota Beta</p>
            <p className="mt-2 text-[32px] font-bold tabular-nums">
              {remainingSeats} <span className="text-[18px] font-medium text-ink-soft">/ {quota.total}</span>
            </p>
            <p className="mt-1 text-[14px] text-ink-soft">Terpakai: {usedSeats} kursi</p>
          </div>
          <div className={CARD}>
            <p className={LABEL}>DAU / WAU (Telemetri)</p>
            <p className="mt-2 text-[32px] font-bold tabular-nums">
              {telemetry.hasData ? `${telemetry.dau} / ${telemetry.wau}` : "Belum ada"}
            </p>
            <p className="mt-1 text-[14px] text-ink-soft">
              {telemetry.hasData ? `${telemetry.totalTrackedUsers} peserta berizin` : "Menunggu data peserta berizin"}
            </p>
          </div>
          <div className={CARD}>
            <p className={LABEL}>Error &amp; Jembatan Akses</p>
            <p className="mt-2 text-[32px] font-bold tabular-nums">{telemetry.reliability.totalErrors}</p>
            <p className="mt-1 text-[14px] text-ink-soft">
              Bridge keuangan: {financeBridgeReady ? "Terhubung" : "Belum dikonfigurasi"}
            </p>
          </div>
        </div>

        <section className={CARD} aria-label="Activation Funnel">
          <div className="flex flex-wrap items-baseline justify-between gap-2">
            <h2 className="text-[20px] font-bold">Activation Funnel</h2>
            <p className="text-[14px] text-ink-soft">Menampilkan jumlah absolut &amp; rasio tahap sebelumnya</p>
          </div>
          {!telemetry.hasData && (
            <p className="mt-3 rounded-[16px] bg-mist px-4 py-3 text-[14px] text-ink-soft">
              Tahap 1–4 berasal dari data Early Access nyata. Tahap 5–7 (Onboarding s/d Transaksi Pertama) belum memiliki
              telemetri masuk — tidak ada angka simulasi yang ditampilkan.
            </p>
          )}
          <ol className="mt-5 flex flex-col gap-3">
            {funnelSteps.map((step, idx) => (
              <li key={step.label} className="grid items-center gap-3 tab:grid-cols-[220px_1fr_110px]">
                <span className="text-[15px] font-semibold">
                  {idx + 1}. {step.label}
                </span>
                <div className="h-3 overflow-hidden rounded-full bg-mist">
                  <div
                    className="h-full rounded-full bg-rupi"
                    style={{
                      width: `${step.base > 0 ? Math.min(100, Math.round((step.count / step.base) * 100)) : 0}%`,
                    }}
                  />
                </div>
                <span className="text-right text-[14px] font-semibold tabular-nums text-ink-soft">
                  {step.count} ({pct(step.count, step.base)})
                </span>
              </li>
            ))}
          </ol>
        </section>

        <section className={CARD} aria-label="Distribusi Platform">
          <h2 className="text-[20px] font-bold">Distribusi Platform (Android Native vs PWA)</h2>
          {platformEntries.length === 0 ? (
            <p className="mt-3 text-[15px] text-ink-soft">
              Belum ada sesi telemetri tercatat. Distribusi Android native, iPhone PWA, dan Android PWA akan muncul
              otomatis begitu peserta aktif.
            </p>
          ) : (
            <div className="mt-4 grid gap-3 tab:grid-cols-3">
              {platformEntries.map(([plat, count]) => (
                <div key={plat} className="rounded-[18px] bg-mist px-4 py-3">
                  <p className="text-[13px] font-semibold text-ink-soft">{plat}</p>
                  <p className="mt-1 text-[22px] font-bold tabular-nums">
                    {count} <span className="text-[14px] font-medium text-ink-soft">({pct(count, telemetry.totalTrackedUsers)})</span>
                  </p>
                </div>
              ))}
            </div>
          )}
        </section>
      </div>
    );
  }

  if (tab === "retention") {
    const baseUsers = Math.max(activatedCount, telemetry.totalTrackedUsers);
    const onboardingRate = baseUsers > 0 ? Math.round((telemetry.funnelCounts.onboardingCompleted / baseUsers) * 100) : null;
    const firstTxRate = baseUsers > 0 ? Math.round((telemetry.funnelCounts.firstTransaction / baseUsers) * 100) : null;
    const d1 = telemetry.retention.find((r) => r.day === 1)!;
    const d7 = telemetry.retention.find((r) => r.day === 7)!;
    const d14 = telemetry.retention.find((r) => r.day === 14)!;

    const hypotheses = [
      {
        id: "H1",
        title: "Memahami nilai & selesai setup awal",
        metric: "Onboarding completion",
        actual: onboardingRate,
        counts: `${telemetry.funnelCounts.onboardingCompleted}/${baseUsers}`,
        target: targets.onboardingPct,
      },
      {
        id: "H2",
        title: "Mencatat transaksi pertama tanpa friksi",
        metric: "First transaction activation",
        actual: firstTxRate,
        counts: `${telemetry.funnelCounts.firstTransaction}/${baseUsers}`,
        target: targets.firstTransactionPct,
      },
      {
        id: "H3a",
        title: "Kebiasaan mencatat — Hari ke-1",
        metric: "D1 Retention (cohort eligible)",
        actual: d1.ratePct,
        counts: `${d1.retained}/${d1.eligible}`,
        target: targets.d1RetentionPct,
      },
      {
        id: "H3b",
        title: "Kebiasaan mencatat — Hari ke-7",
        metric: "D7 Retention (cohort eligible)",
        actual: d7.ratePct,
        counts: `${d7.retained}/${d7.eligible}`,
        target: targets.d7RetentionPct,
      },
      {
        id: "H3c",
        title: "Kebiasaan mencatat — Hari ke-14",
        metric: "D14 Retention (cohort eligible)",
        actual: d14.ratePct,
        counts: `${d14.retained}/${d14.eligible}`,
        target: targets.d14RetentionPct,
      },
    ];

    return (
      <div className="flex flex-col gap-6">
        <section className={CARD} aria-label="Target Riset Closed Beta">
          <div className="flex flex-wrap items-baseline justify-between gap-2">
            <div>
              <h2 className="text-[20px] font-bold">Closed Beta Success Metrics (H1–H4)</h2>
              <p className="mt-1 text-[14px] text-ink-soft">
                Target riset internal eksploratif untuk 30 peserta pertama (bukan klaim PMF). Cohort yang belum
                melewati jendela observasi D1/D7/D14 otomatis dikecualikan dari denominator.
              </p>
            </div>
          </div>

          <div className="mt-5 grid gap-3 tab:grid-cols-2 desk:grid-cols-3">
            {hypotheses.map((h) => (
              <div key={h.id} className="rounded-[18px] bg-mist p-4">
                <p className="text-[12px] font-bold uppercase tracking-wide text-ink-soft">
                  {h.id} · {h.metric}
                </p>
                <p className="mt-1 text-[15px] font-semibold">{h.title}</p>
                <p className="mt-3 text-[24px] font-bold tabular-nums">
                  {h.actual === null ? "N/A" : `${h.actual}%`}{" "}
                  <span className="text-[14px] font-medium text-ink-soft">({h.counts})</span>
                </p>
                <p className="mt-1 text-[13px] text-ink-soft">Target eksploratif: ≥ {h.target}%</p>
              </div>
            ))}
            <div className="rounded-[18px] bg-mist p-4">
              <p className="text-[12px] font-bold uppercase tracking-wide text-ink-soft">H4 · Keamanan &amp; Integritas</p>
              <p className="mt-1 text-[15px] font-semibold">Insiden kehilangan/kebocoran data</p>
              <p className="mt-3 text-[24px] font-bold tabular-nums">
                0 <span className="text-[14px] font-medium text-ink-soft">(maks {targets.maxConfirmedIncidents})</span>
              </p>
              <p className="mt-1 text-[13px] text-ink-soft">Toleransi nol untuk data finansial</p>
            </div>
          </div>

          <form onSubmit={handleSaveTargets} className="mt-6 border-t border-line pt-5">
            <p className="text-[15px] font-semibold">Sesuaikan target eksploratif</p>
            <div className="mt-3 grid grid-cols-2 gap-3 tab:grid-cols-3 desk:grid-cols-6">
              {(
                [
                  ["onboardingPct", "Onboarding %"],
                  ["firstTransactionPct", "Transaksi 1 %"],
                  ["d1RetentionPct", "D1 %"],
                  ["d7RetentionPct", "D7 %"],
                  ["d14RetentionPct", "D14 %"],
                  ["maxConfirmedIncidents", "Maks Insiden"],
                ] as const
              ).map(([field, label]) => (
                <label key={field} className="flex flex-col gap-1 text-[13px] font-semibold text-ink-soft">
                  {label}
                  <input
                    type="number"
                    min={0}
                    max={field === "maxConfirmedIncidents" ? 50 : 100}
                    value={targets[field]}
                    onChange={(e) => setTargets((prev) => ({ ...prev, [field]: Number(e.target.value) }))}
                    className="min-h-10 rounded-[12px] bg-mist px-3 text-[15px] font-bold text-ink-main"
                  />
                </label>
              ))}
            </div>
            <div className="mt-3 flex items-center gap-3">
              <button
                type="submit"
                disabled={savingTargets}
                className="min-h-11 cursor-pointer rounded-full bg-ink-fill px-5 text-[14px] font-semibold text-white"
              >
                {savingTargets ? "Menyimpan..." : "Simpan target"}
              </button>
              {targetNotice && <span className="text-[14px] text-ink-soft">{targetNotice}</span>}
            </div>
          </form>
        </section>

        <section className={CARD} aria-label="Adopsi Fitur">
          <h2 className="text-[20px] font-bold">Adopsi Fitur (Unique Active Users)</h2>
          <div className="mt-4 grid gap-3 tab:grid-cols-3">
            {telemetry.featureAdoption.map((item) => (
              <div key={item.key} className="rounded-[18px] bg-mist p-4">
                <p className="text-[14px] font-semibold">{item.label}</p>
                <p className="mt-1 text-[22px] font-bold tabular-nums">
                  {item.uniqueUsers}{" "}
                  <span className="text-[14px] font-medium text-ink-soft">
                    ({item.adoptionPct === null ? "N/A" : `${item.adoptionPct}%`})
                  </span>
                </p>
              </div>
            ))}
          </div>
        </section>

        <section className={CARD} aria-label="Analisis Cohort">
          <h2 className="text-[20px] font-bold">Cohort Retensi (Asia/Jakarta)</h2>
          {telemetry.cohorts.length === 0 ? (
            <p className="mt-3 text-[15px] text-ink-soft">Belum ada cohort telemetri yang terbentuk.</p>
          ) : (
            <div className="mt-4 overflow-x-auto">
              <table className="w-full text-left text-[14px]">
                <thead>
                  <tr className="border-b border-line text-ink-soft">
                    <th className="py-2 pr-4">Tanggal Cohort</th>
                    <th className="py-2 pr-4">Peserta</th>
                    <th className="py-2 pr-4">D1</th>
                    <th className="py-2 pr-4">D7</th>
                    <th className="py-2">D14</th>
                  </tr>
                </thead>
                <tbody>
                  {telemetry.cohorts.map((c) => (
                    <tr key={c.dateKey} className="border-b border-line/60 tabular-nums">
                      <td className="py-2.5 pr-4 font-semibold">{c.dateKey}</td>
                      <td className="py-2.5 pr-4">{c.size}</td>
                      <td className="py-2.5 pr-4">{c.d1 === null ? "—" : `${c.d1}%`}</td>
                      <td className="py-2.5 pr-4">{c.d7 === null ? "—" : `${c.d7}%`}</td>
                      <td className="py-2.5">{c.d14 === null ? "—" : `${c.d14}%`}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </section>
      </div>
    );
  }

  return (
    <div className="flex flex-col gap-6">
      <section className={CARD} aria-label="Reliabilitas Aplikasi">
        <h2 className="text-[20px] font-bold">Reliabilitas &amp; Error Anonim</h2>
        <div className="mt-4 grid gap-3 tab:grid-cols-3">
          <div className="rounded-[18px] bg-mist p-4">
            <p className={LABEL}>Total Error</p>
            <p className="mt-1 text-[26px] font-bold tabular-nums">{telemetry.reliability.totalErrors}</p>
          </div>
          <div className="rounded-[18px] bg-mist p-4">
            <p className={LABEL}>Gagal Sinkronisasi</p>
            <p className="mt-1 text-[26px] font-bold tabular-nums">{telemetry.reliability.syncFailures}</p>
          </div>
          <div className="rounded-[18px] bg-mist p-4">
            <p className={LABEL}>Percobaan Fitur Gagal</p>
            <p className="mt-1 text-[26px] font-bold tabular-nums">{telemetry.reliability.failedFeatureAttempts}</p>
          </div>
        </div>
        {telemetry.reliability.recent.length === 0 ? (
          <p className="mt-4 text-[15px] text-ink-soft">Belum ada laporan error masuk dari klien.</p>
        ) : (
          <ul className="mt-4 flex flex-col divide-y divide-line">
            {telemetry.reliability.recent.map((err) => (
              <li key={err.id} className="flex flex-wrap items-center justify-between gap-2 py-3 text-[14px]">
                <span>
                  <strong>{err.event}</strong> · {err.feature} · <code>{err.errorCode}</code>
                </span>
                <span className="text-ink-soft">
                  {err.platform} · v{err.appVersion} · {fmtDate(err.at)}
                </span>
              </li>
            ))}
          </ul>
        )}
      </section>

      <section className={CARD} aria-label="Riset UX dan Umpan Balik">
        <h2 className="text-[20px] font-bold">UX Research, Wawancara &amp; Laporan Bug</h2>
        <p className="mt-1 text-[14px] text-ink-soft">
          Gunakan referensi pseudonim (mis. P-04), jangan simpan rincian transaksi pribadi peserta di catatan ini.
        </p>

        <form onSubmit={handleCreateResearch} className="mt-4 grid gap-3 tab:grid-cols-2">
          <input
            type="text"
            value={participantRef}
            onChange={(e) => setParticipantRef(e.target.value)}
            placeholder="Kode peserta (mis. P-01)"
            className="min-h-11 rounded-[14px] bg-mist px-4 text-[15px]"
          />
          <div className="grid grid-cols-3 gap-2">
            <select
              value={type}
              onChange={(e) => setType(e.target.value as ResearchItemType)}
              className="min-h-11 rounded-[14px] bg-mist px-3 text-[14px] font-semibold"
            >
              <option value="feedback">Feedback</option>
              <option value="interview">Wawancara</option>
              <option value="pain_point">Pain point</option>
              <option value="bug">Bug</option>
            </select>
            <select
              value={severity}
              onChange={(e) => setSeverity(e.target.value as ResearchSeverity)}
              className="min-h-11 rounded-[14px] bg-mist px-3 text-[14px] font-semibold"
            >
              <option value="low">Low</option>
              <option value="medium">Medium</option>
              <option value="high">High</option>
              <option value="critical">Critical</option>
            </select>
            <input
              type="text"
              value={feature}
              onChange={(e) => setFeature(e.target.value)}
              placeholder="Fitur"
              className="min-h-11 rounded-[14px] bg-mist px-3 text-[14px]"
            />
          </div>
          <input
            type="text"
            required
            value={summary}
            onChange={(e) => setSummary(e.target.value)}
            placeholder="Ringkasan temuan / pain point / bug"
            className="min-h-11 rounded-[14px] bg-mist px-4 text-[15px] tab:col-span-2"
          />
          <textarea
            rows={2}
            value={notes}
            onChange={(e) => setNotes(e.target.value)}
            placeholder="Catatan riset internal admin (opsional)"
            className="rounded-[14px] bg-mist p-3.5 text-[15px] tab:col-span-2"
          />
          <div className="flex items-center gap-3 tab:col-span-2">
            <button
              type="submit"
              disabled={researchBusy}
              className="min-h-11 cursor-pointer rounded-full bg-ink-fill px-5 text-[14px] font-semibold text-white"
            >
              {researchBusy ? "Menyimpan..." : "Tambah catatan riset"}
            </button>
            {researchNotice && <span className="text-[14px] text-ink-soft">{researchNotice}</span>}
          </div>
        </form>

        {research.length === 0 ? (
          <p className="mt-5 text-[15px] text-ink-soft">Belum ada catatan riset UX.</p>
        ) : (
          <ul className="mt-5 flex flex-col divide-y divide-line">
            {research.map((item) => (
              <li key={item.id} className="flex flex-col gap-2 py-4">
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <span className="text-[15px] font-bold">
                    [{item.participantRef}] {item.summary}
                  </span>
                  <select
                    aria-label="Status catatan riset"
                    value={item.status}
                    onChange={(e) => void handleStatusChange(item.id, e.target.value as ResearchItemStatus)}
                    className="min-h-9 rounded-full bg-mist px-3 text-[13px] font-semibold"
                  >
                    <option value="open">Open</option>
                    <option value="in_progress">In Progress</option>
                    <option value="resolved">Resolved</option>
                  </select>
                </div>
                <p className="text-[13px] text-ink-soft">
                  {item.type} · {item.severity} · {item.feature} · {fmtDate(item.updatedAt)}
                </p>
                {item.notes && <p className="text-[14px] text-ink-main">{item.notes}</p>}
              </li>
            ))}
          </ul>
        )}
      </section>

      <section className={CARD} aria-label="Antrean Penghapusan Akun">
        <h2 className="text-[20px] font-bold">Permintaan Hapus Akun (/hapus-akun)</h2>
        {deletionNotice && <p className="mt-2 text-[14px] text-ink-soft">{deletionNotice}</p>}
        {deletions.length === 0 ? (
          <p className="mt-3 text-[15px] text-ink-soft">Belum ada permintaan penghapusan akun via web.</p>
        ) : (
          <ul className="mt-4 flex flex-col divide-y divide-line">
            {deletions.map((req) => (
              <li key={req.id} className="flex flex-wrap items-center justify-between gap-2 py-3 text-[14px]">
                <span>
                  {req.status === "pending" ? <><strong>{req.emailHint}</strong> — {req.reason}</> : "Data permintaan dihapus"}
                </span>
                <div className="flex items-center gap-3">
                  <span className="text-ink-soft">
                    {req.status} · {fmtDate(req.createdAt)}
                  </span>
                  {req.status === "pending" && (
                    <button
                      type="button"
                      disabled={deletingReqId === req.id}
                      onClick={() => void handleCompleteDeletion(req.id)}
                      className="min-h-9 cursor-pointer rounded-full bg-danger/10 px-3.5 text-[13px] font-semibold text-danger"
                    >
                      {deletingReqId === req.id ? "Memproses..." : "Hapus & Selesaikan"}
                    </button>
                  )}
                </div>
              </li>
            ))}
          </ul>
        )}
      </section>
    </div>
  );
}
