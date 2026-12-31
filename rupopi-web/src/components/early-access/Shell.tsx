import React from "react";
import Link from "next/link";

import { ThemeToggle } from "@/components/atoms";
import { RupiMascot } from "@/components/landing/RupiMascot";
import { HEADING } from "@/components/landing/styles";

/** Langit dan bukit yang sama dengan pembuka landing page. */
export function Shell({ children }: Readonly<{ children: React.ReactNode }>) {
  return (
    <div
      className={[
        "relative flex min-h-svh flex-col overflow-x-clip bg-sky-scene text-ink-main transition-colors duration-300",
        "[&_:where(a,button):focus-visible]:rounded-full",
        "[&_:where(a,button):focus-visible]:outline-3",
        "[&_:where(a,button):focus-visible]:outline-offset-4",
        "[&_:where(a,button):focus-visible]:outline-ink-main",
      ].join(" ")}
    >
      <header className="relative z-10 px-gutter pt-[max(16px,env(safe-area-inset-top,0px))]">
        <div className="mx-auto flex max-w-[1180px] items-center justify-between gap-3">
          <Link
            href="/"
            className={`${HEADING} inline-flex min-h-14 items-center gap-2.5 rounded-full bg-card pl-4 pr-5 text-[23px] text-ink-main ring-1 ring-ink-main/8 transition-colors duration-200`}
            aria-label="Rupopi, ke halaman utama"
          >
            <RupiMascot className="w-[38px]" />
            Rupopi
          </Link>
          <ThemeToggle variant="surface" />
        </div>
      </header>
      <main className="relative z-10 flex-1 px-gutter pb-16 pt-10 desk:pt-14">{children}</main>
      <div className="relative" aria-hidden>
        <svg className="block h-[clamp(70px,12vw,170px)] w-full" viewBox="0 0 1600 170" preserveAspectRatio="none">
          <path d="M0 96C190 22 380 18 620 74C860 130 1080 128 1290 62C1420 22 1520 22 1600 44V170H0Z" fill="var(--hill-mid)" />
          <path d="M0 132C230 74 460 88 720 128C980 166 1260 142 1600 92V170H0Z" fill="var(--hill-front)" />
        </svg>
      </div>
      <footer className="relative bg-grass-scene px-gutter pb-[max(24px,env(safe-area-inset-bottom,0px))] text-ink-main transition-colors duration-300">
        <div className="mx-auto flex max-w-[1180px] flex-wrap gap-x-6 gap-y-1 text-[15px] font-medium">
          <Link href="/early-access/" className="inline-flex min-h-11 items-center underline-offset-[5px] hover:underline">
            Early Access
          </Link>
          <Link href="/early-access/privasi/" className="inline-flex min-h-11 items-center underline-offset-[5px] hover:underline">
            Pemberitahuan privasi
          </Link>
        </div>
      </footer>
    </div>
  );
}
