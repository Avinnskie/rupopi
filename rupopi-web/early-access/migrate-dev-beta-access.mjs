#!/usr/bin/env node
/**
 * Explicit, dry-run-by-default migration script to provision `/beta_access/{uid}`
 * and Firebase Auth custom claims for approved existing development accounts
 * BEFORE deploying closed-beta `firestore.rules` to production (`sakuflow-42219`).
 *
 * Usage (dry-run — safe, makes zero writes):
 *   node early-access/migrate-dev-beta-access.mjs --emails=dev@example.com --cohort=internal_dev
 *
 * Usage (apply — requires explicit --apply flag):
 *   node early-access/migrate-dev-beta-access.mjs --emails=dev@example.com --cohort=internal_dev --apply
 *
 * Environment variables required (from server env, NEVER commit):
 *   FINANCE_ADMIN_PROJECT_ID
 *   FINANCE_ADMIN_CLIENT_EMAIL
 *   FINANCE_ADMIN_PRIVATE_KEY
 *   (or FIRESTORE_EMULATOR_HOST + FIREBASE_AUTH_EMULATOR_HOST for emulator dry-run)
 */

import { cert, getApps, initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import { FieldValue, getFirestore } from "firebase-admin/firestore";

function parseArgs(argv) {
  const args = { emails: [], uids: [], cohort: "internal_dev", apply: false };
  for (const raw of argv.slice(2)) {
    if (raw === "--apply") {
      args.apply = true;
    } else if (raw.startsWith("--emails=")) {
      args.emails = raw
        .slice("--emails=".length)
        .split(",")
        .map((v) => v.trim().toLowerCase())
        .filter(Boolean);
    } else if (raw.startsWith("--uids=")) {
      args.uids = raw
        .slice("--uids=".length)
        .split(",")
        .map((v) => v.trim())
        .filter(Boolean);
    } else if (raw.startsWith("--cohort=")) {
      args.cohort = raw.slice("--cohort=".length).trim() || "internal_dev";
    }
  }
  return args;
}

function initFinanceApp() {
  const existing = getApps().find((app) => app.name === "finance-migration");
  if (existing) return existing;

  const projectId =
    process.env.FINANCE_ADMIN_PROJECT_ID?.trim() ||
    process.env.GCLOUD_PROJECT?.trim();
  const isEmulator = Boolean(
    process.env.FIRESTORE_EMULATOR_HOST || process.env.FIREBASE_AUTH_EMULATOR_HOST,
  );

  if (isEmulator) {
    return initializeApp(
      { projectId: projectId || "demo-rupopi" },
      "finance-migration",
    );
  }

  const clientEmail = process.env.FINANCE_ADMIN_CLIENT_EMAIL?.trim();
  const privateKey = process.env.FINANCE_ADMIN_PRIVATE_KEY?.replace(/\\n/g, "\n");
  if (!projectId || !clientEmail || !privateKey) {
    throw new Error(
      "Missing FINANCE_ADMIN_PROJECT_ID, FINANCE_ADMIN_CLIENT_EMAIL, or FINANCE_ADMIN_PRIVATE_KEY.",
    );
  }
  return initializeApp(
    {
      credential: cert({ projectId, clientEmail, privateKey }),
      projectId,
    },
    "finance-migration",
  );
}

async function main() {
  const args = parseArgs(process.argv);
  if (args.emails.length === 0 && args.uids.length === 0) {
    console.error(
      "Usage: node early-access/migrate-dev-beta-access.mjs --emails=a@b.com [--uids=uid1] [--cohort=internal_dev] [--apply]",
    );
    process.exit(1);
  }

  const app = initFinanceApp();
  const auth = getAuth(app);
  const db = getFirestore(app);

  const targets = new Map();
  for (const email of args.emails) {
    const user = await auth.getUserByEmail(email);
    targets.set(user.uid, user);
  }
  for (const uid of args.uids) {
    const user = await auth.getUser(uid);
    targets.set(user.uid, user);
  }

  console.log(
    `Mode: ${args.apply ? "APPLY (writes enabled)" : "DRY-RUN (no writes)"} | Accounts: ${targets.size} | Cohort: ${args.cohort}`,
  );

  for (const [uid, user] of targets.entries()) {
    const docRef = db.collection("beta_access").doc(uid);
    const existingSnap = await docRef.get();
    const existingClaims = user.customClaims || {};

    // Explicit internal account exception. Never migrate a participant
    // entitlement or reactivate a suspended, revoked, or deleting account.
    if (existingSnap.exists &&
        (existingSnap.get("status") !== "active" ||
         !String(existingSnap.get("registrationId")).startsWith("migration_"))) {
      throw new Error("Existing participant or inactive entitlement. Review manually.");
    }
    const nextDoc = {
      status: "active",
      cohort: args.cohort,
      registrationId: `migration_${uid.slice(0, 12)}`,
      maxDevices: 1,
      internalDev: true,
      updatedAt: FieldValue.serverTimestamp(),
      ...(existingSnap.exists ? {} : { createdAt: FieldValue.serverTimestamp() }),
    };

    const nextClaims = {
      ...existingClaims,
      betaAccess: "active",
      betaCohort: args.cohort,
    };

    console.log(
      `- uid=${uid.slice(0, 8)}... existingBetaDoc=${existingSnap.exists} -> status=active cohort=${args.cohort}`,
    );

    if (args.apply) {
      await docRef.set(nextDoc, { merge: true });
      await auth.setCustomUserClaims(uid, nextClaims);
    }
  }

  console.log(
    args.apply
      ? "Migration applied successfully. Existing accounts can now refresh tokens and pass closed-beta Firestore Rules."
      : "Dry-run completed. Re-run with --apply when ready to write to the target Firebase project.",
  );
}

main().catch((err) => {
  console.error("Migration error:", err instanceof Error ? err.message : err);
  process.exit(1);
});
