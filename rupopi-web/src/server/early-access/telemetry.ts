import "server-only";

import { FieldValue, Timestamp } from "firebase-admin/firestore";

import { db } from "./firebase";
import { Problem } from "./problem";

const DAY_MS = 86_400_000;
const WIB_OFFSET_MS = 7 * 3_600_000;
const TELEMETRY_RETENTION_DAYS = 60;

export const ALLOWED_EVENTS = new Set([
  // Acquisition
  "early_access_registered",
  "invitation_accepted",
  "account_activated",
  // Activation
  "onboarding_started",
  "onboarding_completed",
  "initial_wallet_setup_completed",
  "first_transaction_created",
  "wallet_setup_started",
  "wallet_selection_completed",
  "wallet_balance_setup_completed",
  "wallet_setup_skipped",
  "wallet_setup_completed",
  "balance_scan_completed",
  // Core engagement
  "session_started",
  "transaction_created",
  "receipt_scan_completed",
  "voice_recording_completed",
  "transaction_creation_failed",
  // Feature adoption
  "budget_created",
  "saving_goal_created",
  "safe_to_spend_viewed",
  "purchase_simulation_completed",
  "shared_wallet_created",
  "financial_insight_viewed",
  // Retention & reliability
  "app_opened",
  "sync_failed",
  "feature_error",
  "fatal_error",
]);

const ALLOWED_PLATFORMS = new Set([
  "android_native",
  "ios_native",
  "pwa_ios",
  "pwa_android",
  "pwa_desktop",
  "pwa_other",
  "other_native",
]);

const ALLOWED_PARAM_KEYS = new Set([
  "source",
  "wallet_count",
  "filled_count",
  "step",
  "duration_bucket",
  "outcome",
  "image_count",
  "read_count",
  "cohort",
  "method",
  "error_code",
  "feature",
  "mode",
  "corrected",
  "module",
]);

const SAFE_TOKEN_RE = /^[a-zA-Z0-9_.-]{1,40}$/;
const RESEARCH_ID_RE = /^[a-zA-Z0-9_-]{6,48}$/;

export interface BetaTargets {
  onboardingPct: number;
  firstTransactionPct: number;
  d1RetentionPct: number;
  d7RetentionPct: number;
  d14RetentionPct: number;
  maxConfirmedIncidents: number;
}

export const DEFAULT_BETA_TARGETS: BetaTargets = {
  onboardingPct: 80,
  firstTransactionPct: 70,
  d1RetentionPct: 60,
  d7RetentionPct: 40,
  d14RetentionPct: 30,
  maxConfirmedIncidents: 0,
};

export interface RetentionWindowMetric {
  day: 1 | 7 | 14;
  retained: number;
  eligible: number;
  ratePct: number | null;
}

export interface FeatureAdoptionItem {
  key: string;
  label: string;
  uniqueUsers: number;
  adoptionPct: number | null;
}

export interface ReliabilityErrorRow {
  id: string;
  event: string;
  feature: string;
  errorCode: string;
  platform: string;
  appVersion: string;
  at: number;
}

export interface TelemetryDashboardData {
  hasData: boolean;
  totalTrackedUsers: number;
  dau: number;
  wau: number;
  platformCounts: Record<string, number>;
  funnelCounts: {
    onboardingCompleted: number;
    walletSetupCompleted: number;
    firstTransaction: number;
  };
  retention: RetentionWindowMetric[];
  cohorts: {
    dateKey: string;
    size: number;
    d1: number | null;
    d7: number | null;
    d14: number | null;
  }[];
  featureAdoption: FeatureAdoptionItem[];
  reliability: {
    totalErrors: number;
    syncFailures: number;
    failedFeatureAttempts: number;
    byPlatform: Record<string, number>;
    byVersion: Record<string, number>;
    recent: ReliabilityErrorRow[];
  };
  targets: BetaTargets;
}

interface StoredResearchUser {
  platform: string;
  appVersion: string;
  firstSeenAt: Timestamp;
  lastSeenAt: Timestamp;
  activeDays: string[];
  events: string[];
  methods: string[];
}

const wibDayKey = (ms: number): string =>
  new Date(ms + WIB_OFFSET_MS).toISOString().slice(0, 10);

const dayDiff = (fromDay: string, toDay: string): number => {
  const a = Date.parse(`${fromDay}T00:00:00Z`);
  const b = Date.parse(`${toDay}T00:00:00Z`);
  return Math.round((b - a) / DAY_MS);
};

