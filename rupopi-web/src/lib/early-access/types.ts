import type { Cohort, Status } from "./options";
import type { Registration } from "./validate";

export interface Quota {
  total: number;
  capacity: Record<Cohort, number>;
  used: Record<Cohort, number>;
  /** Batas dari server yang tidak bisa dilewati dari halaman admin. */
  ceiling: number;
}

export interface AdminRegistration {
  id: string;
  isErased: boolean;
  answers: Pick<
    Registration,
    "platform" | "method" | "frequency" | "obstacles" | "features" | "commitment" | "interview"
  > | null;
  nickname: string;
  email: string;
  status: Status;
  cohort: Cohort | null;
  holdsSeat: boolean;
  isVerified: boolean;
  isLinkPending: boolean;
  hasInvitePending: boolean;
  inviteExpiresAt: number | null;
  activatedUid: string | null;
  hasActiveDevice: boolean;
  deviceRegisteredAt: number | null;
  researchConsent: boolean;
  createdAt: number;
  statusAt: number;
  purgeAfter: number | null;
}

/** Yang boleh dilihat pemegang tautan pribadi. Emailnya tidak utuh. */
export interface ParticipantView {
  nickname: string;
  emailHint: string;
  status: Status;
  isVerified: boolean;
  createdAt: number;
}

export interface AuditEntry {
  id: string;
  at: number;
  actor: string;
  action:
    | "register"
    | "duplicate"
    | "status"
    | "cohort"
    | "verification"
    | "verify"
    | "invite"
    | "redeem"
    | "device_register"
    | "device_reset"
    | "entitlement_sync"
    | "delete_request"
    | "release"
    | "erase"
    | "quota";
  registration: string | null;
  from: Status | null;
  to: Status | null;
  cohort: Cohort | null;
}
