import type { Metadata, Viewport } from "next";

import { gabarito } from "@/app/fonts/gabarito";

export const metadata: Metadata = {
  title: "Control Center",
  robots: { index: false, follow: false },
};

export const viewport: Viewport = {
  maximumScale: 5,
  userScalable: true,
  themeColor: [
    { media: "(prefers-color-scheme: light)", color: "#F7F5F2" },
    { media: "(prefers-color-scheme: dark)", color: "#16121A" },
  ],
};

export default function AdminLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return (
    <div
      className={[
        gabarito.variable,
        "min-h-svh bg-admin-canvas text-ink-main transition-colors duration-300",
        "[&_:where(a,button):focus-visible]:outline-3",
        "[&_:where(a,button):focus-visible]:outline-offset-2",
        "[&_:where(a,button):focus-visible]:outline-ink-main",
      ].join(" ")}
    >
      {children}
    </div>
  );
}
