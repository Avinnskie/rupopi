"use client";

import React, { useMemo, useState } from "react";
import { useRouter } from "next/navigation";
import {
  ArrowRight,
  BarChart3,
  ChevronRight,
  Flame,
  LayoutDashboard,
  LogOut,
  Menu,
  RefreshCw,
  Search,
  ShieldAlert,
  SlidersHorizontal,
  TrendingUp,
  Users,
  X,
} from "lucide-react";

import { ThemeToggle } from "@/components/atoms";
import { QuotaPanel } from "@/components/control-center/QuotaPanel";
import { RegistrationDetail } from "@/components/control-center/RegistrationDetail";
import { StatusTag } from "@/components/control-center/StatusTag";
import { RupiMascot } from "@/components/landing/RupiMascot";
import {
  ActiveUsersAreaChart,
  DashboardStatCard,
  PlatformDonutChart,
} from "@/components/molecules";
import { AdminFeatureFlagsPanel, ControlCenterInsights } from "@/components/organisms";
import {
  buildPlatformSlices,
  platformLabel,
} from "@/components/organisms/ControlCenterInsights";
import { ApiError, post } from "@/lib/early-access/client";
import {
  COHORTS,
  FREQUENCIES,
  labelOf,
  METHODS,
  PLATFORMS,
  STATUSES,
  type Choice,
  type Status,
} from "@/lib/early-access/options";
import type { AdminRegistration, Quota } from "@/lib/early-access/types";
import type { FeatureFlagConfig } from "@/lib/featureFlags";
import type { DeletionRequestRow, UxResearchItem } from "@/server/early-access/research";
import type { TelemetryDashboardData } from "@/server/early-access/telemetry";

export type DashboardSection =
  | "overview"
  | "analytics"
  | "beta"
  | "flags"
  | "retention"
  | "reliability";

export interface ControlCenterTemplateProps {
  registrations: AdminRegistration[];
  quota: Quota;
  isCapped: boolean;
  telemetry: TelemetryDashboardData;
  initialResearch: UxResearchItem[];
  deletionRequests: DeletionRequestRow[];
  initialFeatureFlags: FeatureFlagConfig;
  financeBridgeReady: boolean;
  email: string;
  mode: "open" | "trial" | "closed";
  missing: string[];
}

const MODE_LABEL = {
  open: "Pendaftaran dibuka",
  trial: "Mode percobaan",
  closed: "Pendaftaran ditutup",
};

const SECTION_META: Record<DashboardSection, { title: string; subtitle: string }> = {
  overview: {
    title: "Ringkasan Operasional",
    subtitle: "Pantau aktivitas user, kesehatan closed beta, dan antrean pendaftar dalam satu layar.",
  },
  analytics: {
    title: "Analitik User",
    subtitle: "User aktif harian/mingguan/bulanan, fitur paling sering dipakai, dan metode pencatatan.",
  },
  beta: {
    title: "Manajemen Beta",
    subtitle: "Kelola kuota kursi, persetujuan peserta, kode undangan sekali pakai, dan perangkat aktif.",
  },
  flags: {
    title: "Feature Flag",
    subtitle: "Atur gerbang fitur Rupopi Pro & Closed Beta secara terpusat untuk Android dan PWA.",
  },
  retention: {
    title: "Retensi & Target",
    subtitle: "Evaluasi hipotesis Closed Beta (H1–H4), matriks cohort D1/D7/D14, dan adopsi fitur.",
  },
  reliability: {
    title: "Reliabilitas & Riset",
    subtitle: "Log error anonim, catatan wawancara UX, dan antrean penghapusan akun.",
  },
};

function FilterSelect({
  label,
  choices,
  value,
  onChange,
}: Readonly<{
  label: string;
  choices: readonly Choice[];
  value: string;
  onChange: (value: string) => void;
}>) {
  return (
    <select
      aria-label={label}
      value={value}
      onChange={(e) => onChange(e.target.value)}
      className={`min-h-10 w-full cursor-pointer rounded-full border px-3.5 text-[13.5px] font-semibold transition-colors focus:outline-2 focus:outline-ink-main tab:w-auto tab:max-w-[210px] ${
        value
          ? "border-rupi bg-rupi text-night"
          : "border-line bg-card text-ink-main hover:border-ink-soft/40"
      }`}
    >
      <option value="">{label}</option>
      {choices.map((c) => (
        <option key={c.value} value={c.value}>
          {c.label}
        </option>
      ))}
    </select>
  );
}