function sanitizeParams(raw: unknown): Record<string, string | number | boolean> {
  if (typeof raw !== "object" || raw === null || Array.isArray(raw)) return {};
  const clean: Record<string, string | number | boolean> = {};
  for (const [k, v] of Object.entries(raw as Record<string, unknown>)) {
    if (!ALLOWED_PARAM_KEYS.has(k)) continue;
    if (typeof v === "boolean") {
      clean[k] = v;
    } else if (typeof v === "number" && Number.isInteger(v) && v >= 0 && v <= 10000) {
      clean[k] = v;
    } else if (typeof v === "string" && SAFE_TOKEN_RE.test(v)) {
      clean[k] = v.toLowerCase();
    }
  }
  return clean;
}

/**
 * Menerima batch event telemetri bebas-PII dari klien Android/PWA.
 * Menolak nama event di luar allowlist dan selalu membuang field sensitif.
 */
export async function recordTelemetryEvents(rawEvents: unknown): Promise<{ accepted: number }> {
  if (!Array.isArray(rawEvents) || rawEvents.length === 0 || rawEvents.length > 25) {
    throw new Problem(400, "Daftar event harus berisi 1 sampai 25 item.");
  }

  const nowMs = Date.now();
  const purgeAfter = Timestamp.fromMillis(nowMs + TELEMETRY_RETENTION_DAYS * DAY_MS);
  const usersCol = db().collection("researchUsers");
  const errorsCol = db().collection("telemetryErrors");

  let accepted = 0;
  for (const item of rawEvents) {
    if (typeof item !== "object" || item === null || Array.isArray(item)) continue;
    const obj = item as Record<string, unknown>;
    const eventName = typeof obj.event === "string" ? obj.event.trim() : "";
    const platform = typeof obj.platform === "string" ? obj.platform.trim() : "";
    const researchId = typeof obj.research_id === "string" ? obj.research_id.trim() : "";
    const appVersion =
      typeof obj.app_version === "string" && SAFE_TOKEN_RE.test(obj.app_version.replace("+", "_"))
        ? obj.app_version.trim()
        : "unknown";

    if (!ALLOWED_EVENTS.has(eventName)) continue;
    if (!ALLOWED_PLATFORMS.has(platform)) continue;
    if (!RESEARCH_ID_RE.test(researchId)) continue;

    const occurredMs =
      typeof obj.occurred_at === "number" &&
      Number.isFinite(obj.occurred_at) &&
      Math.abs(nowMs - obj.occurred_at) < 14 * DAY_MS
        ? obj.occurred_at
        : nowMs;
    const dayKey = wibDayKey(occurredMs);
    const params = sanitizeParams(obj.params);

    const userRef = usersCol.doc(researchId);
    const updateData: Record<string, unknown> = {
      platform,
      appVersion,
      lastSeenAt: Timestamp.fromMillis(occurredMs),
      activeDays: FieldValue.arrayUnion(dayKey),
      events: FieldValue.arrayUnion(eventName),
      purgeAfter,
    };
    if (eventName === "transaction_created" && typeof params.method === "string") {
      updateData.methods = FieldValue.arrayUnion(params.method);
    }

    await db().runTransaction(async (tx) => {
      const snap = await tx.get(userRef);
      if (!snap.exists) {
        tx.set(userRef, {
          platform,
          appVersion,
          firstSeenAt: Timestamp.fromMillis(occurredMs),
          lastSeenAt: Timestamp.fromMillis(occurredMs),
          activeDays: [dayKey],
          events: [eventName],
          methods:
            eventName === "transaction_created" && typeof params.method === "string"
              ? [params.method]
              : [],
          purgeAfter,
        });
      } else {
        tx.update(userRef, updateData);
      }
    });

    if (
      eventName === "sync_failed" ||
      eventName === "feature_error" ||
      eventName === "fatal_error" ||
      eventName === "transaction_creation_failed"
    ) {
      await errorsCol.add({
        researchId,
        event: eventName,
        feature: typeof params.feature === "string" ? params.feature : typeof params.method === "string" ? params.method : "app",
        errorCode: typeof params.error_code === "string" ? params.error_code : "unknown",
        platform,
        appVersion,
        at: Timestamp.fromMillis(occurredMs),
        purgeAfter,
      });
    }

    accepted++;
  }

  return { accepted };
}

/**
 * Menghapus rekaman telemetri pseudonim berdasarkan `researchId` lokal saat
 * pengguna menghapus akun dari dalam aplikasi.
 */
export async function deleteResearchUserById(researchId: string): Promise<boolean> {
  const clean = researchId.trim();
  if (!RESEARCH_ID_RE.test(clean)) return false;
  const ref = db().collection("researchUsers").doc(clean);
  const errors = db().collection("telemetryErrors").where("researchId", "==", clean);
  let deleted = false;
  while (true) {
    const page = await errors.limit(350).get();
    if (page.empty) break;
    const batch = db().batch();
    page.docs.forEach((doc) => batch.delete(doc.ref));
    await batch.commit();
    deleted = true;
  }
  if (!(await ref.get()).exists) return deleted;
  await ref.delete();
  return true;
}

