import type { Metadata } from "next";

import { ManagePanel } from "@/components/early-access/ManagePanel";

export const metadata: Metadata = {
  title: "Kelola pendaftaran",
  robots: { index: false, follow: false },
};

export default function ManagePage() {
  return <ManagePanel />;
}
