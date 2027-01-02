import "server-only";

import { FieldValue, Timestamp } from "firebase-admin/firestore";

import {
  defaultFeatureFlagConfig,
  defaultFeatureFlags,
  FEATURE_FLAG_CATALOG,
  VALID_FLAG_MODES,
  type FeatureFlagConfig,
  type FeatureFlagMap,
  type FeatureFlagMode,
} from "@/lib/featureFlags";
import { isStorageReady } from "./config";
import { db } from "./firebase";
import { Problem } from "./problem";

const DOC_COLLECTION = "config";
const DOC_ID = "featureFlags";

function normalizeFlags(raw: unknown): FeatureFlagMap {
  const defaults = defaultFeatureFlags();
  if (typeof raw !== "object" || raw === null || Array.isArray(raw)) {
    return defaults;
  }
  const source = raw as Record<string, unknown>;
  for (const item of FEATURE_FLAG_CATALOG) {
    const candidate = source[item.key];
    if (typeof candidate === "string" && VALID_FLAG_MODES.has(candidate)) {
      defaults[item.key] = candidate as FeatureFlagMode;
    }
  }
  return defaults;
}

export async function getFeatureFlagConfig(): Promise<FeatureFlagConfig> {
  if (!isStorageReady) {
    return defaultFeatureFlagConfig();
  }
  try {
    const snap = await db().collection(DOC_COLLECTION).doc(DOC_ID).get();
    if (!snap.exists) {
      return defaultFeatureFlagConfig();
    }
    const data = snap.data() ?? {};
    const updatedAt =
      data.updatedAt instanceof Timestamp ? data.updatedAt.toDate().toISOString() : null;
    return {
      closedBetaUnlockAll:
        typeof data.closedBetaUnlockAll === "boolean" ? data.closedBetaUnlockAll : true,
      flags: normalizeFlags(data.flags),
      updatedAt,
      updatedBy: typeof data.updatedBy === "string" ? data.updatedBy : null,
    };
  } catch (error) {
    console.error("[feature-flags] failed to read config", (error as { code?: unknown })?.code);
    return defaultFeatureFlagConfig();
  }
}

export async function saveFeatureFlagConfig(
  input: {
    closedBetaUnlockAll: unknown;
    flags: unknown;
  },
  admin: { uid: string; email: string }
): Promise<FeatureFlagConfig> {
  if (typeof input.closedBetaUnlockAll !== "boolean") {
    throw new Problem(400, "Status buka semua fitur Closed Beta harus berupa boolean.");
  }
  if (typeof input.flags !== "object" || input.flags === null || Array.isArray(input.flags)) {
    throw new Problem(400, "Daftar feature flag tidak valid.");
  }

  const rawFlags = input.flags as Record<string, unknown>;
  const cleanFlags = defaultFeatureFlags();
  for (const item of FEATURE_FLAG_CATALOG) {
    const val = rawFlags[item.key];
    if (val === undefined) continue;
    if (typeof val !== "string" || !VALID_FLAG_MODES.has(val)) {
      throw new Problem(400, `Mode untuk ${item.title} tidak dikenali.`);
    }
    cleanFlags[item.key] = val as FeatureFlagMode;
  }

  if (!isStorageReady) {
    return {
      closedBetaUnlockAll: input.closedBetaUnlockAll,
      flags: cleanFlags,
      updatedAt: new Date().toISOString(),
      updatedBy: admin.email,
    };
  }

  const now = new Date();
  const ref = db().collection(DOC_COLLECTION).doc(DOC_ID);
  const auditRef = db().collection("audit").doc();

  const batch = db().batch();
  batch.set(
    ref,
    {
      closedBetaUnlockAll: input.closedBetaUnlockAll,
      flags: cleanFlags,
      updatedAt: FieldValue.serverTimestamp(),
      updatedBy: admin.email,
      updatedByUid: admin.uid,
    },
    { merge: true }
  );
  batch.set(auditRef, {
    action: "feature_flags_updated",
    actorUid: admin.uid,
    actorEmail: admin.email,
    closedBetaUnlockAll: input.closedBetaUnlockAll,
    flags: cleanFlags,
    createdAt: FieldValue.serverTimestamp(),
  });
  await batch.commit();

  return {
    closedBetaUnlockAll: input.closedBetaUnlockAll,
    flags: cleanFlags,
    updatedAt: now.toISOString(),
    updatedBy: admin.email,
  };
}