/**
 * Membersihkan dokumen `researchUsers` dan `telemetryErrors` yang melewati
 * batas masa simpan 60 hari (`purgeAfter <= now`). Dipanggil oleh `purgeExpired`.
 */
export async function purgeExpiredTelemetry(
  now: Timestamp
): Promise<{ researchUsers: number; telemetryErrors: number }> {
  const deleteDue = async (colName: string): Promise<number> => {
    const due = await db().collection(colName).where("purgeAfter", "<=", now).limit(400).get();
    if (due.empty) return 0;
    const batch = db().batch();
    due.docs.forEach((doc) => batch.delete(doc.ref));
    await batch.commit();
    return due.size;
  };
  const [researchUsers, telemetryErrors] = await Promise.all([
    deleteDue("researchUsers"),
    deleteDue("telemetryErrors"),
  ]);
  return { researchUsers, telemetryErrors };
}

export async function getBetaTargets(): Promise<BetaTargets> {
  const snap = await db().collection("settings").doc("betaTargets").get();
  if (!snap.exists) return DEFAULT_BETA_TARGETS;
  const d = snap.data() as Partial<BetaTargets>;
  return {
    onboardingPct: typeof d.onboardingPct === "number" ? d.onboardingPct : DEFAULT_BETA_TARGETS.onboardingPct,
    firstTransactionPct:
      typeof d.firstTransactionPct === "number" ? d.firstTransactionPct : DEFAULT_BETA_TARGETS.firstTransactionPct,
    d1RetentionPct: typeof d.d1RetentionPct === "number" ? d.d1RetentionPct : DEFAULT_BETA_TARGETS.d1RetentionPct,
    d7RetentionPct: typeof d.d7RetentionPct === "number" ? d.d7RetentionPct : DEFAULT_BETA_TARGETS.d7RetentionPct,
    d14RetentionPct: typeof d.d14RetentionPct === "number" ? d.d14RetentionPct : DEFAULT_BETA_TARGETS.d14RetentionPct,
    maxConfirmedIncidents:
      typeof d.maxConfirmedIncidents === "number" ? d.maxConfirmedIncidents : DEFAULT_BETA_TARGETS.maxConfirmedIncidents,
  };
}

export async function saveBetaTargets(next: BetaTargets): Promise<BetaTargets> {
  const fields: (keyof BetaTargets)[] = [
    "onboardingPct",
    "firstTransactionPct",
    "d1RetentionPct",
    "d7RetentionPct",
    "d14RetentionPct",
    "maxConfirmedIncidents",
  ];
  for (const key of fields) {
    const val = next[key];
    const max = key === "maxConfirmedIncidents" ? 50 : 100;
    if (typeof val !== "number" || !Number.isInteger(val) || val < 0 || val > max) {
      throw new Problem(400, `Nilai target ${key} harus bilangan bulat 0..${max}.`);
    }
  }
  await db().collection("settings").doc("betaTargets").set({
    ...next,
    updatedAt: FieldValue.serverTimestamp(),
  });
  return next;
}

