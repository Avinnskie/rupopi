"use client";

import React, { useMemo, useState } from "react";
import { useRouter } from "next/navigation";
import { Search } from "lucide-react";

import { ThemeToggle } from "@/components/atoms";
import { RupiMascot } from "@/components/landing/RupiMascot";
import { HEADING } from "@/components/landing/styles";
import { AdminFeatureFlagsPanel, ControlCenterInsights } from "@/components/organisms";
import { ApiError, post } from "@/lib/early-access/client";
import type { FeatureFlagConfig } from "@/lib/featureFlags";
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
import type { DeletionRequestRow, UxResearchItem } from "@/server/early-access/research";
import type { TelemetryDashboardData } from "@/server/early-access/telemetry";
import { QuotaPanel } from "./QuotaPanel";
import { RegistrationDetail } from "./RegistrationDetail";
import { StatusTag } from "./StatusTag";

type DashboardTab = "beta" | "flags" | "overview" | "retention" | "reliability";

const DASHBOARD_TABS: readonly { value: DashboardTab; label: string }[] = [
  { value: "beta", label: "Manajemen Beta" },
  { value: "flags", label: "Feature Flag" },
  { value: "overview", label: "Ringkasan & Funnel" },
  { value: "retention", label: "Retensi & Target" },
  { value: "reliability", label: "Reliabilitas & Riset UX" },
];

