import type { Metadata, Viewport } from "next";

import { gabarito } from "@/app/fonts/gabarito";

export const metadata: Metadata = {
  title: "Control Center",
  robots: { index: false, follow: false },
};

export const viewport: Viewport = {
  maximumScale: 5,
  userScalable: true,
  themeColor: "#F7F5F2",
};

export default function AdminLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return (
    <div
      className={[
        gabarito.variable,
        "min-h-svh bg-mist text-night",
        "[&_:where(a,button):focus-visible]:outline-3",
        "[&_:where(a,button):focus-visible]:outline-offset-2",
        "[&_:where(a,button):focus-visible]:outline-night",
      ].join(" ")}
    >
      {children}
    </div>
  );
}
