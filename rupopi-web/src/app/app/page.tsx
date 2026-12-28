import Link from "next/link";
import localFont from "next/font/local";

import { RupiMascot } from "@/components/landing/RupiMascot";
import { BUTTON, HEADING } from "@/components/landing/styles";

const gabarito = localFont({
  src: "../fonts/Gabarito-Variable.woff2",
  weight: "400 900",
  variable: "--font-gabarito",
  display: "swap",
});

/**
 * Versi web ditutup selama beta: sinkronisasinya belum seaman di aplikasi HP.
 * Kode aplikasinya masih ada di components/templates (AppEntryTemplate).
 */
export default function AppClosedPage() {
  return (
    <main
      className={`${gabarito.variable} flex min-h-svh flex-col items-center justify-center gap-7 bg-white px-gutter py-16 text-center text-night`}
    >
      <RupiMascot mood="shy" className="w-[clamp(132px,34vw,190px)]" />
      <div className="flex max-w-[30rem] flex-col gap-4">
        <h1 className={`${HEADING} text-balance text-[clamp(2.1rem,7vw,3.4rem)]`}>
          Versi web ditutup dulu
        </h1>
        <p className="text-pretty text-[17px] leading-relaxed text-night-soft">
          Rupopi sekarang hanya lewat aplikasi di HP. Catatan di akunmu tetap tersimpan, dan muncul
          lagi saat kamu masuk di aplikasinya.
        </p>
      </div>
      <Link
        href="/"
        className={`${BUTTON} bg-night text-white focus-visible:outline-3 focus-visible:outline-offset-4 focus-visible:outline-night`}
      >
        Ke halaman utama
      </Link>
    </main>
  );
}
