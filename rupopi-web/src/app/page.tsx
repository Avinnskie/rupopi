import type { Metadata, Viewport } from "next";
import localFont from "next/font/local";

import { LandingPage } from "@/components/landing/LandingPage";
import { StructuredData } from "@/components/landing/StructuredData";

const gabarito = localFont({
  src: "./fonts/Gabarito-Variable.woff2",
  weight: "400 900",
  variable: "--font-gabarito",
  display: "swap",
});

/** Judul dan deskripsinya ikut layout.tsx, isinya di src/lib/site.ts. */
export const metadata: Metadata = {
  alternates: { canonical: "/" },
};

export const viewport: Viewport = {
  maximumScale: 5,
  userScalable: true,
  themeColor: "#AAE8FF",
};

export default function Page() {
  return (
    <div className={gabarito.variable}>
      <StructuredData />
      <LandingPage />
    </div>
  );
}
