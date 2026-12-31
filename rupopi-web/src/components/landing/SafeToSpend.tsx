"use client";

import React, { useRef } from "react";
import Image from "next/image";

import { rupiah, SAFE_TO_SPEND, SAMPLE } from "./copy";
import { gsap, MEDIA, useGSAP } from "./gsap";
import { HEADING } from "./styles";

/** Kawan Rupi mengintip dari pojok bawah. */
const PEEK = {
  left: { box: "left-0 origin-bottom-left", img: "" },
  right: { box: "right-0 origin-bottom-right", img: "-scale-x-100" },
};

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
    <section
      ref={root}
      id="sisa-aman"
      className="relative grid min-h-lvh place-items-center overflow-hidden bg-page px-gutter pb-[calc(60px+var(--spacing-bar))] pt-[120px] text-center transition-colors duration-300"
      aria-labelledby="safe-title"
    >
      <div className="lp-safe__fill absolute inset-0 bg-safe-fill transition-colors duration-300" aria-hidden />

      <div className="relative z-2 w-full">
        <div className="live:grid live:min-h-[7.4rem] live:place-items-center">
          <h2
            id="safe-title"
            className={`lp-safe__start ${HEADING} mx-auto max-w-[15em] text-balance text-[clamp(1.9rem,3.5vw,3.4rem)] live:col-start-1 live:row-start-1`}
          >
            Saldo segini belum tentu punyamu semua.
          </h2>
          <p className="lp-safe__end mx-auto mt-5 max-w-[21em] text-balance text-[clamp(18px,2vw,28px)] font-semibold leading-[1.3] live:col-start-1 live:row-start-1 live:mt-0">
            Ini yang aman dibelanjakan, sampai gajian {SAMPLE.daysToPayday} hari lagi.
          </p>
        </div>

        <p className="lp-safe__number my-7 whitespace-nowrap font-display text-[clamp(2.6rem,14.6vw,15rem)] font-extrabold leading-none tracking-[-0.045em] tabular-nums">{rupiah(SAFE_TO_SPEND)}</p>

        <ul className="lp-safe__list grid justify-center gap-2 text-[clamp(16px,1.5vw,21px)] font-medium live:min-h-[9.4rem] live:content-start">
          {SAMPLE.deductions.map((d) => (
            <li
              key={d.key}
              className="grid grid-cols-[minmax(min(170px,42vw),1fr)_auto] gap-[clamp(16px,5vw,28px)] text-left tabular-nums"
            >
              <span>{d.label}</span>
              <span className="whitespace-nowrap">-{rupiah(d.amount)}</span>
            </li>
          ))}
        </ul>
      </div>

      {SAMPLE.deductions.map((d) => (
        <div
          key={d.key}
          // Di layar sempit cukup pendek supaya tidak menutupi daftar potongannya
          className={`lp-taker absolute bottom-0 z-3 hidden w-[min(36vw,46svh)] live:block max-desk:w-[min(62vw,25svh)] ${PEEK[d.from].box}`}
          aria-hidden
        >
          <Image
            src={`/landing/${d.img}.webp`}
            alt=""
            width={768}
            height={768}
            className={`block h-auto w-full ${PEEK[d.from].img}`}
          />
        </div>
      ))}
    </section>
  );
}