interface ControlCenterProps {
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

const MODE = { open: "Pendaftaran dibuka", trial: "Mode percobaan", closed: "Pendaftaran ditutup" };

function Filter({
  label,
  choices,
  value,
  onChange,
}: Readonly<{ label: string; choices: readonly Choice[]; value: string; onChange: (value: string) => void }>) {
  return (
    <select
      aria-label={label}
      value={value}
      onChange={(e) => onChange(e.target.value)}
      className={`min-h-11 w-full rounded-full px-4 text-[15px] font-semibold focus:outline-3 focus:outline-ink-main tab:w-auto tab:max-w-[220px] ${value ? "bg-rupi text-night" : "bg-card text-ink-main"}`}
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

export function ControlCenter({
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
}: Readonly<ControlCenterProps>) {
  const router = useRouter();
  const [activeTab, setActiveTab] = useState<DashboardTab>("beta");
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

  const needle = query.trim().toLowerCase();
  const shown = rows.filter(
    (r) =>
      // Yang sedang dibuka tetap tampil walau statusnya baru saja berubah
      r.id === openId ||
      ((!status || r.status === status) &&
        (!platform || r.answers?.platform === platform) &&
        (!method || r.answers?.method === method) &&
        (!frequency || r.answers?.frequency === frequency) &&
        (!cohort || r.cohort === cohort) &&
        (!needle || r.email.includes(needle) || r.nickname.toLowerCase().includes(needle)))
  );

  const update = (id: string, registration: AdminRegistration | null, nextQuota: Quota) => {
    setRows((all) => (registration ? all.map((r) => (r.id === id ? registration : r)) : all.filter((r) => r.id !== id)));
    setQuota(nextQuota);
  };

  const signOut = async () => {
    try {
      await post("/api/admin/session/", {}, "DELETE");
    } catch (e) {
      if (!(e instanceof ApiError)) throw e;
    }
    router.refresh();
  };

  return (
    <div className="mx-auto flex max-w-[1180px] flex-col gap-8 px-gutter pb-20 pt-[max(20px,env(safe-area-inset-top,0px))]">
      <header className="flex flex-wrap items-center justify-between gap-x-6 gap-y-3">
        <div className={`${HEADING} flex items-center gap-2.5 text-[23px]`}>
          <RupiMascot className="w-[38px]" />
          Control Center
        </div>
        <div className="flex items-center gap-3 text-[15px]">
          <span className="hidden text-ink-soft tab:inline">{email}</span>
          <ThemeToggle variant="surface" />
          <button type="button" onClick={signOut} className="min-h-11 cursor-pointer rounded-full bg-card px-5 font-semibold text-ink-main">
            Keluar
          </button>
        </div>
      </header>

      <div>
        <h1 className={`${HEADING} text-[clamp(2.4rem,6vw,4rem)]`}>Early Access</h1>
        <p className="mt-3 text-[16px] text-ink-soft">
          <strong className="text-ink-main">{MODE[mode]}.</strong>{" "}
          {mode === "closed" && missing.length > 0 && `Yang belum: ${missing.join(", ")}.`}
          {mode === "trial" && "Isinya data contoh, bukan pendaftar sungguhan."}
        </p>
      </div>

      <nav aria-label="Modul Control Center" className="-mx-gutter overflow-x-auto px-gutter no-scrollbar">
        <div className="flex w-max gap-2 py-1">
          {DASHBOARD_TABS.map((t) => (
            <button
              key={t.value}
              type="button"
              aria-pressed={activeTab === t.value}
              onClick={() => setActiveTab(t.value)}
              className={`min-h-11 cursor-pointer whitespace-nowrap rounded-full px-4 text-[15px] font-semibold ${activeTab === t.value ? "bg-rupi text-night" : "bg-card text-ink-main"}`}
            >
              {t.label}
            </button>
          ))}
        </div>
      </nav>

      {activeTab === "flags" ? (
        <AdminFeatureFlagsPanel initialConfig={initialFeatureFlags} />
      ) : activeTab !== "beta" ? (
        <ControlCenterInsights
          tab={activeTab}
          registrations={rows}
          quota={quota}
          telemetry={telemetry}
          initialResearch={initialResearch}
          deletionRequests={deletionRequests}
          financeBridgeReady={financeBridgeReady}
        />
      ) : (
        <>
      <QuotaPanel quota={quota} onChange={setQuota} />

      <section aria-label="Pendaftar" className="flex flex-col gap-4">
        <div className="-mx-gutter overflow-x-auto px-gutter no-scrollbar">
          <div className="flex w-max gap-1 py-1">
            {[{ value: "", label: "Semua" }, ...STATUSES].map((s) => (
              <button
                key={s.value}
                type="button"
                aria-pressed={status === s.value}
                onClick={() => {
                  setStatus(s.value as Status | "");
                  setOpenId(null);
                }}
                className={`min-h-11 cursor-pointer whitespace-nowrap rounded-full px-3.5 text-[15px] font-semibold ${status === s.value ? "bg-ink-fill text-white" : "bg-card text-ink-main"}`}
              >
                {s.label} <span className="font-medium opacity-65">{counts.get(s.value) ?? 0}</span>
              </button>
            ))}
          </div>
        </div>

        <div className="grid grid-cols-2 gap-2 tab:flex tab:flex-wrap">
          <Filter label="Semua HP" choices={PLATFORMS} value={platform} onChange={setPlatform} />
          <Filter label="Semua cara mencatat" choices={METHODS} value={method} onChange={setMethod} />
          <Filter label="Semua frekuensi" choices={FREQUENCIES} value={frequency} onChange={setFrequency} />
          <Filter label="Semua batch" choices={COHORTS} value={cohort} onChange={setCohort} />
          <label className="relative col-span-2 flex-1 tab:min-w-[220px]">
            <Search className="pointer-events-none absolute left-4 top-1/2 size-4 -translate-y-1/2 text-ink-soft" aria-hidden />
            <input
              type="search"
              value={query}
              onChange={(e) => setQuery(e.target.value)}
              placeholder="Cari email atau nama"
              aria-label="Cari email atau nama"
              className="min-h-11 w-full rounded-full bg-card pl-10 pr-4 text-[15px] font-medium text-ink-main placeholder:text-ink-soft focus:outline-3 focus:outline-ink-main"
            />
          </label>
        </div>

        {isCapped && (
          <p className="text-[15px] font-semibold">Hanya 1.000 pendaftar terbaru yang tampil di sini.</p>
        )}

        {shown.length === 0 ? (
          <p className="rounded-[24px] bg-card px-6 py-12 text-center text-[16px] text-ink-soft">
            {rows.length === 0 ? "Belum ada yang mendaftar." : "Tidak ada yang cocok dengan filter ini."}
          </p>
        ) : (
          <ul className="flex flex-col overflow-hidden rounded-[24px] bg-card">
            {shown.map((r) => {
              const isOpen = r.id === openId;
              return (
                <li key={r.id} className="border-t border-line first:border-t-0">
                  <button
                    type="button"
                    aria-expanded={isOpen}
                    onClick={() => setOpenId(isOpen ? null : r.id)}
                    className="grid w-full cursor-pointer grid-cols-[1fr_auto] items-center gap-x-4 gap-y-1 px-5 py-4 text-left focus-visible:!-outline-offset-4 desk:grid-cols-[2fr_1fr_2fr_140px] desk:px-7"
                  >
                    <span className="min-w-0">
                      <span className="block truncate text-[17px] font-bold">
                        {r.isErased ? "Data sudah dihapus" : r.nickname || "Tanpa nama"}
                      </span>
                      <span className="block truncate text-[15px] text-ink-soft">{r.email}</span>
                    </span>
                    <span className="text-[15px] max-desk:order-3">
                      {r.answers ? labelOf(PLATFORMS, r.answers.platform) : ""}
                      {r.cohort && <span className="text-ink-soft">, {labelOf(COHORTS, r.cohort)}</span>}
                    </span>
                    <span className="text-[15px] text-ink-soft max-desk:order-4 max-desk:col-span-2">
                      {r.answers &&
                        `${labelOf(METHODS, r.answers.method)}, ${labelOf(FREQUENCIES, r.answers.frequency).toLowerCase()}`}
                    </span>
                    <StatusTag status={r.status} />
                  </button>
                  {isOpen && <RegistrationDetail key={r.status} registration={r} quota={quota} onChange={update} />}
                </li>
              );
            })}
          </ul>
        )}
      </section>
        </>
      )}
    </div>
  );
}
