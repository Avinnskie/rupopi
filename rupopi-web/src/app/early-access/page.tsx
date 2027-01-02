import type { Metadata } from "next";
import Link from "next/link";
import { connection } from "next/server";

import { Paper } from "@/components/early-access/Paper";
import { RegistrationForm } from "@/components/early-access/RegistrationForm";
import { BUTTON, HEADING } from "@/components/landing/styles";
import { registrationMode } from "@/server/early-access/config";

export const metadata: Metadata = {
  title: "Daftar Early Access",
  description:
    "Rupopi sedang dalam closed beta terbatas untuk 20–30 peserta terpilih: aplikasi Android dan versi web/PWA untuk iPhone (app.rupopi.com).",
  alternates: { canonical: "/early-access/" },
};

const FACTS = [
  "Uji coba beta 14 hari: aplikasi Android dan versi web/PWA untuk pengguna iPhone.",
  "Akses terbatas 20–30 peserta terpilih dengan kode undangan sekali pakai lewat email.",
  "Kami tidak menanyakan saldo, pemasukan, rekening, atau mutasimu.",
];

function Closed() {
  return (
    <Paper mood="shy">
      <h2 className={`${HEADING} max-w-[8em] text-[34px] tab:text-[40px]`}>Pendaftaran belum dibuka</h2>
      <p className="mt-4 text-[17px] leading-relaxed text-ink-soft">
        Kami masih menyiapkan tempat menyimpan data dan pemberitahuan privasinya. Setelah siap, formulirnya muncul di
        halaman ini.
      </p>
      <Link href="/" className={`${BUTTON} mt-7 w-full bg-ink-fill text-white`}>
        Lihat Rupopi dulu
      </Link>
    </Paper>
  );
}

export default async function EarlyAccessPage() {
  await connection();
  const mode = registrationMode();

  return (
    <div className="mx-auto grid max-w-[1180px] items-start gap-10 desk:grid-cols-[1fr_600px] desk:gap-16">
      <div className="desk:sticky desk:top-14 desk:pt-[88px]">
        <h1 className={`${HEADING} text-balance text-[clamp(3rem,7.4vw,5.6rem)]`}>Cobain Rupopi duluan.</h1>
        <p className="mt-5 max-w-[30rem] text-pretty text-[18px] font-medium leading-relaxed">
          Rupopi masih dikembangkan. Aksesnya dibuka bertahap untuk 20–30 peserta terpilih, jadi mendaftar belum berarti
          langsung dapat undangan.
        </p>
        <ul className="mt-6 flex max-w-[30rem] flex-col gap-3 text-[17px] leading-relaxed">
          {FACTS.map((fact) => (
            <li key={fact} className="flex gap-3">
              <span className="mt-[0.55em] size-2.5 shrink-0 rounded-full bg-rupi ring-2 ring-ink-main" aria-hidden />
              {fact}
            </li>
          ))}
        </ul>
      </div>
      {mode === "closed" ? <Closed /> : <RegistrationForm isTrial={mode === "trial"} />}
    </div>
  );
}
