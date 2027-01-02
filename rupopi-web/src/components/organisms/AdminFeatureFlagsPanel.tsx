"use client";

import React, { useMemo, useState } from "react";
import { RotateCcw, Save, ShieldCheck, Sparkles } from "lucide-react";

import { ApiError, post } from "@/lib/early-access/client";
import {
  defaultFeatureFlags,
  FEATURE_FLAG_CATALOG,
  FEATURE_FLAG_MODES,
  type FeatureFlagConfig,
  type FeatureFlagMode,
  type RupopiFeatureKey,
} from "@/lib/featureFlags";

interface AdminFeatureFlagsPanelProps {
  initialConfig: FeatureFlagConfig;
}

export function AdminFeatureFlagsPanel({
  initialConfig,
}: Readonly<AdminFeatureFlagsPanelProps>) {
  const [savedConfig, setSavedConfig] = useState<FeatureFlagConfig>(initialConfig);
  const [closedBetaUnlockAll, setClosedBetaUnlockAll] = useState<boolean>(
    initialConfig.closedBetaUnlockAll
  );
  const [flags, setFlags] = useState(initialConfig.flags);
  const [saving, setSaving] = useState(false);
  const [feedback, setFeedback] = useState<{ kind: "ok" | "error"; text: string } | null>(null);

  const isDirty = useMemo(() => {
    if (closedBetaUnlockAll !== savedConfig.closedBetaUnlockAll) return true;
    return FEATURE_FLAG_CATALOG.some((item) => flags[item.key] !== savedConfig.flags[item.key]);
  }, [closedBetaUnlockAll, flags, savedConfig]);

  const counts = useMemo(() => {
    let openForFree = 0;
    let proGated = 0;
    let disabled = 0;
    for (const item of FEATURE_FLAG_CATALOG) {
      const mode = flags[item.key];
      if (mode === "off") {
        disabled++;
      } else if (mode === "freeForAll" || closedBetaUnlockAll) {
        openForFree++;
      } else {
        proGated++;
      }
    }
    return { openForFree, proGated, disabled };
  }, [closedBetaUnlockAll, flags]);

  const setFlagMode = (key: RupopiFeatureKey, mode: FeatureFlagMode) => {
    setFeedback(null);
    setFlags((prev) => ({ ...prev, [key]: mode }));
  };

  const resetDefaults = () => {
    setFeedback(null);
    setClosedBetaUnlockAll(true);
    setFlags(defaultFeatureFlags());
  };

  const save = async () => {
    setSaving(true);
    setFeedback(null);
    try {
      const res = await post<{ ok: boolean; config: FeatureFlagConfig }>(
        "/api/cica/feature-flags/",
        {
          closedBetaUnlockAll,
          flags,
        }
      );
      setSavedConfig(res.config);
      setClosedBetaUnlockAll(res.config.closedBetaUnlockAll);
      setFlags(res.config.flags);
      setFeedback({
        kind: "ok",
        text: "Perubahan feature flag tersimpan. Aplikasi Android & PWA akan menyinkronkan otomatis.",
      });
    } catch (error) {
      const message =
        error instanceof ApiError
          ? error.message
          : "Gagal menyimpan feature flag. Coba lagi sebentar.";
      setFeedback({ kind: "error", text: message });
    } finally {
      setSaving(false);
    }
  };

  const renderBadge = (mode: FeatureFlagMode) => {
    if (mode === "off") {
      return (
        <span className="rounded-full bg-mist px-2.5 py-1 text-[12px] font-bold text-ink-soft">
          Nonaktif
        </span>
      );
    }
    if (mode === "freeForAll") {
      return (
        <span className="rounded-full bg-emerald-500/15 px-2.5 py-1 text-[12px] font-bold text-emerald-700 dark:text-emerald-300">
          Gratis Semua
        </span>
      );
    }
    if (closedBetaUnlockAll) {
      return (
        <span className="rounded-full bg-rupi/25 px-2.5 py-1 text-[12px] font-bold text-ink-main">
          Terbuka (Beta)
        </span>
      );
    }
    return (
      <span className="rounded-full bg-amber-500/20 px-2.5 py-1 text-[12px] font-bold text-amber-800 dark:text-amber-300">
        Terkunci {mode === "proOnly" ? "Pro" : "Beta"}
      </span>
    );
  };

  return (
    <section aria-label="Pengaturan Feature Flag" className="flex flex-col gap-6">
      {/* Kartu master switch & ringkasan */}
      <div className="rounded-[20px] border border-line bg-card p-5 tab:p-6">
        <div className="flex flex-col justify-between gap-5 tab:flex-row tab:items-center">
          <div className="space-y-1.5">
            <div className="inline-flex items-center gap-1.5 rounded-full bg-rupi/25 px-3 py-1 text-[12px] font-bold text-ink-main">
              <ShieldCheck className="size-3.5" aria-hidden />
              Khusus Admin Control Center
            </div>
            <h2 className="text-[22px] font-extrabold tracking-tight text-ink-main">
              Feature Flag & Gerbang Rupopi Pro
            </h2>
            <p className="max-w-2xl text-[14px] leading-relaxed text-ink-soft">
              Kendalikan akses fitur secara terpusat untuk seluruh aplikasi Android & PWA tanpa
              menampilkan tombol lab kepada pengguna. Aplikasi membaca snapshot read-only dari{" "}
              <code className="rounded bg-mist px-1.5 py-0.5 text-[12.5px] text-ink-main">
                /api/feature-flags/
              </code>
              .
            </p>
          </div>

          <div className="flex flex-wrap items-center gap-2.5">
            <button
              type="button"
              onClick={resetDefaults}
              disabled={saving}
              className="inline-flex min-h-11 cursor-pointer items-center gap-2 rounded-full border border-line bg-mist px-4 text-[14px] font-semibold text-ink-main disabled:opacity-50"
            >
              <RotateCcw className="size-4" aria-hidden />
              Reset Bawaan
            </button>
            <button
              type="button"
              onClick={save}
              disabled={saving || !isDirty}
              className="inline-flex min-h-11 cursor-pointer items-center gap-2 rounded-full bg-rupi px-5 text-[14px] font-bold text-night disabled:cursor-not-allowed disabled:opacity-50"
            >
              <Save className="size-4" aria-hidden />
              {saving ? "Menyimpan..." : "Simpan Perubahan"}
            </button>
          </div>
        </div>

        {/* Toggle Buka Semua Closed Beta */}
        <div className="mt-6 flex flex-col justify-between gap-4 rounded-[16px] border border-line bg-mist/50 p-4 tab:flex-row tab:items-center">
          <div>
            <div className="flex items-center gap-2">
              <Sparkles className="size-4 text-ink-main" aria-hidden />
              <span className="text-[15px] font-bold text-ink-main">
                Buka Semua Fitur Pro selama Closed Beta
              </span>
            </div>
            <p className="mt-1 text-[13px] text-ink-soft">
              Matikan sakelar ini saat rilis publik untuk langsung mengaktifkan gerbang Rupopi Pro
              pada akun Gratis tanpa perlu rebuild aplikasi.
            </p>
          </div>
          <button
            type="button"
            role="switch"
            aria-checked={closedBetaUnlockAll}
            onClick={() => {
              setFeedback(null);
              setClosedBetaUnlockAll((v) => !v);
            }}
            className={`min-h-11 shrink-0 cursor-pointer rounded-full px-5 text-[14px] font-bold transition ${
              closedBetaUnlockAll ? "bg-ink-fill text-white" : "bg-card text-ink-main ring-1 ring-line"
            }`}
          >
            {closedBetaUnlockAll ? "Aktif · Semua Terbuka" : "Mati · Gerbang Pro Aktif"}
          </button>
        </div>

        {/* Ringkasan cepat */}
        <div className="mt-4 grid grid-cols-3 gap-3 text-center">
          <div className="rounded-[14px] border border-line bg-mist/40 px-3 py-3">
            <div className="text-[22px] font-extrabold text-ink-main tabular-nums">{counts.openForFree}</div>
            <div className="text-[12px] font-medium text-ink-soft">Terbuka untuk Gratis</div>
          </div>
          <div className="rounded-[14px] border border-line bg-mist/40 px-3 py-3">
            <div className="text-[22px] font-extrabold text-ink-main tabular-nums">{counts.proGated}</div>
            <div className="text-[12px] font-medium text-ink-soft">Terkunci Pro / Beta</div>
          </div>
          <div className="rounded-[14px] border border-line bg-mist/40 px-3 py-3">
            <div className="text-[22px] font-extrabold text-ink-main tabular-nums">{counts.disabled}</div>
            <div className="text-[12px] font-medium text-ink-soft">Nonaktif</div>
          </div>
        </div>

        {feedback && (
          <p
            role="status"
            className={`mt-4 rounded-[14px] px-4 py-3 text-[13.5px] font-semibold ${
              feedback.kind === "ok"
                ? "bg-emerald-500/15 text-emerald-800 dark:text-emerald-200"
                : "bg-red-500/15 text-red-700 dark:text-red-200"
            }`}
          >
            {feedback.text}
          </p>
        )}

        {savedConfig.updatedAt && (
          <p className="mt-3 text-[12.5px] text-ink-soft">
            Terakhir diperbarui:{" "}
            <strong className="text-ink-main">
              {new Date(savedConfig.updatedAt).toLocaleString("id-ID")}
            </strong>
            {savedConfig.updatedBy ? ` oleh ${savedConfig.updatedBy}` : ""}
          </p>
        )}
      </div>

      {/* Daftar 12 fitur per kategori */}
      {(["Premium / Rupopi Pro", "Inti & Gratis"] as const).map((group) => (
        <div key={group} className="flex flex-col gap-3">
          <h3 className="px-1 text-[16px] font-extrabold text-ink-main">{group}</h3>
          <div className="grid grid-cols-1 gap-3 desk:grid-cols-2">
            {FEATURE_FLAG_CATALOG.filter((item) => item.category === group).map((item) => {
              const currentMode = flags[item.key];
              const changed = currentMode !== savedConfig.flags[item.key];
              return (
                <div
                  key={item.key}
                  className={`flex flex-col justify-between gap-4 rounded-[18px] border bg-card p-5 transition-colors ${
                    changed ? "border-rupi ring-1 ring-rupi" : "border-line"
                  }`}
                >
                  <div className="flex items-start justify-between gap-3">
                    <div className="min-w-0">
                      <div className="text-[15.5px] font-bold text-ink-main">{item.title}</div>
                      <p className="mt-1 text-[13px] leading-snug text-ink-soft">
                        {item.subtitle}
                      </p>
                    </div>
                    <div className="shrink-0">{renderBadge(currentMode)}</div>
                  </div>

                  <div className="grid grid-cols-4 gap-1.5 rounded-full bg-mist p-1">
                    {FEATURE_FLAG_MODES.map((m) => {
                      const active = currentMode === m.value;
                      return (
                        <button
                          key={m.value}
                          type="button"
                          aria-pressed={active}
                          onClick={() => setFlagMode(item.key, m.value)}
                          className={`min-h-9 cursor-pointer rounded-full text-[12.5px] font-bold transition ${
                            active
                              ? "bg-ink-fill text-white"
                              : "text-ink-soft hover:text-ink-main"
                          }`}
                        >
                          {m.label}
                        </button>
                      );
                    })}
                  </div>
                </div>
              );
            })}
          </div>
        </div>
      ))}
    </section>
  );
}
