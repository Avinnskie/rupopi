"use client";

import React, { useRef } from "react";
import Image from "next/image";

import { rupiah, SAFE_TO_SPEND, SAMPLE } from "./copy";
import { gsap, MEDIA, useGSAP } from "./gsap";

export function SafeToSpend() {
  const root = useRef<HTMLElement>(null);

  useGSAP(
    () => {
      const mm = gsap.matchMedia();
      mm.add({ motion: MEDIA.motion, desktop: MEDIA.desktop }, (ctx) => {
        const { motion, desktop } = ctx.conditions as Record<string, boolean>;
        if (!motion) return;
        const q = gsap.utils.selector(root.current);
        const number = q(".lp-safe__number")[0] as HTMLElement;
        const items = q(".lp-safe__list li");
        const takers = q(".lp-taker");
        const state = { v: SAMPLE.balance as number };
        const paint = () => {
          number.textContent = rupiah(state.v);
        };

        root.current!.classList.add("is-live");
        paint();

        const tl = gsap.timeline({
          defaults: { ease: "power2.inOut" },
          scrollTrigger: {
            trigger: root.current,
            start: "top top",
            end: () => `+=${window.innerHeight * (desktop ? 2.8 : 2.4)}`,
            pin: true,
            scrub: 0.6,
            invalidateOnRefresh: true,
          },
        });

        gsap.set(q(".lp-safe__end"), { autoAlpha: 0, y: 30 });
        gsap.set(items, { autoAlpha: 0, y: 24 });

        tl.to({}, { duration: 0.25 });

        // Tiap kawan muncul dari pojok, mengambil jatahnya, lalu turun lagi
        let running: number = SAMPLE.balance;
        SAMPLE.deductions.forEach((d, i) => {
          const taker = takers[i];
          const dir = d.from === "left" ? -1 : 1;
          const at = `take-${i}`;
          running -= d.amount;
          tl.addLabel(at)
            .fromTo(
              taker,
              { yPercent: 104, xPercent: dir * 14, rotation: dir * 9 },
              { yPercent: 0, xPercent: 0, rotation: 0, duration: 0.5, ease: "back.out(1.3)" },
              at
            )
            .to(items[i], { autoAlpha: 1, y: 0, duration: 0.25, ease: "power2.out" }, `${at}+=0.32`)
            .to(state, { v: running, duration: 0.4, ease: "power1.inOut", onUpdate: paint }, `${at}+=0.4`)
            .to(
              number,
              { x: dir * (desktop ? 26 : 10), rotation: dir * 1.2, duration: 0.16, ease: "power2.out" },
              `${at}+=0.4`
            )
            .to(number, { x: 0, rotation: 0, duration: 0.3, ease: "elastic.out(1,0.45)" }, `${at}+=0.56`)
            .to(
              taker,
              { yPercent: 108, rotation: dir * 5, duration: 0.42, ease: "power2.in" },
              `${at}+=0.95`
            );
        });

        // Sisanya: itulah yang aman
        tl.addLabel("safe", "-=0.12")
          .fromTo(
            q(".lp-safe__fill"),
            { clipPath: "circle(0% at 50% 50%)" },
            { clipPath: "circle(75% at 50% 50%)", duration: 0.7, ease: "power2.inOut" },
            "safe"
          )
          .to(q(".lp-safe__start"), { autoAlpha: 0, y: -30, duration: 0.25 }, "safe+=0.1")
          .to(items, { autoAlpha: 0, y: -16, duration: 0.25, stagger: 0.03 }, "safe+=0.1")
          .to(number, { scale: desktop ? 1.06 : 1.03, duration: 0.6, ease: "back.out(2)" }, "safe+=0.2")
          .to(q(".lp-safe__end"), { autoAlpha: 1, y: 0, duration: 0.35, ease: "power2.out" }, "safe+=0.35")
          .to({}, { duration: 0.55 });

        return () => {
          root.current?.classList.remove("is-live");
          number.textContent = rupiah(SAFE_TO_SPEND);
        };
      });
    },
    { scope: root }
  );

  return (
    <section ref={root} id="sisa-aman" className="lp-safe" aria-labelledby="safe-title">
      <div className="lp-safe__fill" aria-hidden />

      <div className="lp-safe__body">
        <div className="lp-safe__head">
          <h2 id="safe-title" className="lp-safe__start">
            Saldo segini belum tentu punyamu semua.
          </h2>
          <p className="lp-safe__end">
            Ini yang aman dibelanjakan, sampai gajian {SAMPLE.daysToPayday} hari lagi.
          </p>
        </div>

        <p className="lp-safe__number">{rupiah(SAFE_TO_SPEND)}</p>

        <ul className="lp-safe__list">
          {SAMPLE.deductions.map((d) => (
            <li key={d.key}>
              <span>{d.label}</span>
              <span>-{rupiah(d.amount)}</span>
            </li>
          ))}
        </ul>
      </div>

      {SAMPLE.deductions.map((d) => (
        <div key={d.key} className={`lp-taker lp-taker--${d.from}`} aria-hidden>
          <Image src={`/landing/${d.img}.webp`} alt="" width={768} height={768} />
        </div>
      ))}
    </section>
  );
}
