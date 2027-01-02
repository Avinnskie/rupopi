"use client";

import React, { useMemo, useState } from "react";
import {
  Activity,
  AlertTriangle,
  BarChart3,
  CheckCircle2,
  Flame,
  Smartphone,
  Target,
  Trash2,
  Users,
} from "lucide-react";

import {
  ActiveUsersAreaChart,
  DashboardStatCard,
  PlatformDonutChart,
  type DonutSlice,
} from "@/components/molecules";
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
  tab: "analytics" | "retention" | "reliability";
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

const pct = (n: number, d: number): string =>
  d > 0 ? `${Math.round((n / d) * 100)}%` : "N/A";

const CARD = "rounded-[20px] border border-line bg-card p-5 tab:p-6";

export const PLATFORM_LABELS: Record<string, string> = {
  android_native: "Android Native",
  ios_native: "iOS Native",
  pwa_ios: "iPhone PWA",
  pwa_android: "Android PWA",
  pwa_desktop: "Desktop Web",
  pwa_other: "Web Lainnya",
  other_native: "Native Lainnya",
};

export const PLATFORM_COLORS: Record<string, string> = {
  android_native: "#10b981",
  pwa_ios: "#ffc546",
  pwa_android: "#3b82f6",
  ios_native: "#8b5cf6",
  pwa_desktop: "#64748b",
  pwa_other: "#94a3b8",
  other_native: "#ec4899",
};

const METHOD_COLORS: Record<string, string> = {
  manual: "#29222e",
  receipt: "#ffc546",
  voice: "#3b82f6",
  auto_notif: "#10b981",
  quick_widget: "#8b5cf6",
};

export const platformLabel = (raw: string): string => PLATFORM_LABELS[raw] ?? raw;

export function buildPlatformSlices(platformCounts: Record<string, number>): DonutSlice[] {
  return Object.entries(platformCounts)
    .sort(([, a], [, b]) => b - a)
    .map(([key, value]) => ({
      key,
      label: platformLabel(key),
      value,
      color: PLATFORM_COLORS[key] ?? "#94a3b8",
    }));
}

type FeatureFilter = "all" | "capture" | "planning" | "collab";

const FEATURE_GROUP: Record<string, Exclude<FeatureFilter, "all">> = {
  manual: "capture",
  receipt: "capture",
  voice: "capture",
  auto_notif: "capture",
  quick_widget: "capture",
  safe: "planning",
  try: "planning",
  wishlist: "planning",
  budget: "planning",
  savings: "planning",
  insight: "planning",
  shared: "collab",
  split_bill: "collab",
  share_card: "collab",
};

const FEATURE_FILTERS: readonly { value: FeatureFilter; label: string }[] = [
  { value: "all", label: "Semua (14)" },
  { value: "capture", label: "Pencatatan" },
  { value: "planning", label: "Perencanaan" },
  { value: "collab", label: "Kolaborasi & Share" },
];

const SEVERITY_BADGE: Record<ResearchSeverity, string> = {
  low: "bg-mist text-ink-soft",
  medium: "bg-amber-500/15 text-amber-800 dark:text-amber-300",
  high: "bg-orange-500/20 text-orange-800 dark:text-orange-300",
  critical: "bg-danger-bg text-danger-text",
};

function retentionCellClass(value: number | null, target: number): string {
  if (value === null) return "text-ink-soft/60";
  if (value >= target) {
    return "bg-emerald-500/15 font-bold text-emerald-800 dark:text-emerald-300";
  }
  if (value >= Math.round(target * 0.6)) {
    return "bg-amber-500/15 font-semibold text-amber-800 dark:text-amber-300";
  }
  return "bg-danger-bg/70 font-semibold text-danger-text";
}

