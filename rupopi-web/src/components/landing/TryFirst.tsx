"use client";

import React, { useCallback, useRef, useState } from "react";

import { RupiMascot, type RupiMood } from "./RupiMascot";
import { simulateTryFirst } from "@/lib/financePlannerEngine";
import { rupiah, SAFE_TO_SPEND, TRY_PRESETS } from "./copy";
import { gsap, MEDIA, SplitText, useGSAP } from "./gsap";
import { createRupiRig, type RupiRig } from "./rupiRig";
import { HEADING, HEADING_SIZE, WORD_MASK } from "./styles";

const MAX = 4_000_000;
const STEP = 1_000;

/** Penggeser bawaan browser: jalurnya bening, kenopnya bulat bergaris tinta. */
const RANGE = [
  "absolute inset-0 -ml-[22px] h-11 w-[calc(100%+44px)] cursor-grab appearance-none bg-transparent active:cursor-grabbing",
  "[&::-webkit-slider-runnable-track]:h-11 [&::-webkit-slider-runnable-track]:bg-transparent",
  "[&::-moz-range-track]:h-11 [&::-moz-range-track]:bg-transparent",
  "[&::-webkit-slider-thumb]:mt-0 [&::-webkit-slider-thumb]:size-11 [&::-webkit-slider-thumb]:appearance-none [&::-webkit-slider-thumb]:rounded-full [&::-webkit-slider-thumb]:border-[9px] [&::-webkit-slider-thumb]:border-solid [&::-webkit-slider-thumb]:border-ink-main [&::-webkit-slider-thumb]:bg-page [&::-webkit-slider-thumb]:shadow-none",
  "[&::-moz-range-thumb]:size-[26px] [&::-moz-range-thumb]:rounded-full [&::-moz-range-thumb]:border-[9px] [&::-moz-range-thumb]:border-solid [&::-moz-range-thumb]:border-ink-main [&::-moz-range-thumb]:bg-page [&::-moz-range-thumb]:shadow-none",
].join(" ");

