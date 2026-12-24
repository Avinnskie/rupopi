import type { Metadata, Viewport } from "next";
import localFont from "next/font/local";

import { LandingPage } from "@/components/landing/LandingPage";
import "./landing.css";

const gabarito = localFont({
  src: "./fonts/Gabarito-Variable.woff2",
  weight: "400 900",
  variable: "--font-gabarito",
  display: "swap",
});

export const metadata: Metadata = {
  title: "Rupopi, belanja tenang karena Rupi yang hitung",
  description:
    "Rupopi mencatat pengeluaran dari struk, menghitung uang yang aman dibelanjakan, dan mengingatkan tagihan. Download aplikasinya untuk HP-mu.",
};

export const viewport: Viewport = {
  maximumScale: 5,
  userScalable: true,
  themeColor: "#AAE8FF",
};

export default function Page() {
  return (
    <div className={gabarito.variable}>
      <LandingPage />
    </div>
  );
}