export function ControlCenterInsights({
  tab,
  registrations,
  quota,
  telemetry,
  initialResearch,
  deletionRequests,
  financeBridgeReady,
}: Readonly<ControlCenterInsightsProps>) {
  const [featureFilter, setFeatureFilter] = useState<FeatureFilter>("all");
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

  const filteredFeatures = useMemo(() => {
    if (featureFilter === "all") return telemetry.featureAdoption;
    return telemetry.featureAdoption.filter((f) => FEATURE_GROUP[f.key] === featureFilter);
  }, [featureFilter, telemetry.featureAdoption]);

  async function handleCompleteDeletion(id: string) {
    setDeletingReqId(id);
    setDeletionNotice("");
    try {
      const verifiedEmail = window.prompt(
        "Konfirmasi kepemilikan lewat email dulu. Masukkan alamat lengkap yang sudah diverifikasi."
      );
      if (!verifiedEmail) return;
      await post(`/api/cica/deletion-requests/${id}/`, { verifiedEmail });
      setDeletions((prev) =>
        prev.map((r) => (r.id === id ? { ...r, emailHint: "", reason: "", status: "completed" } : r))
      );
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
      const res = await post<{ targets: BetaTargets }>(
        "/api/cica/targets/",
        targets as unknown as Record<string, unknown>
      );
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
      const res = await post<{ item: UxResearchItem }>("/api/cica/research/", {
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
      await post("/api/cica/research/", { action: "status", id, status: nextStatus });
      setResearch((prev) =>
        prev.map((item) => (item.id === id ? { ...item, status: nextStatus } : item))
      );
    } catch (err) {
      setResearchNotice((err as ApiError).message);
    }
  };

  if (tab === "analytics") {
    const platformSlices = buildPlatformSlices(telemetry.platformCounts);
    const methodSlices: DonutSlice[] = telemetry.recordingMethods.map((m) => ({
      key: m.key,
      label: m.label,
      value: m.totalUses,
      color: METHOD_COLORS[m.key] ?? "#94a3b8",
    }));
    const versionEntries = Object.entries(telemetry.versionCounts).sort(([, a], [, b]) => b - a);
    const maxFeatureUses = Math.max(1, ...filteredFeatures.map((f) => f.totalUses));
    const topFeature = telemetry.featureAdoption[0];
    const peakDaily = Math.max(0, ...telemetry.dailyActiveSeries.map((d) => d.activeUsers));

    return (
      <div className="flex flex-col gap-6">
        <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
          <DashboardStatCard
            label="User Aktif Hari Ini (DAU)"
            value={telemetry.dau}
            badge={
              telemetry.stickinessDauWauPct !== null
                ? `DAU/WAU ${telemetry.stickinessDauWauPct}%`
                : "Menunggu data"
            }
            subtitle="Zona waktu WIB"
            tone="accent"
            icon={<Flame className="size-4" />}
          />
          <DashboardStatCard
            label="Aktif 7 & 30 Hari"
            value={telemetry.wau}
            suffix={`/ ${telemetry.mau} MAU`}
            badge={`${telemetry.totalTrackedUsers} terpantau`}
            subtitle={
              telemetry.stickinessDauMauPct !== null
                ? `DAU/MAU ${telemetry.stickinessDauMauPct}%`
                : "Periode bergulir"
            }
            tone="success"
            icon={<Users className="size-4" />}
          />
          <DashboardStatCard
            label="Total Aksi Fitur"
            value={telemetry.totalFeatureActions}
            badge={`${telemetry.totalTransactionsLogged} transaksi`}
            subtitle={
              topFeature && topFeature.totalUses > 0
                ? `Terpopuler: ${topFeature.label}`
                : "Belum ada aksi"
            }
            tone="neutral"
            icon={<BarChart3 className="size-4" />}
          />
          <DashboardStatCard
            label="Peserta & Kapasitas"
            value={activatedCount}
            suffix={`/ ${quota.total}`}
            badge={`Sisa ${remainingSeats} kursi`}
            subtitle={financeBridgeReady ? "Bridge keuangan aktif" : "Bridge belum aktif"}
            tone={remainingSeats <= 3 ? "warning" : "neutral"}
            progressPct={quota.total > 0 ? Math.round((usedSeats / quota.total) * 100) : 0}
            icon={<Smartphone className="size-4" />}
          />
        </div>

        <div className="grid gap-6 xl:grid-cols-[1.55fr_1fr]">
          <section className={CARD} aria-label="Tren User Aktif Harian">
            <div className="mb-4 flex flex-wrap items-baseline justify-between gap-2">
              <div>
                <h2 className="text-[18px] font-bold text-ink-main">
                  Tren User Aktif Harian (14 Hari)
                </h2>
                <p className="mt-0.5 text-[13.5px] text-ink-soft">
                  Jumlah user unik yang aktif membuka atau memakai fitur setiap hari (WIB)
                </p>
              </div>
              <span className="rounded-full bg-mist px-3 py-1 text-[12.5px] font-semibold text-ink-soft tabular-nums">
                Puncak: {peakDaily} user/hari
              </span>
            </div>
            <ActiveUsersAreaChart data={telemetry.dailyActiveSeries} hasData={telemetry.hasData} />
          </section>

          <section className={CARD} aria-label="Distribusi Platform dan Versi">
            <div className="mb-4">
              <h2 className="text-[18px] font-bold text-ink-main">Platform &amp; Versi App</h2>
              <p className="mt-0.5 text-[13.5px] text-ink-soft">
                Sebaran Android Native, iPhone PWA, dan Android PWA
              </p>
            </div>
            <PlatformDonutChart
              slices={platformSlices}
              centerLabel="User"
              emptyText="Distribusi Android Native, iPhone PWA, dan Android PWA akan muncul otomatis begitu peserta aktif."
            />
            {versionEntries.length > 0 && (
              <div className="mt-5 border-t border-line pt-4">
                <p className="text-[12px] font-semibold uppercase tracking-wider text-ink-soft">
                  Versi Aplikasi Aktif
                </p>
                <div className="mt-2 flex flex-wrap gap-1.5">
                  {versionEntries.map(([ver, count]) => (
                    <span
                      key={ver}
                      className="rounded-full border border-line bg-mist px-3 py-1 text-[12.5px] font-semibold text-ink-main tabular-nums"
                    >
                      v{ver} · {count}
                    </span>
                  ))}
                </div>
              </div>
            )}
          </section>
        </div>

        <div className="grid gap-6 xl:grid-cols-[1.45fr_1fr]">
          <section className={CARD} aria-label="Fitur Paling Sering Digunakan">
            <div className="flex flex-wrap items-start justify-between gap-3">
              <div>
                <h2 className="text-[18px] font-bold text-ink-main">
                  Fitur Paling Sering Digunakan
                </h2>
                <p className="mt-0.5 text-[13.5px] text-ink-soft">
                  Ranking berdasarkan total frekuensi pemakaian &amp; jumlah user unik
                </p>
              </div>
              <div className="flex flex-wrap gap-1.5">
                {FEATURE_FILTERS.map((f) => (
                  <button
                    key={f.value}
                    type="button"
                    aria-pressed={featureFilter === f.value}
                    onClick={() => setFeatureFilter(f.value)}
                    className={`min-h-9 cursor-pointer rounded-full px-3 text-[12.5px] font-semibold transition-colors ${
                      featureFilter === f.value
                        ? "bg-ink-fill text-white"
                        : "bg-mist text-ink-soft hover:text-ink-main"
                    }`}
                  >
                    {f.label}
                  </button>
                ))}
              </div>
            </div>

            <ol className="mt-5 flex flex-col gap-3">
              {filteredFeatures.map((item, idx) => {
                const barWidth =
                  item.totalUses > 0
                    ? Math.max(5, Math.round((item.totalUses / maxFeatureUses) * 100))
                    : 0;
                const isTop = idx === 0 && item.totalUses > 0;
                return (
                  <li key={item.key} className="flex flex-col gap-1.5">
                    <div className="flex flex-wrap items-center justify-between gap-2 text-[13.5px]">
                      <span className="flex items-center gap-2 font-semibold text-ink-main">
                        <span
                          className={`inline-flex size-5 items-center justify-center rounded-full text-[11px] font-bold tabular-nums ${
                            isTop ? "bg-rupi text-night" : "bg-mist text-ink-soft"
                          }`}
                        >
                          {idx + 1}
                        </span>
                        {item.label}
                      </span>
                      <span className="tabular-nums text-ink-soft">
                        <strong className="text-ink-main">{item.totalUses}×</strong> dipakai ·{" "}
                        {item.uniqueUsers} user (
                        {item.adoptionPct === null ? "N/A" : `${item.adoptionPct}%`})
                        {item.avgUsesPerUser !== null ? ` · ${item.avgUsesPerUser}/user` : ""}
                      </span>
                    </div>
                    <div className="h-2 overflow-hidden rounded-full bg-mist">
                      <div
                        className={`h-full rounded-full transition-all duration-300 ${
                          isTop ? "bg-rupi" : "bg-ink-fill"
                        }`}
                        style={{ width: `${barWidth}%` }}
                      />
                    </div>
                  </li>
                );
              })}
            </ol>
          </section>

          <section className={CARD} aria-label="Metode Pencatatan Favorit">
            <div className="mb-4">
              <h2 className="text-[18px] font-bold text-ink-main">Cara User Mencatat</h2>
              <p className="mt-0.5 text-[13.5px] text-ink-soft">
                Proporsi metode input transaksi yang paling digemari
              </p>
            </div>
            <PlatformDonutChart
              slices={methodSlices}
              centerLabel="Catat"
              emptyText="Belum ada transaksi tercatat melalui telemetri anonim."
            />
            <div className="mt-5 flex flex-col gap-2.5 border-t border-line pt-4">
              {telemetry.recordingMethods.map((m) => (
                <div
                  key={m.key}
                  className="flex items-center justify-between gap-2 text-[13.5px]"
                >
                  <span className="font-medium text-ink-main">{m.label}</span>
                  <span className="tabular-nums text-ink-soft">
                    <strong className="text-ink-main">{m.totalUses}×</strong> · {m.uniqueUsers}{" "}
                    user ({m.sharePct === null ? "0%" : `${m.sharePct}%`})
                  </span>
                </div>
              ))}
            </div>
          </section>
        </div>

        <div className="grid gap-6 xl:grid-cols-[1.2fr_1fr]">
          <section className={CARD} aria-label="Aktivitas User Terbaru">
            <div className="flex flex-wrap items-baseline justify-between gap-2">
              <div>
                <h2 className="text-[18px] font-bold text-ink-main">
                  Aktivitas User Terbaru (Anonim)
                </h2>
                <p className="mt-0.5 text-[13.5px] text-ink-soft">
                  ID pseudonim tanpa email, saldo, atau rincian transaksi pribadi
                </p>
              </div>
              <span className="text-[12.5px] font-semibold text-ink-soft">Maks. 12 terbaru</span>
            </div>
            {telemetry.recentActiveUsers.length === 0 ? (
              <p className="mt-4 rounded-[14px] bg-mist/60 px-4 py-4 text-[14px] text-ink-soft">
                Belum ada sesi aktivitas user yang masuk.
              </p>
            ) : (
              <div className="mt-4 overflow-x-auto">
                <table className="w-full text-left text-[13.5px]">
                  <thead>
                    <tr className="border-b border-line text-[12px] uppercase tracking-wider text-ink-soft">
                      <th className="py-2.5 pr-3">ID Riset</th>
                      <th className="py-2.5 pr-3">Platform</th>
                      <th className="py-2.5 pr-3">Aktif</th>
                      <th className="py-2.5 pr-3">Aksi</th>
                      <th className="py-2.5 pr-3">Favorit</th>
                      <th className="py-2.5">Terakhir</th>
                    </tr>
                  </thead>
                  <tbody>
                    {telemetry.recentActiveUsers.map((u) => (
                      <tr
                        key={u.id}
                        className="border-b border-line/60 tabular-nums transition-colors hover:bg-mist/40"
                      >
                        <td className="py-2.5 pr-3 font-mono text-[12.5px] font-semibold text-ink-main">
                          {u.id}
                        </td>
                        <td className="py-2.5 pr-3 text-ink-main">{platformLabel(u.platform)}</td>
                        <td className="py-2.5 pr-3 font-semibold text-ink-main">
                          {u.activeDaysCount} hr
                        </td>
                        <td className="py-2.5 pr-3 font-semibold text-ink-main">
                          {u.totalEvents}×
                        </td>
                        <td className="py-2.5 pr-3 text-ink-main">{u.topFeature}</td>
                        <td className="py-2.5 text-ink-soft">{fmtDate(u.lastSeenAt)}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}
          </section>

          <section className={CARD} aria-label="Activation Funnel">
            <div className="flex flex-wrap items-baseline justify-between gap-2">
              <div>
                <h2 className="text-[18px] font-bold text-ink-main">Activation Funnel</h2>
                <p className="mt-0.5 text-[13.5px] text-ink-soft">
                  Konversi dari pendaftaran hingga transaksi pertama
                </p>
              </div>
            </div>
            {!telemetry.hasData && (
              <p className="mt-3 rounded-[14px] bg-mist px-3.5 py-2.5 text-[13px] text-ink-soft">
                Tahap 1–4 berasal dari data Early Access nyata; tahap 5–7 menunggu telemetri klien.
              </p>
            )}
            <ol className="mt-4 flex flex-col gap-3">
              {funnelSteps.map((step, idx) => {
                const ratio =
                  step.base > 0 ? Math.min(100, Math.round((step.count / step.base) * 100)) : 0;
                return (
                  <li key={step.label} className="flex flex-col gap-1.5">
                    <div className="flex items-center justify-between gap-2 text-[13.5px]">
                      <span className="font-semibold text-ink-main">
                        {idx + 1}. {step.label}
                      </span>
                      <span className="font-semibold tabular-nums text-ink-soft">
                        <strong className="text-ink-main">{step.count}</strong> (
                        {pct(step.count, step.base)})
                      </span>
                    </div>
                    <div className="h-2.5 overflow-hidden rounded-full bg-mist">
                      <div
                        className="h-full rounded-full bg-rupi transition-all duration-300"
                        style={{ width: `${ratio}%` }}
                      />
                    </div>
                  </li>
                );
              })}
            </ol>
          </section>
        </div>
      </div>
    );
  }

  if (tab === "retention") {
    const baseUsers = Math.max(activatedCount, telemetry.totalTrackedUsers);
    const onboardingRate =
      baseUsers > 0
        ? Math.round((telemetry.funnelCounts.onboardingCompleted / baseUsers) * 100)
        : null;
    const firstTxRate =
      baseUsers > 0
        ? Math.round((telemetry.funnelCounts.firstTransaction / baseUsers) * 100)
        : null;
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
          <div className="flex flex-wrap items-start justify-between gap-3">
            <div>
              <h2 className="text-[18px] font-bold text-ink-main">
                Closed Beta Success Metrics (H1–H4)
              </h2>
              <p className="mt-1 max-w-3xl text-[13.5px] text-ink-soft">
                Target riset internal eksploratif untuk 30 peserta pertama (bukan klaim PMF).
                Cohort yang belum melewati jendela observasi D1/D7/D14 otomatis dikecualikan.
              </p>
            </div>
            <span className="inline-flex items-center gap-1.5 rounded-full bg-mist px-3 py-1 text-[12.5px] font-semibold text-ink-soft">
              <Target className="size-3.5" aria-hidden />
              Sample n = {baseUsers}
            </span>
          </div>

          <div className="mt-5 grid gap-3 sm:grid-cols-2 xl:grid-cols-3">
            {hypotheses.map((h) => {
              const met = h.actual !== null && h.actual >= h.target;
              return (
                <div
                  key={h.id}
                  className="flex flex-col justify-between gap-3 rounded-[16px] border border-line bg-mist/40 p-4"
                >
                  <div>
                    <div className="flex items-center justify-between gap-2">
                      <span className="text-[11.5px] font-bold uppercase tracking-wider text-ink-soft">
                        {h.id} · {h.metric}
                      </span>
                      {h.actual !== null && (
                        <span
                          className={`rounded-full px-2 py-0.5 text-[11px] font-bold ${
                            met
                              ? "bg-emerald-500/15 text-emerald-700 dark:text-emerald-300"
                              : "bg-amber-500/15 text-amber-800 dark:text-amber-300"
                          }`}
                        >
                          {met ? "Tercapai" : "Di bawah target"}
                        </span>
                      )}
                    </div>
                    <p className="mt-1 text-[14.5px] font-semibold text-ink-main">{h.title}</p>
                  </div>
                  <div>
                    <p className="text-[24px] font-extrabold text-ink-main tabular-nums">
                      {h.actual === null ? "N/A" : `${h.actual}%`}{" "}
                      <span className="text-[13.5px] font-medium text-ink-soft">({h.counts})</span>
                    </p>
                    <div className="mt-2 h-1.5 overflow-hidden rounded-full bg-card">
                      <div
                        className={`h-full rounded-full ${met ? "bg-emerald-500" : "bg-rupi"}`}
                        style={{ width: `${h.actual ?? 0}%` }}
                      />
                    </div>
                    <p className="mt-1.5 text-[12.5px] text-ink-soft">
                      Target eksploratif: ≥ {h.target}%
                    </p>
                  </div>
                </div>
              );
            })}
            <div className="flex flex-col justify-between gap-3 rounded-[16px] border border-line bg-mist/40 p-4">
              <div>
                <div className="flex items-center justify-between gap-2">
                  <span className="text-[11.5px] font-bold uppercase tracking-wider text-ink-soft">
                    H4 · Keamanan &amp; Integritas
                  </span>
                  <span className="inline-flex items-center gap-1 rounded-full bg-emerald-500/15 px-2 py-0.5 text-[11px] font-bold text-emerald-700 dark:text-emerald-300">
                    <CheckCircle2 className="size-3" aria-hidden />
                    Aman
                  </span>
                </div>
                <p className="mt-1 text-[14.5px] font-semibold text-ink-main">
                  Insiden kehilangan / kebocoran data
                </p>
              </div>
              <div>
                <p className="text-[24px] font-extrabold text-ink-main tabular-nums">
                  0{" "}
                  <span className="text-[13.5px] font-medium text-ink-soft">
                    (maks {targets.maxConfirmedIncidents})
                  </span>
                </p>
                <p className="mt-2 text-[12.5px] text-ink-soft">
                  Toleransi nol untuk data finansial pribadi
                </p>
              </div>
            </div>
          </div>

          <form onSubmit={handleSaveTargets} className="mt-6 border-t border-line pt-5">
            <p className="text-[14.5px] font-bold text-ink-main">Sesuaikan target eksploratif</p>
            <div className="mt-3 grid grid-cols-2 gap-3 sm:grid-cols-3 xl:grid-cols-6">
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
                <label
                  key={field}
                  className="flex flex-col gap-1 text-[12.5px] font-semibold text-ink-soft"
                >
                  {label}
                  <input
                    type="number"
                    min={0}
                    max={field === "maxConfirmedIncidents" ? 50 : 100}
                    value={targets[field]}
                    onChange={(e) =>
                      setTargets((prev) => ({ ...prev, [field]: Number(e.target.value) }))
                    }
                    className="min-h-10 rounded-[12px] border border-line bg-mist/50 px-3 text-[14.5px] font-bold text-ink-main focus:outline-2 focus:outline-ink-main"
                  />
                </label>
              ))}
            </div>
            <div className="mt-3.5 flex flex-wrap items-center gap-3">
              <button
                type="submit"
                disabled={savingTargets}
                className="min-h-10 cursor-pointer rounded-full bg-ink-fill px-5 text-[13.5px] font-semibold text-white transition-opacity disabled:opacity-50"
              >
                {savingTargets ? "Menyimpan..." : "Simpan target"}
              </button>
              {targetNotice && <span className="text-[13.5px] text-ink-soft">{targetNotice}</span>}
            </div>
          </form>
        </section>

        <section className={CARD} aria-label="Analisis Cohort">
          <div className="mb-4 flex flex-wrap items-baseline justify-between gap-2">
            <div>
              <h2 className="text-[18px] font-bold text-ink-main">
                Matriks Retensi Cohort (WIB)
              </h2>
              <p className="mt-0.5 text-[13.5px] text-ink-soft">
                Warna hijau menandakan retensi memenuhi target; tanda — berarti cohort belum mencapai hari observasi
              </p>
            </div>
          </div>
          {telemetry.cohorts.length === 0 ? (
            <p className="rounded-[14px] bg-mist/50 px-4 py-4 text-[14px] text-ink-soft">
              Belum ada cohort telemetri yang terbentuk.
            </p>
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full border-separate border-spacing-y-1.5 text-left text-[13.5px]">
                <thead>
                  <tr className="text-[12px] uppercase tracking-wider text-ink-soft">
                    <th className="px-3 py-2">Tanggal Cohort</th>
                    <th className="px-3 py-2">Peserta</th>
                    <th className="px-3 py-2 text-center">D1 (≥{targets.d1RetentionPct}%)</th>
                    <th className="px-3 py-2 text-center">D7 (≥{targets.d7RetentionPct}%)</th>
                    <th className="px-3 py-2 text-center">D14 (≥{targets.d14RetentionPct}%)</th>
                  </tr>
                </thead>
                <tbody>
                  {telemetry.cohorts.map((c) => (
                    <tr key={c.dateKey} className="tabular-nums">
                      <td className="rounded-l-[12px] bg-mist/40 px-3 py-2.5 font-semibold text-ink-main">
                        {c.dateKey}
                      </td>
                      <td className="bg-mist/40 px-3 py-2.5 font-semibold text-ink-main">
                        {c.size} user
                      </td>
                      <td className="px-1.5 py-1 text-center">
                        <span
                          className={`inline-block min-w-[68px] rounded-[10px] px-2.5 py-1.5 ${retentionCellClass(
                            c.d1,
                            targets.d1RetentionPct
                          )}`}
                        >
                          {c.d1 === null ? "—" : `${c.d1}%`}
                        </span>
                      </td>
                      <td className="px-1.5 py-1 text-center">
                        <span
                          className={`inline-block min-w-[68px] rounded-[10px] px-2.5 py-1.5 ${retentionCellClass(
                            c.d7,
                            targets.d7RetentionPct
                          )}`}
                        >
                          {c.d7 === null ? "—" : `${c.d7}%`}
                        </span>
                      </td>
                      <td className="rounded-r-[12px] px-1.5 py-1 text-center">
                        <span
                          className={`inline-block min-w-[68px] rounded-[10px] px-2.5 py-1.5 ${retentionCellClass(
                            c.d14,
                            targets.d14RetentionPct
                          )}`}
                        >
                          {c.d14 === null ? "—" : `${c.d14}%`}
                        </span>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </section>

        <section className={CARD} aria-label="Adopsi Fitur">
          <h2 className="text-[18px] font-bold text-ink-main">Adopsi &amp; Frekuensi Fitur</h2>
          <div className="mt-4 grid gap-3 sm:grid-cols-2 xl:grid-cols-3">
            {telemetry.featureAdoption.map((item) => (
              <div
                key={item.key}
                className="rounded-[16px] border border-line bg-mist/40 p-4"
              >
                <p className="text-[13.5px] font-semibold text-ink-main">{item.label}</p>
                <p className="mt-1 text-[22px] font-extrabold text-ink-main tabular-nums">
                  {item.uniqueUsers}{" "}
                  <span className="text-[13.5px] font-medium text-ink-soft">
                    user ({item.adoptionPct === null ? "N/A" : `${item.adoptionPct}%`})
                  </span>
                </p>
                <p className="mt-1 text-[12.5px] tabular-nums text-ink-soft">
                  {item.totalUses}× dipakai
                  {item.avgUsesPerUser !== null ? ` · rata-rata ${item.avgUsesPerUser}×/user` : ""}
                </p>
              </div>
            ))}
          </div>
        </section>
      </div>
    );
  }

  return (
    <div className="flex flex-col gap-6">
      <div className="grid gap-4 sm:grid-cols-3">
        <DashboardStatCard
          label="Total Error Anonim"
          value={telemetry.reliability.totalErrors}
          tone={telemetry.reliability.totalErrors > 0 ? "danger" : "success"}
          subtitle="Dari klien Android & PWA"
          icon={<AlertTriangle className="size-4" />}
        />
        <DashboardStatCard
          label="Gagal Sinkronisasi"
          value={telemetry.reliability.syncFailures}
          tone={telemetry.reliability.syncFailures > 0 ? "warning" : "neutral"}
          subtitle="Event sync_failed"
          icon={<Activity className="size-4" />}
        />
        <DashboardStatCard
          label="Antrean Hapus Akun"
          value={deletions.filter((d) => d.status === "pending").length}
          suffix={`/ ${deletions.length} total`}
          tone={deletions.some((d) => d.status === "pending") ? "warning" : "success"}
          subtitle="Dari halaman /hapus-akun"
          icon={<Trash2 className="size-4" />}
        />
      </div>

      <div className="grid gap-6 xl:grid-cols-2">
        <section className={CARD} aria-label="Reliabilitas Aplikasi">
          <h2 className="text-[18px] font-bold text-ink-main">Log Error Anonim Terbaru</h2>
          <p className="mt-0.5 text-[13.5px] text-ink-soft">
            Hanya mencatat kode error, fitur, platform, dan versi (tanpa stack trace pribadi)
          </p>
          {telemetry.reliability.recent.length === 0 ? (
            <p className="mt-4 rounded-[14px] bg-mist/50 px-4 py-4 text-[14px] text-ink-soft">
              Belum ada laporan error masuk dari klien.
            </p>
          ) : (
            <ul className="mt-4 flex flex-col divide-y divide-line">
              {telemetry.reliability.recent.map((err) => (
                <li
                  key={err.id}
                  className="flex flex-wrap items-center justify-between gap-2 py-3 text-[13.5px]"
                >
                  <div className="flex flex-wrap items-center gap-2">
                    <span className="rounded-full bg-danger-bg px-2.5 py-0.5 text-[11.5px] font-bold text-danger-text">
                      {err.event}
                    </span>
                    <span className="font-semibold text-ink-main">{err.feature}</span>
                    <code className="rounded bg-mist px-1.5 py-0.5 text-[12px] text-ink-soft">
                      {err.errorCode}
                    </code>
                  </div>
                  <span className="text-[12.5px] text-ink-soft tabular-nums">
                    {platformLabel(err.platform)} · v{err.appVersion} · {fmtDate(err.at)}
                  </span>
                </li>
              ))}
            </ul>
          )}
        </section>

        <section className={CARD} aria-label="Antrean Penghapusan Akun">
          <h2 className="text-[18px] font-bold text-ink-main">
            Permintaan Hapus Akun (/hapus-akun)
          </h2>
          <p className="mt-0.5 text-[13.5px] text-ink-soft">
            Verifikasi kepemilikan email sebelum membersihkan data keuangan &amp; Auth
          </p>
          {deletionNotice && (
            <p className="mt-3 rounded-[12px] bg-mist px-3.5 py-2.5 text-[13.5px] font-semibold text-ink-main">
              {deletionNotice}
            </p>
          )}
          {deletions.length === 0 ? (
            <p className="mt-4 rounded-[14px] bg-mist/50 px-4 py-4 text-[14px] text-ink-soft">
              Belum ada permintaan penghapusan akun via web.
            </p>
          ) : (
            <ul className="mt-4 flex flex-col divide-y divide-line">
              {deletions.map((req) => (
                <li
                  key={req.id}
                  className="flex flex-wrap items-center justify-between gap-3 py-3 text-[13.5px]"
                >
                  <div className="min-w-0">
                    {req.status === "pending" ? (
                      <>
                        <p className="font-bold text-ink-main">{req.emailHint}</p>
                        <p className="text-[13px] text-ink-soft">{req.reason}</p>
                      </>
                    ) : (
                      <p className="text-ink-soft">Data permintaan sudah dibersihkan</p>
                    )}
                  </div>
                  <div className="flex items-center gap-2.5">
                    <span
                      className={`rounded-full px-2.5 py-0.5 text-[11.5px] font-bold ${
                        req.status === "pending"
                          ? "bg-amber-500/15 text-amber-800 dark:text-amber-300"
                          : "bg-emerald-500/15 text-emerald-700 dark:text-emerald-300"
                      }`}
                    >
                      {req.status === "pending" ? "Menunggu" : "Selesai"}
                    </span>
                    <span className="text-[12.5px] text-ink-soft tabular-nums">
                      {fmtDate(req.createdAt)}
                    </span>
                    {req.status === "pending" && (
                      <button
                        type="button"
                        disabled={deletingReqId === req.id}
                        onClick={() => void handleCompleteDeletion(req.id)}
                        className="min-h-9 cursor-pointer rounded-full bg-danger-bg px-3.5 text-[12.5px] font-semibold text-danger-text transition-opacity disabled:opacity-50"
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

      <section className={CARD} aria-label="Riset UX dan Umpan Balik">
        <h2 className="text-[18px] font-bold text-ink-main">
          UX Research, Wawancara &amp; Laporan Bug
        </h2>
        <p className="mt-0.5 text-[13.5px] text-ink-soft">
          Gunakan referensi pseudonim (mis. P-04), jangan simpan rincian transaksi pribadi peserta di catatan ini.
        </p>

        <form onSubmit={handleCreateResearch} className="mt-4 grid gap-3 tab:grid-cols-2">
          <input
            type="text"
            value={participantRef}
            onChange={(e) => setParticipantRef(e.target.value)}
            placeholder="Kode peserta (mis. P-01)"
            className="min-h-11 rounded-[14px] border border-line bg-mist/50 px-4 text-[14.5px] text-ink-main focus:outline-2 focus:outline-ink-main"
          />
          <div className="grid grid-cols-3 gap-2">
            <select
              aria-label="Jenis temuan"
              value={type}
              onChange={(e) => setType(e.target.value as ResearchItemType)}
              className="min-h-11 rounded-[14px] border border-line bg-mist/50 px-3 text-[13.5px] font-semibold text-ink-main"
            >
              <option value="feedback">Feedback</option>
              <option value="interview">Wawancara</option>
              <option value="pain_point">Pain point</option>
              <option value="bug">Bug</option>
            </select>
            <select
              aria-label="Tingkat keparahan"
              value={severity}
              onChange={(e) => setSeverity(e.target.value as ResearchSeverity)}
              className="min-h-11 rounded-[14px] border border-line bg-mist/50 px-3 text-[13.5px] font-semibold text-ink-main"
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
              className="min-h-11 rounded-[14px] border border-line bg-mist/50 px-3 text-[13.5px] text-ink-main"
            />
          </div>
          <input
            type="text"
            required
            value={summary}
            onChange={(e) => setSummary(e.target.value)}
            placeholder="Ringkasan temuan / pain point / bug"
            className="min-h-11 rounded-[14px] border border-line bg-mist/50 px-4 text-[14.5px] text-ink-main tab:col-span-2 focus:outline-2 focus:outline-ink-main"
          />
          <textarea
            rows={2}
            value={notes}
            onChange={(e) => setNotes(e.target.value)}
            placeholder="Catatan riset internal admin (opsional)"
            className="rounded-[14px] border border-line bg-mist/50 p-3.5 text-[14.5px] text-ink-main tab:col-span-2 focus:outline-2 focus:outline-ink-main"
          />
          <div className="flex flex-wrap items-center gap-3 tab:col-span-2">
            <button
              type="submit"
              disabled={researchBusy}
              className="min-h-10 cursor-pointer rounded-full bg-ink-fill px-5 text-[13.5px] font-semibold text-white transition-opacity disabled:opacity-50"
            >
              {researchBusy ? "Menyimpan..." : "Tambah catatan riset"}
            </button>
            {researchNotice && <span className="text-[13.5px] text-ink-soft">{researchNotice}</span>}
          </div>
        </form>

        {research.length === 0 ? (
          <p className="mt-5 rounded-[14px] bg-mist/50 px-4 py-4 text-[14px] text-ink-soft">
            Belum ada catatan riset UX.
          </p>
        ) : (
          <ul className="mt-5 flex flex-col divide-y divide-line">
            {research.map((item) => (
              <li key={item.id} className="flex flex-col gap-2 py-4">
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <div className="flex flex-wrap items-center gap-2">
                    <span className="rounded-md bg-mist px-2 py-0.5 font-mono text-[12px] font-bold text-ink-main">
                      {item.participantRef}
                    </span>
                    <span
                      className={`rounded-full px-2.5 py-0.5 text-[11px] font-bold uppercase ${SEVERITY_BADGE[item.severity]}`}
                    >
                      {item.severity}
                    </span>
                    <span className="text-[15px] font-bold text-ink-main">{item.summary}</span>
                  </div>
                  <select
                    aria-label="Status catatan riset"
                    value={item.status}
                    onChange={(e) =>
                      void handleStatusChange(item.id, e.target.value as ResearchItemStatus)
                    }
                    className="min-h-9 cursor-pointer rounded-full border border-line bg-mist px-3 text-[12.5px] font-semibold text-ink-main"
                  >
                    <option value="open">Open</option>
                    <option value="in_progress">In Progress</option>
                    <option value="resolved">Resolved</option>
                  </select>
                </div>
                <p className="text-[12.5px] text-ink-soft">
                  {item.type} · fitur {item.feature} · diperbarui {fmtDate(item.updatedAt)}
                </p>
                {item.notes && <p className="text-[13.5px] text-ink-main">{item.notes}</p>}
              </li>
            ))}
          </ul>
        )}
      </section>
    </div>
  );
}