export function TryFirst() {
  const root = useRef<HTMLElement>(null);
  const rig = useRef<RupiRig | null>(null);
  const mood = useRef<RupiMood>("calm");
  const reduced = useRef(true);
  const [price, setPrice] = useState(750_000);

  // Mesin hitung yang sama dengan fitur Coba Dulu di dalam aplikasi
  const sim = simulateTryFirst({ safeToSpend: SAFE_TO_SPEND, itemPrice: price });
  const ratio = price / SAFE_TO_SPEND;

  const react = useCallback((value: number) => {
    const rupi = rig.current;
    if (!rupi) return;
    const r = value / SAFE_TO_SPEND;
    const next: RupiMood = r > 1 ? "worried" : r < 0.2 ? "happy" : "calm";
    if (next !== mood.current) {
      mood.current = next;
      rupi.mood(next);
    }
    // Telinga layu seiring harga mendekati lalu melewati batas aman
    rupi.ears(gsap.utils.clamp(-4, 42, (r - 0.55) * 46), 0.35);
    rupi.look(gsap.utils.mapRange(0, MAX, -1, 1, value), 0.9);
  }, []);

  const { contextSafe } = useGSAP(
    () => {
      const mm = gsap.matchMedia();
      mm.add(MEDIA.motion, () => {
        reduced.current = false;
        const q = gsap.utils.selector(root.current);
        rig.current = createRupiRig(q(".lp-try__rupi svg")[0] as unknown as SVGSVGElement);
        react(750_000);

        const split = SplitText.create(q("h2"), { type: "words", mask: "words", wordsClass: "lp-word" });
        gsap
          .timeline({
            defaults: { ease: "rupi", duration: 0.9 },
            scrollTrigger: { trigger: root.current, start: "top 62%" },
          })
          .from(split.words, { yPercent: 110, stagger: 0.06 })
          .from(q(".lp-try__rupi"), { yPercent: 60, scale: 0.6, autoAlpha: 0, ease: "back.out(1.5)" }, 0.15)
          .from(q(".lp-try__panel"), { y: 60, autoAlpha: 0 }, 0.35);

        return () => {
          reduced.current = true;
          rig.current = null;
          split.revert();
        };
      });
    },
    { scope: root }
  );

  const change = (value: number) => {
    setPrice(value);
    contextSafe(() => react(value))();
  };

  const glideTo = (value: number) => {
    if (reduced.current) {
      setPrice(value);
      return;
    }
    const state = { v: price };
    contextSafe(() => gsap.to(state, {
      v: value,
      duration: 0.9,
      ease: "power3.inOut",
      onUpdate: () => change(Math.round(state.v / STEP) * STEP),
      onComplete: () => {
        change(value);
        if (value < SAFE_TO_SPEND) rig.current?.jump();
      },
    }))();
  };

  const headline = sim.isAffordable
    ? `Aman. Masih sisa ${rupiah(sim.remainingIfBuy)}.`
    : `Kurang ${rupiah(sim.shortfall)}.`;
  const detail = sim.isAffordable
    ? ratio > 0.6
      ? "Boleh, tapi sisanya mulai tipis."
      : "Rencanamu tidak terganggu."
    : `Yang masih aman sekitar ${rupiah(sim.suggestedAlternativePrice)}, atau tunggu gajian.`;

  return (
    <section
      ref={root}
      id="coba-dulu"
      className="relative flex min-h-svh flex-col items-center justify-center bg-page px-gutter pb-[18svh] pt-[16svh] text-center transition-colors duration-300"
      aria-labelledby="try-title"
    >
      <h2 id="try-title" className={`${HEADING} ${HEADING_SIZE} text-balance ${WORD_MASK}`}>
        Naksir sesuatu? Coba dulu.
      </h2>

      <div className="lp-try__rupi mb-[34px] mt-[clamp(56px,9svh,96px)] w-[min(330px,62vw)]">
        <RupiMascot className="block w-full" />
      </div>

      <div className="lp-try__panel w-full max-w-[640px]">
        <p className={`${HEADING} text-pretty text-[clamp(2.8rem,7vw,5.4rem)] tabular-nums`}>{rupiah(price)}</p>

        <div
          className="relative mb-10 mt-[38px] h-11"
          style={
            {
              "--fill": `${(price / MAX) * 100}%`,
              "--safe": `${(SAFE_TO_SPEND / MAX) * 100}%`,
            } as React.CSSProperties
          }
        >
          <span
            className="absolute inset-x-0 inset-y-3 rounded-full bg-mist bg-[linear-gradient(var(--color-rupi),var(--color-rupi))] bg-size-[var(--fill)_100%] bg-no-repeat data-[over=true]:bg-[linear-gradient(var(--over-bar),var(--over-bar))]"
            aria-hidden
            data-over={!sim.isAffordable}
          />
          <span
            className="absolute left-(--safe) top-11 -translate-x-1/2 pt-2 text-[14px] text-ink-soft before:absolute before:-top-9 before:left-1/2 before:-ml-[1.5px] before:h-9 before:w-[3px] before:rounded-xs before:bg-ink-main"
            aria-hidden
          >
            batas aman
          </span>
          <input
            type="range"
            className={RANGE}
            min={0}
            max={MAX}
            step={STEP}
            value={price}
            aria-label="Harga barang yang ingin dibeli"
            aria-valuetext={rupiah(price)}
            onChange={(e) => change(Number(e.target.value))}
          />
        </div>

        <div className="mt-16 min-h-[5.6rem]" role="status" aria-live="polite">
          <p
            className="text-pretty text-[clamp(20px,2.2vw,28px)] font-bold tracking-[-0.02em] data-[over=true]:text-over-text"
            data-over={!sim.isAffordable}
          >
            {headline}
          </p>
          <p className="mt-1.5 text-pretty text-[17px] text-ink-soft">{detail}</p>
        </div>

        <div className="mt-[18px] flex flex-wrap justify-center gap-2">
          {TRY_PRESETS.map((p) => (
            <button
              key={p.label}
              type="button"
              data-press
              className="min-h-12 cursor-pointer rounded-full bg-mist px-5 text-[16px] font-medium text-ink-main ring-1 ring-line/70 transition-colors duration-200"
              onClick={() => glideTo(p.price)}
            >
              {p.label}
            </button>
          ))}
        </div>
      </div>
    </section>
  );
}
