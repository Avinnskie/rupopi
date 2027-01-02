import Link from "next/link";

import { gabarito } from "@/app/fonts/gabarito";
import { ThemeToggle } from "@/components/atoms";
import { RupiMascot } from "@/components/landing/RupiMascot";
import { BUTTON, HEADING } from "@/components/landing/styles";

/**
 * Versi web ditutup selama beta: sinkronisasinya belum seaman di aplikasi HP.
 * Kode aplikasinya masih ada di components/templates (AppEntryTemplate).
 */
export default function AppClosedPage() {
  return (
    <main
      className={`${gabarito.variable} relative flex min-h-svh flex-col items-center justify-center gap-7 bg-page px-gutter py-16 text-center text-ink-main transition-colors duration-300`}
    >
      <div className="absolute right-gutter top-[max(16px,env(safe-area-inset-top,0px))]">
        <ThemeToggle variant="soft" />
      </div>
      <RupiMascot mood="shy" className="w-[clamp(132px,34vw,190px)]" />
      <div className="flex max-w-[30rem] flex-col gap-4">
        <h1 className={`${HEADING} text-balance text-[clamp(2.1rem,7vw,3.4rem)]`}>
          Versi web ditutup dulu
        </h1>
        <p className="text-pretty text-[17px] leading-relaxed text-ink-soft">
          Versi web lama di halaman ini sudah ditutup. Peserta closed beta iPhone mengakses Rupopi lewat PWA di{" "}
          <strong className="text-ink-main">app.rupopi.com</strong>, dan peserta Android memakai aplikasi beta Android.
        </p>
      </div>
      <Link
        href="/"
        className={`${BUTTON} bg-ink-fill text-white focus-visible:outline-3 focus-visible:outline-offset-4 focus-visible:outline-ink-main`}
      >
        Ke halaman utama
      </Link>
    </main>
  );
}
