import React from "react";

import { labelOf, STATUSES, type Status } from "@/lib/early-access/options";

const TINT: Record<Status, string> = {
  pending_review: "bg-rupi",
  waitlisted: "bg-[#FBF0D9]",
  approved: "bg-sky",
  invited: "bg-[#DCEBF8]",
  activated: "bg-grass",
  rejected: "bg-mist text-night-soft",
  revoked: "bg-[#fde7e4]",
  withdrawn: "bg-mist text-night-soft",
};

export function StatusTag({ status }: Readonly<{ status: Status }>) {
  return (
    <span className={`justify-self-end whitespace-nowrap rounded-full px-3 py-1.5 text-[14px] font-semibold ${TINT[status]}`}>
      {labelOf(STATUSES, status)}
    </span>
  );
}
