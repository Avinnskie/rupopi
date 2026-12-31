"use client";

import React, { useRef } from "react";
import Link from "next/link";

import { ThemeToggle } from "@/components/atoms";
import { MainCta } from "./MainCta";
import { RupiMascot } from "./RupiMascot";
import { gsap, MEDIA, ScrollTrigger, useGSAP } from "./gsap";
import { HEADING } from "./styles";

const LINKS = [
  { href: "#scan", label: "Scan struk" },
  { href: "#sisa-aman", label: "Sisa aman" },
  { href: "#coba-dulu", label: "Coba dulu" },
  { href: "#tim", label: "Fitur" },
];

export function Nav() {
  const root = useRef<HTMLElement>(null);

  useGSAP(
    () => {
      const mm = gsap.matchMedia();
      mm.add(MEDIA.motion, () => {
        gsap.from(root.current, { yPercent: -160, duration: 1.1, delay: 0.9, ease: "rupi" });

        // Sembunyi saat turun, kembali saat naik
        const hide = gsap.quickTo(root.current, "y", { duration: 0.45, ease: "power3" });
        ScrollTrigger.create({
          start: 120,
          end: "max",
          onUpdate: (self) => hide(self.direction === 1 ? -120 : 0),
          onLeaveBack: () => hide(0),
        });
      });
    },
    { scope: root }
  );

  return (
    <header
      ref={root}
      className="fixed left-1/2 top-[max(16px,env(safe-area-inset-top,0px))] z-60 ml-[calc(min(100vw-32px,760px)/-2)] flex w-[min(100vw-32px,760px)] max-w-[calc(100vw-32px)] items-center justify-between gap-2.5 rounded-full bg-card/95 py-1.5 pl-4 pr-1.5 text-ink-main ring-1 ring-ink-main/8 backdrop-blur-md transition-colors duration-200"
    >
      <Link
        href="/"
        className={`${HEADING} inline-flex min-h-11 items-center gap-2.5 text-[23px]`}
        aria-label="Rupopi, ke atas"
      >
        <RupiMascot className="w-[38px]" />
        Rupopi
      </Link>
      <nav aria-label="Bagian halaman" className="hidden gap-1 tab:flex">
        {LINKS.map((l) => (
          <a
            key={l.href}
            href={l.href}
            className="inline-flex min-h-11 items-center px-3 text-[15px] font-medium decoration-2 underline-offset-[5px] hover:underline"
          >
            {l.label}
          </a>
        ))}
      </nav>
      <div className="flex items-center gap-1.5">
        <ThemeToggle variant="soft" />
        <MainCta
          download="Download"
          className="inline-flex min-h-11 items-center whitespace-nowrap rounded-full bg-night px-5 text-[15px] font-semibold text-white dark:bg-rupi dark:text-night"
        />
      </div>
    </header>
  );
}
