import type { Viewport } from "next";

import { gabarito } from "@/app/fonts/gabarito";
import { Shell } from "@/components/early-access/Shell";

export const viewport: Viewport = {
  maximumScale: 5,
  userScalable: true,
  themeColor: "#AAE8FF",
};

export default function EarlyAccessLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return (
    <div className={gabarito.variable}>
      <Shell>{children}</Shell>
    </div>
  );
}
