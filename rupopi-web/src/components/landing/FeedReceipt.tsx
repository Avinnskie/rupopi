"use client";

import React, { useRef } from "react";
import Image from "next/image";

import { RupiMascot } from "./RupiMascot";
import { RECEIPT_GROUPS, RECEIPT_ITEMS, rupiah } from "./copy";
import { gsap, MEDIA, useGSAP } from "./gsap";
import { createRupiRig } from "./rupiRig";
import { HEADING } from "./styles";

const STEPS = ["Foto struknya", "Rupi baca isinya", "Masuk kategori sendiri"];
const TOTAL = RECEIPT_ITEMS.reduce((sum, item) => sum + item.price, 0);

/** Tepi bawah struk yang bergerigi. */
const TORN_EDGE =
  "[clip-path:polygon(0_0,100%_0,100%_calc(100%-8px),90%_100%,80%_calc(100%-8px),70%_100%,60%_calc(100%-8px),50%_100%,40%_calc(100%-8px),30%_100%,20%_calc(100%-8px),10%_100%,0_calc(100%-8px))]";

/*
 * Di layar sempit (max-desk:live), struk, Rupi, dan daftar kategori berbagi satu
 * ruang di bawah judul. Daftar menempati bekas struk yang sudah ditelan, jadi
 * tidak pernah menimpa judulnya. Ukuran struk memakai em supaya ikut mengecil
 * di layar pendek.
 */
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
    <section
      ref={root}
      id="scan"
      className="relative grid min-h-lvh grid-cols-[minmax(0,1fr)] content-center justify-items-center gap-8 overflow-hidden bg-page px-gutter pb-10 pt-[104px] transition-colors duration-300 desk:grid-cols-[minmax(0,1fr)_auto_minmax(0,1fr)] desk:gap-[clamp(28px,4vw,72px)] desk:pt-[60px] max-desk:live:h-lvh max-desk:live:grid-rows-[auto_minmax(0,1fr)] max-desk:live:content-stretch max-desk:live:gap-4 max-desk:live:pb-[calc(20px+var(--spacing-bar))] max-desk:live:pt-[clamp(56px,11svh,84px)]"
      aria-labelledby="scan-title"
    >
      <div className="w-full desk:max-w-[480px] desk:justify-self-start">
        <h2
          id="scan-title"
          className={`${HEADING} text-balance text-[clamp(2.4rem,4.8vw,5rem)]`}
        >
          Punya struk? Suapkan ke Rupi.
        </h2>
        {/* Di layar sempit satu langkah tampil bergantian, supaya tetap satu baris */}
        <ol className="lp-steps mt-7 grid gap-2.5 text-[clamp(17px,1.5vw,22px)] font-semibold [counter-reset:step] max-desk:live:mt-3 max-desk:live:text-[17px]">
          {STEPS.map((s) => (
            <li
              key={s}
              className="[counter-increment:step] before:content-[counter(step)_'._'] max-desk:live:col-start-1 max-desk:live:row-start-1"
            >
              {s}
            </li>
          ))}
        </ol>
      </div>

      <div className="lp-eater relative w-[min(300px,70vw)] live:w-[min(430px,74vw,50svh)] max-desk:live:col-start-1 max-desk:live:row-start-2 max-desk:live:w-[min(72vw,46svh-110px)] max-desk:live:self-end">
        {/* Struk turun ke balik badan Rupi, jadi jalurnya dipotong di dalam badan */}
        <div className="lp-lane relative live:-mx-[30%] live:-mt-[30svh] live:overflow-hidden live:pb-[34%] live:pt-[30svh] max-desk:live:mx-[calc((100%-100vw)/2+var(--spacing-gutter))] max-desk:live:mt-0 max-desk:live:pt-1.5">
          <div
            className={`lp-receipt relative mx-auto w-[78%] bg-cream px-5 pb-[26px] pt-[22px] text-[14px] leading-[1.3] text-night live:w-[52%] max-desk:live:w-[min(17.8em,100%)] max-desk:live:px-[1.2em] max-desk:live:pb-[1.5em] max-desk:live:pt-[1.1em] max-desk:live:text-[clamp(8.5px,1.75svh,18px)] ${TORN_EDGE}`}
            aria-label="Contoh struk belanja"
          >
            <p className="text-pretty text-[17px] font-bold max-desk:live:text-[1.3em]">Toko Bu Sri</p>
            <p className="text-pretty text-night-soft">20 Des, 18.42</p>
            <ul className="-mx-2 mt-3 max-desk:live:mt-[0.9em]">
              {RECEIPT_ITEMS.map((item) => (
                <li
                  key={item.name}
                  className="lp-receipt__line relative flex justify-between gap-3 px-2 py-[5px] tabular-nums max-desk:live:py-[0.38em]"
                >
                  <i
                    aria-hidden
                    className="absolute inset-x-0 inset-y-px origin-left rounded-md bg-rupi-glow"
                  />
                  <span className="relative">{item.name}</span>
                  <span className="relative">{rupiah(item.price).slice(3)}</span>
                </li>
              ))}
            </ul>
            <p className="mt-3 flex justify-between text-pretty border-t-2 border-dashed border-[#dccfb8] pt-3 text-[16px] font-bold tabular-nums max-desk:live:mt-[0.9em] max-desk:live:pt-[0.9em] max-desk:live:text-[1.2em]">
              <span>Total</span>
              <span>{rupiah(TOTAL)}</span>
            </p>
            <span
              className="lp-beam invisible absolute inset-x-0 top-[4%] h-1 bg-[#41cafa] shadow-[0_-26px_0_0_rgb(65_202_250/0.14),0_-12px_0_0_rgb(65_202_250/0.2)]"
              aria-hidden
            />
          </div>
        </div>
        <div className="lp-eater__body relative mt-5 origin-bottom live:-mt-[21.5%]">
          <RupiMascot className="block w-full" />
        </div>
      </div>

      <ul className="grid w-full max-w-[420px] gap-[18px] desk:max-w-[330px] desk:gap-[34px] desk:justify-self-end max-desk:live:col-start-1 max-desk:live:row-start-2 max-desk:live:mx-auto max-desk:live:mt-2.5 max-desk:live:gap-[clamp(6px,1.6svh,12px)] max-desk:live:self-start">
        {RECEIPT_GROUPS.map((g) => {
          const amount = RECEIPT_ITEMS.filter((i) => i.group === g.key).reduce((s, i) => s + i.price, 0);
          return (
            <li key={g.key} className="lp-result grid grid-cols-[auto_1fr] items-center gap-x-[18px]">
              <span
                className={`row-span-2 aspect-square w-[clamp(60px,6.4vw,92px)] overflow-hidden rounded-[30%] max-desk:live:w-[clamp(44px,8.4svh,64px)] ${g.tint}`}
              >
                <Image src={`/landing/${g.img}.webp`} alt="" width={96} height={96} className="size-full" />
              </span>
              <span className="self-end text-[17px] text-ink-soft">{g.label}</span>
              <span
                className="self-start text-[clamp(20px,1.9vw,28px)] font-bold tracking-[-0.02em] tabular-nums"
                data-amount={amount}
              >
                {rupiah(amount)}
              </span>
            </li>
          );
        })}
      </ul>
    </section>
  );
}
