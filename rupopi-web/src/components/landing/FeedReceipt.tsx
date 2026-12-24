"use client";

import React, { useRef } from "react";
import Image from "next/image";

import { RupiMascot } from "./RupiMascot";
import { RECEIPT_GROUPS, RECEIPT_ITEMS, rupiah } from "./copy";
import { gsap, MEDIA, useGSAP } from "./gsap";
import { createRupiRig } from "./rupiRig";

const STEPS = ["Foto struknya", "Rupi baca isinya", "Masuk kategori sendiri"];
const TOTAL = RECEIPT_ITEMS.reduce((sum, item) => sum + item.price, 0);

export function FeedReceipt() {
  const root = useRef<HTMLElement>(null);

  useGSAP(
    () => {
      const mm = gsap.matchMedia();
      mm.add({ motion: MEDIA.motion, desktop: MEDIA.desktop }, (ctx) => {
        const { motion, desktop } = ctx.conditions as Record<string, boolean>;
        if (!motion) return;
        const q = gsap.utils.selector(root.current);
        const rupi = createRupiRig(q(".lp-eater svg")[0] as unknown as SVGSVGElement);
        const lane = q(".lp-lane")[0] as HTMLElement;
        const rows = q(".lp-result");
        const steps = q(".lp-steps li");

        root.current!.classList.add("is-live");

        // Babak dibaca dari posisi gulir, jadi tetap benar saat digulir balik
        const resting = desktop ? 0.28 : 0;
        let scene = -1;
        const sync = (t: number) => {
          const next = t < 1.2 ? 0 : t < 3.5 ? 1 : 2;
          rupi.look(0, t < 3.1 ? -1 : 0.4);
          if (next === scene) return;
          scene = next;
          gsap.to(steps, { opacity: (n) => (n === next ? 1 : resting), duration: 0.25, overwrite: "auto" });
          rupi.mood(next === 2 ? "happy" : "calm");
        };
        gsap.set(steps, { opacity: (n) => (n === 0 ? 1 : resting) });

        const tl = gsap.timeline({
          defaults: { ease: "power2.inOut" },
          onUpdate: () => sync(tl.time()),
          scrollTrigger: {
            trigger: root.current,
            start: "top top",
            end: () => `+=${window.innerHeight * (desktop ? 2.4 : 2)}`,
            pin: true,
            scrub: 0.6,
            invalidateOnRefresh: true,
          },
        });

        tl.fromTo(
          q(".lp-receipt"),
          { y: () => -lane.offsetHeight - 40, rotation: -9 },
          { y: 0, rotation: 2, duration: 1.1, ease: "power2.out" }
        )
          // Berkas cahaya turun, tiap baris menyala saat terbaca
          .fromTo(q(".lp-beam"), { autoAlpha: 0 }, { autoAlpha: 1, duration: 0.08 }, 1.2)
          .fromTo(
            q(".lp-beam"),
            { top: "4%" },
            { top: "94%", duration: 1.3, ease: "none" },
            1.24
          )
          .fromTo(
            q(".lp-receipt__line i"),
            { scaleX: 0 },
            { scaleX: 1, duration: 0.26, stagger: 0.19, ease: "power1.out" },
            1.46
          )
          .to(q(".lp-beam"), { autoAlpha: 0, duration: 0.1 }, 2.55)
          // Struk masuk ke dompet
          .to(
            q(".lp-receipt"),
            {
              y: () => lane.offsetHeight * 0.98,
              rotation: 0,
              scale: 0.82,
              duration: 0.85,
              ease: "power2.in",
            },
            2.75
          )
          .to(q(".lp-eater__body"), { scaleY: 0.86, scaleX: 1.07, duration: 0.14, ease: "power1.out" }, 3.52)
          .to(q(".lp-eater__body"), { scaleY: 1.05, scaleX: 0.97, duration: 0.16 }, 3.68)
          .to(q(".lp-eater__body"), { scaleY: 1, scaleX: 1, duration: 0.3, ease: "elastic.out(1,0.4)" }, 3.84)
          // Hasilnya keluar per kategori
          .fromTo(
            rows,
            {
              autoAlpha: 0,
              scale: 0.3,
              x: () => (desktop ? -window.innerWidth * 0.2 : 0),
              y: () => (desktop ? 160 : window.innerHeight * 0.3),
            },
            { autoAlpha: 1, scale: 1, x: 0, y: 0, duration: 0.6, stagger: 0.18, ease: "back.out(1.5)" },
            3.66
          );

        rows.forEach((row, i) => {
          const el = row.querySelector<HTMLElement>("[data-amount]")!;
          const amount = Number(el.dataset.amount);
          const state = { v: 0 };
          tl.to(
            state,
            {
              v: amount,
              duration: 0.5,
              ease: "power1.out",
              onUpdate: () => {
                el.textContent = rupiah(Math.round(state.v / 500) * 500);
              },
            },
            3.72 + i * 0.18
          );
        });
        tl.to({}, { duration: 0.5 });

        return () => root.current?.classList.remove("is-live");
      });
    },
    { scope: root }
  );

  return (
    <section ref={root} id="scan" className="lp-feed" aria-labelledby="scan-title">
      <div className="lp-feed__copy">
        <h2 id="scan-title">Punya struk? Suapkan ke Rupi.</h2>
        <ol className="lp-steps">
          {STEPS.map((s) => (
            <li key={s}>{s}</li>
          ))}
        </ol>
      </div>

      <div className="lp-eater">
        <div className="lp-lane">
          <div className="lp-receipt" aria-label="Contoh struk belanja">
            <p className="lp-receipt__shop">Toko Bu Sri</p>
            <p className="lp-receipt__date">20 Des, 18.42</p>
            <ul>
              {RECEIPT_ITEMS.map((item) => (
                <li key={item.name} className="lp-receipt__line">
                  <i aria-hidden />
                  <span>{item.name}</span>
                  <span>{rupiah(item.price).slice(3)}</span>
                </li>
              ))}
            </ul>
            <p className="lp-receipt__total">
              <span>Total</span>
              <span>{rupiah(TOTAL)}</span>
            </p>
            <span className="lp-beam" aria-hidden />
          </div>
        </div>
        <div className="lp-eater__body">
          <RupiMascot />
        </div>
      </div>

      <ul className="lp-results">
        {RECEIPT_GROUPS.map((g) => {
          const amount = RECEIPT_ITEMS.filter((i) => i.group === g.key).reduce((s, i) => s + i.price, 0);
          return (
            <li key={g.key} className="lp-result">
              <span className="lp-result__pic" style={{ backgroundColor: g.tint }}>
                <Image src={`/landing/${g.img}.webp`} alt="" width={96} height={96} />
              </span>
              <span className="lp-result__label">{g.label}</span>
              <span className="lp-result__amount" data-amount={amount}>
                {rupiah(amount)}
              </span>
            </li>
          );
        })}
      </ul>
    </section>
  );
}
