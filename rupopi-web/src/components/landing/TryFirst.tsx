"use client";

import React, { useCallback, useRef, useState } from "react";

import { RupiMascot, type RupiMood } from "./RupiMascot";
import { simulateTryFirst } from "@/lib/financePlannerEngine";
import { rupiah, SAFE_TO_SPEND, TRY_PRESETS } from "./copy";
import { gsap, MEDIA, SplitText, useGSAP } from "./gsap";
import { createRupiRig, type RupiRig } from "./rupiRig";

const MAX = 4_000_000;
const STEP = 1_000;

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
    <section ref={root} id="coba-dulu" className="lp-try" aria-labelledby="try-title">
      <h2 id="try-title">Naksir sesuatu? Coba dulu.</h2>

      <div className="lp-try__rupi">
        <RupiMascot />
      </div>

      <div className="lp-try__panel">
        <p className="lp-try__price">{rupiah(price)}</p>

        <div className="lp-slider" style={{ "--fill": `${(price / MAX) * 100}%`, "--safe": `${(SAFE_TO_SPEND / MAX) * 100}%` } as React.CSSProperties}>
          <span className="lp-slider__track" aria-hidden data-over={!sim.isAffordable} />
          <span className="lp-slider__mark" aria-hidden>
            batas aman
          </span>
          <input
            type="range"
            min={0}
            max={MAX}
            step={STEP}
            value={price}
            aria-label="Harga barang yang ingin dibeli"
            aria-valuetext={rupiah(price)}
            onChange={(e) => change(Number(e.target.value))}
          />
        </div>

        <div className="lp-try__result" role="status" aria-live="polite">
          <p data-over={!sim.isAffordable}>{headline}</p>
          <p>{detail}</p>
        </div>

        <div className="lp-try__presets">
          {TRY_PRESETS.map((p) => (
            <button key={p.label} type="button" onClick={() => glideTo(p.price)}>
              {p.label}
            </button>
          ))}
        </div>
      </div>
    </section>
  );
}
