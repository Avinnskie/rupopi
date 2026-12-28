import type { Metadata } from "next";

import { VerifyPanel } from "@/components/early-access/VerifyPanel";

export const metadata: Metadata = {
  title: "Pastikan emailmu",
  robots: { index: false, follow: false },
};

export default function VerifyPage() {
  return <VerifyPanel />;
}
