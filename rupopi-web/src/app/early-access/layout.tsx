import type { Viewport } from "next";

import { gabarito } from "@/app/fonts/gabarito";
import { Shell } from "@/components/early-access/Shell";

export const viewport: Viewport = {
  maximumScale: 5,
  userScalable: true,
  themeColor: [
    { media: "(prefers-color-scheme: light)", color: "#AAE8FF" },
    { media: "(prefers-color-scheme: dark)", color: "#1B162B" },
  ],
};

export default function EarlyAccessLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return (
    <div className={gabarito.variable}>
      <Shell>{children}</Shell>
    </div>
  );
}
