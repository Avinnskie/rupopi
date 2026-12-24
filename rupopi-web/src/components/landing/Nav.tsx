"use client";

import React, { useRef } from "react";
import Link from "next/link";

import { DownloadLink } from "./DownloadLink";
import { RupiMascot } from "./RupiMascot";
import { gsap, MEDIA, ScrollTrigger, useGSAP } from "./gsap";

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
    <header ref={root} className="lp-nav">
      <Link href="/" className="lp-nav__brand" aria-label="Rupopi, ke atas">
        <RupiMascot />
        Rupopi
      </Link>
      <nav aria-label="Bagian halaman">
        {LINKS.map((l) => (
          <a key={l.href} href={l.href}>
            {l.label}
          </a>
        ))}
      </nav>
      <DownloadLink className="lp-nav__cta">Download</DownloadLink>
    </header>
  );
}
