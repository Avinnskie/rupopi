import React from "react";

import { labelOf, STATUSES, type Status } from "@/lib/early-access/options";

const TINT: Record<Status, string> = {
  pending_review: "bg-rupi text-night",
  waitlisted: "bg-tint-lemon text-ink-main",
  approved: "bg-tint-sky text-ink-main",
  invited: "bg-tint-lavender text-ink-main",
  activated: "bg-tint-mint text-ink-main",
  suspended: "bg-tint-peach text-ink-main",
  rejected: "bg-mist text-ink-soft",
  revoked: "bg-danger-bg text-danger-text",
  withdrawn: "bg-mist text-ink-soft",
};

export function StatusTag({ status }: Readonly<{ status: Status }>) {
  return (
    <span className={`justify-self-end whitespace-nowrap rounded-full px-3 py-1.5 text-[14px] font-semibold ${TINT[status]}`}>
      {labelOf(STATUSES, status)}
    </span>
  );
}
