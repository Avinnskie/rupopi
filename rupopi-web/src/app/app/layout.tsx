import type { Metadata, Viewport } from "next";

/** Tidak masuk hasil pencarian, supaya yang muncul di Google hanya landing page. */
export const metadata: Metadata = {
  title: "Versi web ditutup",
  robots: { index: false, follow: true },
};

export const viewport: Viewport = {
  maximumScale: 5,
  userScalable: true,
  themeColor: "#FFFFFF",
};

export default function AppLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return children;
}