export async function getControlCenterTelemetry(): Promise<TelemetryDashboardData> {
  const [usersSnap, errorsSnap, targets] = await Promise.all([
    db().collection("researchUsers").limit(500).get(),
    db().collection("telemetryErrors").orderBy("at", "desc").limit(100).get(),
    getBetaTargets(),
  ]);

  const users = usersSnap.docs.map((d) => d.data() as StoredResearchUser);
  const nowMs = Date.now();
  const todayKey = wibDayKey(nowMs);

  const platformCounts: Record<string, number> = {};
  let dau = 0;
  let wau = 0;
  let onboardingCompleted = 0;
  let walletSetupCompleted = 0;
  let firstTransaction = 0;

  const featureMap: { key: string; label: string; match: (u: StoredResearchUser) => boolean }[] = [
    { key: "manual", label: "Catat Manual", match: (u) => (u.methods ?? []).includes("manual") },
    {
      key: "receipt",
      label: "Scan Struk",
      match: (u) => (u.methods ?? []).includes("receipt") || (u.events ?? []).includes("receipt_scan_completed"),
    },
    {
      key: "voice",
      label: "Catat Suara",
      match: (u) => (u.methods ?? []).includes("voice") || (u.events ?? []).includes("voice_recording_completed"),
    },
    { key: "budget", label: "Budget Bulanan", match: (u) => (u.events ?? []).includes("budget_created") },
    { key: "savings", label: "Target Tabungan", match: (u) => (u.events ?? []).includes("saving_goal_created") },
    { key: "safe", label: "Sisa Aman", match: (u) => (u.events ?? []).includes("safe_to_spend_viewed") },
    { key: "try", label: "Coba Dulu", match: (u) => (u.events ?? []).includes("purchase_simulation_completed") },
    { key: "shared", label: "Dompet Bersama", match: (u) => (u.events ?? []).includes("shared_wallet_created") },
    { key: "insight", label: "Insight Keuangan", match: (u) => (u.events ?? []).includes("financial_insight_viewed") },
  ];

  const cohortBuckets = new Map<string, StoredResearchUser[]>();

  for (const u of users) {
    platformCounts[u.platform] = (platformCounts[u.platform] ?? 0) + 1;
    const days = u.activeDays ?? [];
    if (days.includes(todayKey)) dau++;
    if (days.some((d) => dayDiff(d, todayKey) >= 0 && dayDiff(d, todayKey) < 7)) wau++;

    const ev = u.events ?? [];
    if (ev.includes("onboarding_completed")) onboardingCompleted++;
    if (ev.includes("initial_wallet_setup_completed") || ev.includes("wallet_setup_completed")) {
      walletSetupCompleted++;
    }
    if (ev.includes("first_transaction_created") || ev.includes("transaction_created")) {
      firstTransaction++;
    }

    const firstDay = wibDayKey(u.firstSeenAt?.toMillis() ?? nowMs);
    const list = cohortBuckets.get(firstDay) ?? [];
    list.push(u);
    cohortBuckets.set(firstDay, list);
  }

  const calcRetention = (day: 1 | 7 | 14): RetentionWindowMetric => {
    let eligible = 0;
    let retained = 0;
    for (const u of users) {
      const firstDay = wibDayKey(u.firstSeenAt?.toMillis() ?? nowMs);
      if (dayDiff(firstDay, todayKey) < day) continue;
      eligible++;
      if ((u.activeDays ?? []).some((d) => dayDiff(firstDay, d) === day)) {
        retained++;
      }
    }
    return {
      day,
      retained,
      eligible,
      ratePct: eligible > 0 ? Math.round((retained / eligible) * 100) : null,
    };
  };

  const cohorts = [...cohortBuckets.entries()]
    .sort(([a], [b]) => b.localeCompare(a))
    .slice(0, 14)
    .map(([dateKey, group]) => {
      const age = dayDiff(dateKey, todayKey);
      const pctAt = (targetDay: number): number | null => {
        if (age < targetDay) return null;
        const hit = group.filter((u) => (u.activeDays ?? []).some((d) => dayDiff(dateKey, d) === targetDay)).length;
        return Math.round((hit / group.length) * 100);
      };
      return { dateKey, size: group.length, d1: pctAt(1), d7: pctAt(7), d14: pctAt(14) };
    });

  const denom = users.length;
  const featureAdoption: FeatureAdoptionItem[] = featureMap.map((f) => {
    const uniqueUsers = users.filter(f.match).length;
    return {
      key: f.key,
      label: f.label,
      uniqueUsers,
      adoptionPct: denom > 0 ? Math.round((uniqueUsers / denom) * 100) : null,
    };
  });

  const recent: ReliabilityErrorRow[] = [];
  let syncFailures = 0;
  let failedFeatureAttempts = 0;
  const byPlatform: Record<string, number> = {};
  const byVersion: Record<string, number> = {};

  for (const doc of errorsSnap.docs) {
    const d = doc.data();
    const ev = String(d.event ?? "feature_error");
    const plat = String(d.platform ?? "unknown");
    const ver = String(d.appVersion ?? "unknown");
    if (ev === "sync_failed") syncFailures++;
    if (ev === "transaction_creation_failed" || ev === "feature_error") failedFeatureAttempts++;
    byPlatform[plat] = (byPlatform[plat] ?? 0) + 1;
    byVersion[ver] = (byVersion[ver] ?? 0) + 1;
    if (recent.length < 25) {
      recent.push({
        id: doc.id,
        event: ev,
        feature: String(d.feature ?? "app"),
        errorCode: String(d.errorCode ?? "unknown"),
        platform: plat,
        appVersion: ver,
        at: (d.at as Timestamp | undefined)?.toMillis() ?? nowMs,
      });
    }
  }

  return {
    hasData: users.length > 0 || errorsSnap.size > 0,
    totalTrackedUsers: users.length,
    dau,
    wau,
    platformCounts,
    funnelCounts: { onboardingCompleted, walletSetupCompleted, firstTransaction },
    retention: [calcRetention(1), calcRetention(7), calcRetention(14)],
    cohorts,
    featureAdoption,
    reliability: {
      totalErrors: errorsSnap.size,
      syncFailures,
      failedFeatureAttempts,
      byPlatform,
      byVersion,
      recent,
    },
    targets,
  };
}
