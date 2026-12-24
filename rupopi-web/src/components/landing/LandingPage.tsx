"use client";

import React, { useRef } from "react";

import { FeedReceipt } from "./FeedReceipt";
import { Finale } from "./Finale";
import { gsap, ScrollTrigger, useGSAP } from "./gsap";
import { Hero } from "./Hero";
import { Inside } from "./Inside";
import { Nav } from "./Nav";
import { Phones } from "./Phones";
import { SafeToSpend } from "./SafeToSpend";
import { Team } from "./Team";
import { TryFirst } from "./TryFirst";

export function LandingPage() {
  const root = useRef<HTMLDivElement>(null);

  const { contextSafe } = useGSAP(
    () => {
      // Ukuran huruf berubah setelah font termuat, jadi posisi pemicu dihitung ulang
      document.fonts.ready.then(() => ScrollTrigger.refresh());
    },
    { scope: root }
  );

  const press = contextSafe((e: React.PointerEvent, scale: number) => {
    const btn = (e.target as HTMLElement).closest?.(".lp-btn, .lp-nav__cta, .lp-try__presets button");
    if (!btn || e.pointerType === "touch") return;
    if (e.relatedTarget instanceof Node && btn.contains(e.relatedTarget)) return;
    gsap.to(btn, { scale, duration: 0.45, ease: "back.out(2.6)", overwrite: "auto" });
  });

  return (
    <div
      ref={root}
      className="lp"
      onPointerOver={(e) => press(e, 1.05)}
      onPointerOut={(e) => press(e, 1)}
    >
      <Nav />
      <main>
        <Hero />
        <Inside />
        <FeedReceipt />
        <SafeToSpend />
        <TryFirst />
        <Team />
        <Phones />
        <Finale />
      </main>
    </div>
  );
}