export function ControlCenterTemplate({
  registrations,
  quota: initialQuota,
  isCapped,
  telemetry,
  initialResearch,
  deletionRequests,
  initialFeatureFlags,
  financeBridgeReady,
  email,
  mode,
  missing,
}: Readonly<ControlCenterTemplateProps>) {
  const router = useRouter();
  const [section, setSection] = useState<DashboardSection>("overview");
  const [mobileNavOpen, setMobileNavOpen] = useState(false);
  const [isRefreshing, setRefreshing] = useState(false);

  const [rows, setRows] = useState(registrations);
  const [quota, setQuota] = useState(initialQuota);
  const [status, setStatus] = useState<Status | "">("pending_review");
  const [platform, setPlatform] = useState("");
  const [method, setMethod] = useState("");
  const [frequency, setFrequency] = useState("");
  const [cohort, setCohort] = useState("");
  const [query, setQuery] = useState("");
  const [openId, setOpenId] = useState<string | null>(null);

  const counts = useMemo(() => {
    const total = new Map<string, number>([["", rows.length]]);
    rows.forEach((r) => total.set(r.status, (total.get(r.status) ?? 0) + 1));
    return total;
  }, [rows]);

  const usedSeats = quota.used["batch-1"] + quota.used["batch-2"];
  const remainingSeats = Math.max(0, quota.total - usedSeats);
  const seatPct = quota.total > 0 ? Math.min(100, Math.round((usedSeats / quota.total) * 100)) : 0;
  const pendingReviewCount = counts.get("pending_review") ?? 0;
  const activatedCount = counts.get("activated") ?? 0;
  const pendingDeletions = deletionRequests.filter((d) => d.status === "pending").length;
  const alertBadgeCount = pendingDeletions + telemetry.reliability.totalErrors;

  const needle = query.trim().toLowerCase();
  const shown = rows.filter(
    (r) =>
      r.id === openId ||
      ((!status || r.status === status) &&
        (!platform || r.answers?.platform === platform) &&
        (!method || r.answers?.method === method) &&
        (!frequency || r.answers?.frequency === frequency) &&
        (!cohort || r.cohort === cohort) &&
        (!needle || r.email.includes(needle) || r.nickname.toLowerCase().includes(needle)))
  );

  const latestRegistrations = useMemo(() => rows.slice(0, 8), [rows]);
  const topFeaturesPreview = useMemo(
    () => telemetry.featureAdoption.slice(0, 6),
    [telemetry.featureAdoption]
  );
  const maxTopFeatureUses = Math.max(1, ...topFeaturesPreview.map((f) => f.totalUses));
  const platformSlices = useMemo(
    () => buildPlatformSlices(telemetry.platformCounts),
    [telemetry.platformCounts]
  );

  const updateRow = (id: string, registration: AdminRegistration | null, nextQuota: Quota) => {
    setRows((all) =>
      registration ? all.map((r) => (r.id === id ? registration : r)) : all.filter((r) => r.id !== id)
    );
    setQuota(nextQuota);
  };

  const navigate = (next: DashboardSection) => {
    setSection(next);
    setMobileNavOpen(false);
    if (typeof window !== "undefined") {
      window.scrollTo({ top: 0, behavior: "instant" as ScrollBehavior });
    }
  };

  const openRegistrationInBeta = (r: AdminRegistration) => {
    setStatus("");
    setQuery("");
    setOpenId(r.id);
    navigate("beta");
  };

  const handleGlobalSearch = (val: string) => {
    setQuery(val);
    if (val.trim().length > 0 && section !== "beta") {
      setStatus("");
      setSection("beta");
    }
  };

  const refresh = () => {
    setRefreshing(true);
    router.refresh();
    window.setTimeout(() => setRefreshing(false), 650);
  };

  const signOut = async () => {
    try {
      await post("/api/cica/session/", {}, "DELETE");
    } catch (e) {
      if (!(e instanceof ApiError)) throw e;
    }
    router.refresh();
  };

  const navGroups: {
    heading: string;
    items: {
      id: DashboardSection;
      label: string;
      icon: React.ReactNode;
      badge?: number;
      badgeTone?: "accent" | "danger" | "neutral";
    }[];
  }[] = [
    {
      heading: "Utama",
      items: [
        { id: "overview", label: "Ringkasan", icon: <LayoutDashboard className="size-[18px]" /> },
        { id: "analytics", label: "Analitik User", icon: <BarChart3 className="size-[18px]" /> },
      ],
    },
    {
      heading: "Operasional Beta",
      items: [
        {
          id: "beta",
          label: "Manajemen Beta",
          icon: <Users className="size-[18px]" />,
          badge: pendingReviewCount > 0 ? pendingReviewCount : undefined,
          badgeTone: "accent",
        },
        {
          id: "flags",
          label: "Feature Flag",
          icon: <SlidersHorizontal className="size-[18px]" />,
        },
      ],
    },
    {
      heading: "Riset & Keandalan",
      items: [
        {
          id: "retention",
          label: "Retensi & Target",
          icon: <TrendingUp className="size-[18px]" />,
        },
        {
          id: "reliability",
          label: "Reliabilitas & Riset",
          icon: <ShieldAlert className="size-[18px]" />,
          badge: alertBadgeCount > 0 ? alertBadgeCount : undefined,
          badgeTone: "danger",
        },
      ],
    },
  ];

  const renderSidebarBody = () => (
    <div className="flex h-full flex-col justify-between gap-6 p-4">
      <div className="flex flex-col gap-6">
        <div className="flex items-center justify-between px-2 pt-1">
          <div className="flex items-center gap-2.5">
            <RupiMascot className="w-[34px]" />
            <div>
              <p className="font-display text-[19px] font-extrabold leading-none tracking-tight text-ink-main">
                Rupopi
              </p>
              <p className="mt-1 text-[11px] font-semibold uppercase tracking-wider text-ink-soft">
                Control Center
              </p>
            </div>
          </div>
          <button
            type="button"
            onClick={() => setMobileNavOpen(false)}
            aria-label="Tutup menu navigasi"
            className="inline-flex size-9 cursor-pointer items-center justify-center rounded-full text-ink-soft hover:bg-mist lg:hidden"
          >
            <X className="size-5" />
          </button>
        </div>

        <nav aria-label="Navigasi Control Center" className="flex flex-col gap-5">
          {navGroups.map((group) => (
            <div key={group.heading} className="flex flex-col gap-1">
              <p className="px-3 pb-1 text-[11px] font-bold uppercase tracking-wider text-ink-soft/80">
                {group.heading}
              </p>
              {group.items.map((item) => {
                const active = section === item.id;
                return (
                  <button
                    key={item.id}
                    type="button"
                    aria-current={active ? "page" : undefined}
                    onClick={() => navigate(item.id)}
                    className={`flex min-h-11 w-full cursor-pointer items-center justify-between gap-2 rounded-[14px] px-3 text-[14px] font-semibold transition-colors duration-150 ${
                      active
                        ? "bg-rupi text-night"
                        : "text-ink-soft hover:bg-mist hover:text-ink-main"
                    }`}
                  >
                    <span className="flex items-center gap-2.5">
                      {item.icon}
                      {item.label}
                    </span>
                    {typeof item.badge === "number" && (
                      <span
                        className={`rounded-full px-2 py-0.5 text-[11px] font-bold tabular-nums ${
                          active
                            ? "bg-night/15 text-night"
                            : item.badgeTone === "danger"
                              ? "bg-danger-bg text-danger-text"
                              : "bg-rupi/25 text-ink-main"
                        }`}
                      >
                        {item.badge}
                      </span>
                    )}
                  </button>
                );
              })}
            </div>
          ))}
        </nav>
      </div>

      <div className="flex flex-col gap-3 rounded-[16px] border border-line bg-mist/50 p-3.5">
        <div className="flex items-center justify-between text-[12.5px]">
          <span className="font-semibold text-ink-soft">Kuota Closed Beta</span>
          <span className="font-bold text-ink-main tabular-nums">
            {usedSeats}/{quota.total}
          </span>
        </div>
        <div className="h-2 overflow-hidden rounded-full bg-card">
          <div
            className="h-full rounded-full bg-rupi transition-all duration-300"
            style={{ width: `${seatPct}%` }}
          />
        </div>
        <div className="flex flex-wrap gap-1.5 pt-0.5 text-[11.5px] font-semibold">
          <span
            className={`inline-flex items-center gap-1 rounded-full px-2.5 py-0.5 ${
              mode === "open"
                ? "bg-emerald-500/15 text-emerald-700 dark:text-emerald-300"
                : mode === "trial"
                  ? "bg-amber-500/15 text-amber-800 dark:text-amber-300"
                  : "bg-card text-ink-soft"
            }`}
          >
            <span
              className={`size-1.5 rounded-full ${
                mode === "open"
                  ? "bg-emerald-500"
                  : mode === "trial"
                    ? "bg-amber-500"
                    : "bg-ink-soft"
              }`}
              aria-hidden
            />
            {MODE_LABEL[mode]}
          </span>
          <span
            className={`inline-flex items-center gap-1 rounded-full px-2.5 py-0.5 ${
              financeBridgeReady
                ? "bg-emerald-500/15 text-emerald-700 dark:text-emerald-300"
                : "bg-card text-ink-soft"
            }`}
          >
            Bridge {financeBridgeReady ? "Aktif" : "Belum"}
          </span>
        </div>
      </div>
    </div>
  );

  const meta = SECTION_META[section];

  return (
    <div className="flex min-h-svh bg-admin-canvas text-ink-main">
      {/* Desktop persistent sidebar */}
      <aside className="hidden w-[264px] shrink-0 border-r border-line bg-card lg:sticky lg:top-0 lg:flex lg:h-svh lg:flex-col">
        {renderSidebarBody()}
      </aside>

      {/* Mobile drawer */}
      {mobileNavOpen && (
        <div className="fixed inset-0 z-40 flex lg:hidden">
          <button
            type="button"
            aria-label="Tutup latar belakang menu"
            onClick={() => setMobileNavOpen(false)}
            className="fixed inset-0 bg-night/50 backdrop-blur-[2px]"
          />
          <aside className="relative z-50 flex h-full w-[280px] max-w-[85vw] flex-col border-r border-line bg-card shadow-xl">
            {renderSidebarBody()}
          </aside>
        </div>
      )}

      {/* Main Workspace */}
      <div className="flex min-w-0 flex-1 flex-col">
        <header className="sticky top-0 z-20 flex min-h-16 flex-wrap items-center justify-between gap-3 border-b border-line bg-card/90 px-4 py-2.5 backdrop-blur-md sm:px-6 lg:px-8">
          <div className="flex items-center gap-3">
            <button
              type="button"
              onClick={() => setMobileNavOpen(true)}
              aria-label="Buka menu navigasi"
              className="inline-flex size-10 cursor-pointer items-center justify-center rounded-[12px] border border-line bg-mist/60 text-ink-main lg:hidden"
            >
              <Menu className="size-5" />
            </button>
            <div>
              <h1 className="font-display text-[20px] font-extrabold leading-tight tracking-tight text-ink-main sm:text-[22px]">
                {meta.title}
              </h1>
              <p className="hidden text-[12.5px] text-ink-soft sm:block">{meta.subtitle}</p>
            </div>
          </div>

          <div className="flex items-center gap-2 sm:gap-2.5">
            <label className="relative hidden md:block">
              <Search
                className="pointer-events-none absolute left-3.5 top-1/2 size-4 -translate-y-1/2 text-ink-soft"
                aria-hidden
              />
              <input
                type="search"
                value={query}
                onChange={(e) => handleGlobalSearch(e.target.value)}
                placeholder="Cari peserta..."
                aria-label="Cari peserta berdasarkan email atau nama"
                className="min-h-10 w-[210px] rounded-full border border-line bg-mist/60 pl-9 pr-3.5 text-[13.5px] text-ink-main placeholder:text-ink-soft focus:w-[250px] focus:border-ink-main focus:outline-none transition-all"
              />
            </label>

            <button
              type="button"
              onClick={refresh}
              aria-label="Muat ulang data dashboard"
              title="Muat ulang data"
              className="inline-flex size-10 cursor-pointer items-center justify-center rounded-full border border-line bg-mist/60 text-ink-main transition-colors hover:bg-mist"
            >
              <RefreshCw className={`size-4 ${isRefreshing ? "animate-spin" : ""}`} />
            </button>

            <ThemeToggle variant="surface" />

            <span
              className="hidden max-w-[180px] truncate rounded-full border border-line bg-mist/50 px-3 py-1.5 text-[12.5px] font-semibold text-ink-soft xl:inline-block"
              title={email}
            >
              {email}
            </span>

            <button
              type="button"
              onClick={signOut}
              className="inline-flex min-h-10 cursor-pointer items-center gap-1.5 rounded-full border border-line bg-card px-3.5 text-[13px] font-semibold text-ink-main transition-colors hover:bg-mist"
            >
              <LogOut className="size-3.5" aria-hidden />
              <span>Keluar</span>
            </button>
          </div>
        </header>

        <main className="mx-auto flex w-full max-w-[1380px] flex-1 flex-col gap-6 px-4 py-6 sm:px-6 lg:px-8">
          {mode === "closed" && missing.length > 0 && section === "overview" && (
            <div className="flex flex-wrap items-center justify-between gap-3 rounded-[16px] border border-amber-500/30 bg-amber-500/10 px-4 py-3 text-[13.5px]">
              <p className="text-ink-main">
                <strong>Pendaftaran publik belum dibuka.</strong> Yang perlu dilengkapi:{" "}
                <span className="text-ink-soft">{missing.join(", ")}.</span>
              </p>
              <button
                type="button"
                onClick={() => navigate("beta")}
                className="cursor-pointer text-[13px] font-bold text-ink-main underline underline-offset-4"
              >
                Kelola Beta
              </button>
            </div>
          )}

          {mode === "trial" && section === "overview" && (
            <div className="rounded-[16px] border border-line bg-card px-4 py-3 text-[13.5px] text-ink-soft">
              <strong className="text-ink-main">Mode percobaan aktif.</strong> Data di bawah
              berasal dari emulator / preview, bukan pendaftar sungguhan.
            </div>
          )}

          {section === "overview" && (
            <>
              <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
                <DashboardStatCard
                  label="User Aktif Hari Ini (DAU)"
                  value={telemetry.dau}
                  badge={
                    telemetry.stickinessDauWauPct !== null
                      ? `DAU/WAU ${telemetry.stickinessDauWauPct}%`
                      : "WIB"
                  }
                  subtitle={`WAU ${telemetry.wau} · MAU ${telemetry.mau}`}
                  tone="accent"
                  icon={<Flame className="size-4" />}
                />
                <DashboardStatCard
                  label="Total Aksi & Catatan"
                  value={telemetry.totalFeatureActions}
                  badge={`${telemetry.totalTransactionsLogged} transaksi`}
                  subtitle={`${telemetry.totalTrackedUsers} user mengirim analitik`}
                  tone="success"
                  icon={<BarChart3 className="size-4" />}
                />
                <DashboardStatCard
                  label="Peserta & Kuota Beta"
                  value={usedSeats}
                  suffix={`/ ${quota.total} kursi`}
                  badge={`${rows.length} pendaftar`}
                  subtitle={`Aktif: ${activatedCount} · Sisa ${remainingSeats} kursi`}
                  tone={remainingSeats <= 3 ? "warning" : "neutral"}
                  progressPct={seatPct}
                  icon={<Users className="size-4" />}
                />
                <DashboardStatCard
                  label="Antrean & Reliabilitas"
                  value={pendingReviewCount}
                  suffix="menunggu review"
                  badge={`${telemetry.reliability.totalErrors} error`}
                  subtitle={
                    pendingDeletions > 0
                      ? `${pendingDeletions} permintaan hapus akun`
                      : "Tidak ada antrean hapus akun"
                  }
                  tone={telemetry.reliability.totalErrors > 0 ? "danger" : "neutral"}
                  icon={<ShieldAlert className="size-4" />}
                />
              </div>

              <div className="grid gap-6 xl:grid-cols-[1.55fr_1fr]">
                <section className="rounded-[20px] border border-line bg-card p-5 tab:p-6">
                  <div className="mb-4 flex flex-wrap items-center justify-between gap-2">
                    <div>
                      <h2 className="text-[18px] font-bold text-ink-main">
                        Aktivitas User 14 Hari Terakhir
                      </h2>
                      <p className="mt-0.5 text-[13.5px] text-ink-soft">
                        User unik aktif harian lintas Android Native &amp; PWA
                      </p>
                    </div>
                    <button
                      type="button"
                      onClick={() => navigate("analytics")}
                      className="inline-flex shrink-0 cursor-pointer items-center gap-1 whitespace-nowrap rounded-full bg-mist px-3 py-1.5 text-[12.5px] font-semibold text-ink-main transition-colors hover:bg-rupi hover:text-night"
                    >
                      Detail analitik <ArrowRight className="size-3.5" />
                    </button>
                  </div>
                  <ActiveUsersAreaChart
                    data={telemetry.dailyActiveSeries}
                    hasData={telemetry.hasData}
                  />
                </section>

                <section className="rounded-[20px] border border-line bg-card p-5 tab:p-6">
                  <div className="mb-4 flex items-center justify-between gap-2">
                    <div>
                      <h2 className="text-[18px] font-bold text-ink-main">Distribusi Platform</h2>
                      <p className="mt-0.5 text-[13.5px] text-ink-soft">
                        Perangkat yang dipakai peserta aktif
                      </p>
                    </div>
                  </div>
                  <PlatformDonutChart
                    slices={platformSlices}
                    centerLabel="User"
                    emptyText="Belum ada data platform dari aplikasi Android / PWA."
                  />
                  <div className="mt-5 grid grid-cols-2 gap-2 border-t border-line pt-4">
                    <button
                      type="button"
                      onClick={() => navigate("flags")}
                      className="flex min-h-10 cursor-pointer items-center justify-between rounded-[12px] bg-mist/60 px-3 text-[13px] font-semibold text-ink-main hover:bg-mist transition-colors"
                    >
                      <span>Feature Flag</span>
                      <ChevronRight className="size-4 text-ink-soft" />
                    </button>
                    <button
                      type="button"
                      onClick={() => navigate("retention")}
                      className="flex min-h-10 cursor-pointer items-center justify-between rounded-[12px] bg-mist/60 px-3 text-[13px] font-semibold text-ink-main hover:bg-mist transition-colors"
                    >
                      <span>Retensi Cohort</span>
                      <ChevronRight className="size-4 text-ink-soft" />
                    </button>
                  </div>
                </section>
              </div>

              <div className="grid gap-6 xl:grid-cols-[1fr_1.25fr]">
                <section className="rounded-[20px] border border-line bg-card p-5 tab:p-6">
                  <div className="flex items-center justify-between gap-2">
                    <div>
                      <h2 className="text-[18px] font-bold text-ink-main">
                        Fitur Paling Sering Dipakai
                      </h2>
                      <p className="mt-0.5 text-[13.5px] text-ink-soft">
                        6 teratas berdasarkan frekuensi pemakaian
                      </p>
                    </div>
                    <button
                      type="button"
                      onClick={() => navigate("analytics")}
                      className="shrink-0 cursor-pointer whitespace-nowrap text-[13px] font-bold text-ink-main underline underline-offset-4"
                    >
                      Semua 14 fitur
                    </button>
                  </div>
                  <ol className="mt-4 flex flex-col gap-3">
                    {topFeaturesPreview.map((f, idx) => {
                      const barW =
                        f.totalUses > 0
                          ? Math.max(6, Math.round((f.totalUses / maxTopFeatureUses) * 100))
                          : 0;
                      return (
                        <li key={f.key} className="flex flex-col gap-1.5">
                          <div className="flex items-center justify-between gap-2 text-[13.5px]">
                            <span className="font-semibold text-ink-main">
                              {idx + 1}. {f.label}
                            </span>
                            <span className="tabular-nums text-ink-soft">
                              <strong className="text-ink-main">{f.totalUses}×</strong> ·{" "}
                              {f.uniqueUsers} user
                            </span>
                          </div>
                          <div className="h-2 overflow-hidden rounded-full bg-mist">
                            <div
                              className={`h-full rounded-full ${
                                idx === 0 && f.totalUses > 0 ? "bg-rupi" : "bg-ink-fill"
                              }`}
                              style={{ width: `${barW}%` }}
                            />
                          </div>
                        </li>
                      );
                    })}
                  </ol>
                </section>

                <section className="rounded-[20px] border border-line bg-card p-5 tab:p-6">
                  <div className="flex items-center justify-between gap-2">
                    <div>
                      <h2 className="text-[18px] font-bold text-ink-main">
                        Pendaftar Early Access Terbaru
                      </h2>
                      <p className="mt-0.5 text-[13.5px] text-ink-soft">
                        Klik peserta untuk review, setujui, atau kirim undangan
                      </p>
                    </div>
                    <button
                      type="button"
                      onClick={() => navigate("beta")}
                      className="shrink-0 cursor-pointer whitespace-nowrap text-[13px] font-bold text-ink-main underline underline-offset-4"
                    >
                      Lihat semua ({rows.length})
                    </button>
                  </div>

                  {latestRegistrations.length === 0 ? (
                    <p className="mt-4 rounded-[14px] bg-mist/50 px-4 py-6 text-center text-[14px] text-ink-soft">
                      Belum ada pendaftar Early Access.
                    </p>
                  ) : (
                    <ul className="mt-4 flex flex-col divide-y divide-line">
                      {latestRegistrations.map((r) => (
                        <li key={r.id}>
                          <button
                            type="button"
                            onClick={() => openRegistrationInBeta(r)}
                            className="flex w-full cursor-pointer items-center justify-between gap-3 py-3 text-left transition-colors hover:bg-mist/40 rounded-[12px] px-2 -mx-2"
                          >
                            <span className="min-w-0">
                              <span className="block truncate text-[14.5px] font-bold text-ink-main">
                                {r.isErased ? "Data sudah dihapus" : r.nickname || "Tanpa nama"}
                              </span>
                              <span className="block truncate text-[13px] text-ink-soft">
                                {r.email}
                                {r.answers
                                  ? ` · ${labelOf(PLATFORMS, r.answers.platform)}`
                                  : ""}
                              </span>
                            </span>
                            <div className="flex shrink-0 items-center gap-2">
                              <StatusTag status={r.status} />
                              <ChevronRight className="size-4 text-ink-soft" aria-hidden />
                            </div>
                          </button>
                        </li>
                      ))}
                    </ul>
                  )}
                </section>
              </div>
            </>
          )}

          {section === "analytics" && (
            <ControlCenterInsights
              tab="analytics"
              registrations={rows}
              quota={quota}
              telemetry={telemetry}
              initialResearch={initialResearch}
              deletionRequests={deletionRequests}
              financeBridgeReady={financeBridgeReady}
            />
          )}

          {section === "flags" && (
            <AdminFeatureFlagsPanel initialConfig={initialFeatureFlags} />
          )}

          {section === "retention" && (
            <ControlCenterInsights
              tab="retention"
              registrations={rows}
              quota={quota}
              telemetry={telemetry}
              initialResearch={initialResearch}
              deletionRequests={deletionRequests}
              financeBridgeReady={financeBridgeReady}
            />
          )}

          {section === "reliability" && (
            <ControlCenterInsights
              tab="reliability"
              registrations={rows}
              quota={quota}
              telemetry={telemetry}
              initialResearch={initialResearch}
              deletionRequests={deletionRequests}
              financeBridgeReady={financeBridgeReady}
            />
          )}

          {section === "beta" && (
            <div className="flex flex-col gap-6">
              <QuotaPanel quota={quota} onChange={setQuota} />

              <section
                aria-label="Pendaftar"
                className="flex flex-col gap-4 rounded-[20px] border border-line bg-card p-5 tab:p-6"
              >
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <div>
                    <h2 className="text-[18px] font-bold text-ink-main">Daftar Pendaftar</h2>
                    <p className="mt-0.5 text-[13.5px] text-ink-soft">
                      Total {rows.length} pendaftaran · {shown.length} ditampilkan
                    </p>
                  </div>
                </div>

                <div className="-mx-2 overflow-x-auto px-2 no-scrollbar">
                  <div className="flex w-max gap-1.5 py-1">
                    {[{ value: "", label: "Semua" }, ...STATUSES].map((s) => (
                      <button
                        key={s.value}
                        type="button"
                        aria-pressed={status === s.value}
                        onClick={() => {
                          setStatus(s.value as Status | "");
                          setOpenId(null);
                        }}
                        className={`min-h-10 cursor-pointer whitespace-nowrap rounded-full px-3.5 text-[13.5px] font-semibold transition-colors ${
                          status === s.value
                            ? "bg-ink-fill text-white"
                            : "bg-mist text-ink-main hover:bg-line"
                        }`}
                      >
                        {s.label}{" "}
                        <span className="font-medium opacity-70">
                          {counts.get(s.value) ?? 0}
                        </span>
                      </button>
                    ))}
                  </div>
                </div>

                <div className="grid grid-cols-2 gap-2 tab:flex tab:flex-wrap">
                  <FilterSelect
                    label="Semua HP"
                    choices={PLATFORMS}
                    value={platform}
                    onChange={setPlatform}
                  />
                  <FilterSelect
                    label="Cara mencatat"
                    choices={METHODS}
                    value={method}
                    onChange={setMethod}
                  />
                  <FilterSelect
                    label="Frekuensi"
                    choices={FREQUENCIES}
                    value={frequency}
                    onChange={setFrequency}
                  />
                  <FilterSelect
                    label="Semua batch"
                    choices={COHORTS}
                    value={cohort}
                    onChange={setCohort}
                  />
                  <label className="relative col-span-2 flex-1 tab:min-w-[220px]">
                    <Search
                      className="pointer-events-none absolute left-3.5 top-1/2 size-4 -translate-y-1/2 text-ink-soft"
                      aria-hidden
                    />
                    <input
                      type="search"
                      value={query}
                      onChange={(e) => setQuery(e.target.value)}
                      placeholder="Cari email atau nama"
                      aria-label="Cari email atau nama"
                      className="min-h-10 w-full rounded-full border border-line bg-mist/50 pl-9 pr-4 text-[14px] font-medium text-ink-main placeholder:text-ink-soft focus:outline-2 focus:outline-ink-main"
                    />
                  </label>
                </div>

                {isCapped && (
                  <p className="text-[13.5px] font-semibold text-ink-soft">
                    Hanya 1.000 pendaftar terbaru yang tampil di sini.
                  </p>
                )}

                {shown.length === 0 ? (
                  <p className="rounded-[16px] bg-mist/50 px-6 py-10 text-center text-[14.5px] text-ink-soft">
                    {rows.length === 0
                      ? "Belum ada yang mendaftar."
                      : "Tidak ada yang cocok dengan filter ini."}
                  </p>
                ) : (
                  <div className="overflow-hidden rounded-[16px] border border-line">
                    <div className="hidden grid-cols-[2fr_1fr_2fr_140px] gap-4 border-b border-line bg-mist/50 px-5 py-2.5 text-[12px] font-bold uppercase tracking-wider text-ink-soft desk:grid">
                      <span>Peserta</span>
                      <span>Perangkat &amp; Batch</span>
                      <span>Kebiasaan Mencatat</span>
                      <span>Status</span>
                    </div>
                    <ul className="flex flex-col divide-y divide-line">
                      {shown.map((r) => {
                        const isOpen = r.id === openId;
                        return (
                          <li key={r.id} className={isOpen ? "bg-mist/25" : ""}>
                            <button
                              type="button"
                              aria-expanded={isOpen}
                              onClick={() => setOpenId(isOpen ? null : r.id)}
                              className="grid w-full cursor-pointer grid-cols-[1fr_auto] items-center gap-x-4 gap-y-1 px-4 py-3.5 text-left transition-colors hover:bg-mist/40 desk:grid-cols-[2fr_1fr_2fr_140px] desk:px-5"
                            >
                              <span className="min-w-0">
                                <span className="block truncate text-[15px] font-bold text-ink-main">
                                  {r.isErased
                                    ? "Data sudah dihapus"
                                    : r.nickname || "Tanpa nama"}
                                </span>
                                <span className="block truncate text-[13.5px] text-ink-soft">
                                  {r.email}
                                </span>
                              </span>
                              <span className="text-[13.5px] text-ink-main max-desk:order-3">
                                {r.answers ? labelOf(PLATFORMS, r.answers.platform) : "—"}
                                {r.cohort && (
                                  <span className="text-ink-soft">
                                    , {labelOf(COHORTS, r.cohort)}
                                  </span>
                                )}
                              </span>
                              <span className="text-[13.5px] text-ink-soft max-desk:order-4 max-desk:col-span-2">
                                {r.answers
                                  ? `${labelOf(METHODS, r.answers.method)}, ${labelOf(
                                      FREQUENCIES,
                                      r.answers.frequency
                                    ).toLowerCase()}`
                                  : "—"}
                              </span>
                              <StatusTag status={r.status} />
                            </button>
                            {isOpen && (
                              <RegistrationDetail
                                key={r.status}
                                registration={r}
                                quota={quota}
                                onChange={updateRow}
                              />
                            )}
                          </li>
                        );
                      })}
                    </ul>
                  </div>
                )}
              </section>
            </div>
          )}
        </main>
      </div>
    </div>
  );
}

// Re-export platform helper for potential consumers.
export { platformLabel };
