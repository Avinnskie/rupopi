import type { Metadata } from "next";

import { RupopiProviders } from "@/components/providers";

/** Hanya rute ini yang bisa dipasang sebagai PWA, landing page mengarah ke aplikasi HP. */
export const metadata: Metadata = {
  manifest: "/manifest.webmanifest",
  appleWebApp: {
    capable: true,
    title: "Rupopi",
    statusBarStyle: "default",
  },
};

/** Firebase dan state keuangan hanya dimuat di rute aplikasi, tidak di landing page. */
export default function AppLayout({
  children,
}: Readonly<{ children: React.ReactNode }>) {
  return <RupopiProviders>{children}</RupopiProviders>;
}
