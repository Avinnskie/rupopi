import type { Metadata } from "next";

import { RupopiProviders } from "@/components/providers";

/**
 * Hanya rute ini yang bisa dipasang sebagai PWA, landing page mengarah ke aplikasi HP.
 * Tidak masuk hasil pencarian, supaya yang muncul di Google hanya landing page.
 */
export const metadata: Metadata = {
  title: { absolute: "Rupopi" },
  robots: { index: false, follow: true },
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
