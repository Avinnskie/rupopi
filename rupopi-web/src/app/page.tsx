import type { Metadata, Viewport } from "next";

import { gabarito } from "./fonts/gabarito";
import { LandingPage } from "@/components/landing/LandingPage";
import { StructuredData } from "@/components/landing/StructuredData";

/** Judul dan deskripsinya ikut layout.tsx, isinya di src/lib/site.ts. */
export const metadata: Metadata = {
  alternates: { canonical: "/" },
};

export const viewport: Viewport = {
  maximumScale: 5,
  userScalable: true,
  themeColor: [
    { media: "(prefers-color-scheme: light)", color: "#AAE8FF" },
    { media: "(prefers-color-scheme: dark)", color: "#1B162B" },
  ],
};

export default function Page() {
  return (
    <div className={gabarito.variable}>
      <StructuredData />
      <LandingPage />
    </div>
  );
}
