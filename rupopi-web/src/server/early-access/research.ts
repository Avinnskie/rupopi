import "server-only";

import { FieldValue, Timestamp } from "firebase-admin/firestore";

import { emailHint, emailKey } from "./crypto";
import { db } from "./firebase";
import { Problem } from "./problem";

export type ResearchItemType = "feedback" | "interview" | "pain_point" | "bug";
export type ResearchItemStatus = "open" | "in_progress" | "resolved";
export type ResearchSeverity = "low" | "medium" | "high" | "critical";

export interface UxResearchItem {
  id: string;
  participantRef: string;
  type: ResearchItemType;
  status: ResearchItemStatus;
  severity: ResearchSeverity;
  feature: string;
  summary: string;
  notes: string;
  createdAt: number;
  updatedAt: number;
}

export interface DeletionRequestRow {
  id: string;
  emailHint: string;
  status: "pending" | "completed";
  reason: string;
  createdAt: number;
}

const VALID_TYPES: readonly ResearchItemType[] = ["feedback", "interview", "pain_point", "bug"];
const VALID_STATUSES: readonly ResearchItemStatus[] = ["open", "in_progress", "resolved"];
const VALID_SEVERITIES: readonly ResearchSeverity[] = ["low", "medium", "high", "critical"];
const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

const researchCol = () => db().collection("uxResearch");
const deletionCol = () => db().collection("deletionRequests");

export async function listUxResearch(): Promise<UxResearchItem[]> {
  const snap = await researchCol().orderBy("updatedAt", "desc").limit(100).get();
  return snap.docs.map((doc) => {
    const d = doc.data();
    return {
      id: doc.id,
      participantRef: String(d.participantRef ?? ""),
      type: (d.type as ResearchItemType) ?? "feedback",
      status: (d.status as ResearchItemStatus) ?? "open",
      severity: (d.severity as ResearchSeverity) ?? "medium",
      feature: String(d.feature ?? "general"),
      summary: String(d.summary ?? ""),
      notes: String(d.notes ?? ""),
      createdAt: (d.createdAt as Timestamp | undefined)?.toMillis() ?? Date.now(),
      updatedAt: (d.updatedAt as Timestamp | undefined)?.toMillis() ?? Date.now(),
    };
  });
}

export async function createUxResearch(
  input: Record<string, unknown>,
  actor: string
): Promise<UxResearchItem> {
  const participantRef = String(input.participantRef ?? "").trim().slice(0, 48);
  const type = String(input.type ?? "feedback") as ResearchItemType;
  const severity = String(input.severity ?? "medium") as ResearchSeverity;
  const feature = String(input.feature ?? "general").trim().slice(0, 40);
  const summary = String(input.summary ?? "").trim().slice(0, 200);
  const notes = String(input.notes ?? "").trim().slice(0, 1200);

  if (!VALID_TYPES.includes(type)) throw new Problem(400, "Tipe catatan riset tidak valid.");
  if (!VALID_SEVERITIES.includes(severity)) throw new Problem(400, "Tingkat keparahan tidak valid.");
  if (summary.length < 3) throw new Problem(400, "Ringkasan minimal 3 karakter.");

  const now = Timestamp.now();
  const ref = await researchCol().add({
    participantRef: participantRef || "anon",
    type,
    status: "open",
    severity,
    feature: feature || "general",
    summary,
    notes,
    actor,
    createdAt: now,
    updatedAt: now,
  });

  return {
    id: ref.id,
    participantRef: participantRef || "anon",
    type,
    status: "open",
    severity,
    feature: feature || "general",
    summary,
    notes,
    createdAt: now.toMillis(),
    updatedAt: now.toMillis(),
  };
}

export async function updateUxResearchStatus(id: string, status: unknown): Promise<void> {
  if (!/^[A-Za-z0-9]{15,32}$/.test(id)) throw new Problem(404, "Catatan riset tidak ditemukan.");
  if (!VALID_STATUSES.includes(status as ResearchItemStatus)) {
    throw new Problem(400, "Status riset tidak valid.");
  }
  const ref = researchCol().doc(id);
  const snap = await ref.get();
  if (!snap.exists) throw new Problem(404, "Catatan riset tidak ditemukan.");
  await ref.update({ status, updatedAt: FieldValue.serverTimestamp() });
}

/**
 * Mencatat permintaan penghapusan akun & data dari halaman publik `/hapus-akun`.
 * Tetap dapat diakses peserta yang dicabut akses betanya (hak penghapusan data).
 */
export async function submitAccountDeletionRequest(input: {
  email: string;
  reason?: string;
}): Promise<{ requestId: string }> {
  const email = input.email.trim().toLowerCase();
  if (!EMAIL_RE.test(email) || email.length > 254) {
    throw new Problem(422, "Format alamat email tidak valid.");
  }
  const reason = (input.reason ?? "").trim().slice(0, 300);
  const now = Timestamp.now();
  const ref = await deletionCol().add({
    emailHash: emailKey(email),
    emailHint: emailHint(email),
    reason: reason || "Permintaan penghapusan akun via web",
    status: "pending",
    createdAt: now,
  });
  await db().collection("auditLog").add({
    actor: "participant",
    action: "delete_request",
    registration: null,
    from: null,
    to: null,
    cohort: null,
    at: FieldValue.serverTimestamp(),
  });
  return { requestId: ref.id };
}

export async function listDeletionRequests(): Promise<DeletionRequestRow[]> {
  const snap = await deletionCol().orderBy("createdAt", "desc").limit(50).get();
  return snap.docs.map((doc) => {
    const d = doc.data();
    return {
      id: doc.id,
      emailHint: String(d.emailHint ?? ""),
      status: d.status === "completed" ? "completed" : "pending",
      reason: String(d.reason ?? ""),
      createdAt: (d.createdAt as Timestamp | undefined)?.toMillis() ?? Date.now(),
    };
  });
}
