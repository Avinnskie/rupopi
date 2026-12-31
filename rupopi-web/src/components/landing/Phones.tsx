"use client";

import React, { useRef } from "react";
import Image from "next/image";

import { gsap, MEDIA, SplitText, useGSAP } from "./gsap";
import { HEADING, WORD_MASK } from "./styles";

const SCREENS = [
  { src: "/landing/hp-rencana.webp", alt: "Halaman Perencanaan di aplikasi Rupopi: sisa aman dan tiga target tabungan" },
  { src: "/landing/hp-beranda.webp", alt: "Beranda aplikasi Rupopi: total saldo, tombol cepat, pengeluaran bulan ini, dan streak mencatat" },
  { src: "/landing/hp-suara.webp", alt: "Catat Suara di aplikasi Rupopi: Rupi mendengarkan lalu mencatat belanjaan" },
];

/** Layar lebar: tiga ponsel mekar seperti kartu. Layar sempit: hanya yang tengah. */
const FAN = [
  "hidden desk:-mr-[2.4vw] desk:mt-[6vw] desk:block desk:-rotate-7",
  "relative z-2",
  "hidden desk:-ml-[2.4vw] desk:mt-[6vw] desk:block desk:rotate-7",
];

export function Phones() {
  const root = useRef<HTMLElement>(null);

  useGSAP(
    () => {
      const mm = gsap.matchMedia();
      mm.add({ motion: MEDIA.motion, desktop: MEDIA.desktop }, (ctx) => {
        const { motion, desktop } = ctx.conditions as Record<string, boolean>;
        if (!motion) return;
        const q = gsap.utils.selector(root.current);
        const [left, mid, right] = q(".lp-phone");

        const split = SplitText.create(q("h2"), { type: "words", mask: "words", wordsClass: "lp-word" });
        gsap.from(split.words, {
          yPercent: 110,
          duration: 0.9,
          stagger: 0.06,
          ease: "rupi",
          scrollTrigger: { trigger: q("h2"), start: "top 82%" },
        });

        // Tiga layar bertumpuk, lalu mekar seperti kartu
        const tl = gsap.timeline({
          defaults: { ease: "power2.out", duration: 1 },
          scrollTrigger: {
            trigger: q(".lp-phones__stage"),
            start: "top 88%",
            end: "center 48%",
            scrub: 0.7,
          },
        });
        tl.from(mid, { yPercent: 34, scale: 0.86 }, 0);
        if (desktop) {
          tl.from(left, { xPercent: 78, yPercent: 44, rotation: 0, scale: 0.8 }, 0).from(
            right,
            { xPercent: -78, yPercent: 44, rotation: 0, scale: 0.8 },
            0
          );
        }
        return () => split.revert();
      });
    },
    { scope: root }
  );

  return (
    <section
      ref={root}
      className="bg-page px-gutter pt-[18svh] text-center transition-colors duration-300"
      aria-labelledby="phones-title"
    >
      <h2
        id="phones-title"
        className={`${HEADING} mx-auto max-w-[13em] text-balance text-[clamp(2.3rem,4.8vw,5rem)] ${WORD_MASK}`}
      >
        Semuanya ada di satu aplikasi.
      </h2>
      <div className="lp-phones__stage relative mt-[10svh] flex h-[min(118vw,700px)] items-start justify-center overflow-hidden desk:h-[min(48vw,660px)] desk:overflow-visible desk:[clip-path:inset(-20%_-100vw_0_-100vw)]">
        {SCREENS.map((s, i) => (
          <div key={s.src} className={`lp-phone w-[min(62vw,340px)] flex-none rounded-[50px] bg-night p-[9px] dark:bg-[#2F2838] dark:ring-1 dark:ring-line desk:w-[min(26vw,340px)] ${FAN[i]}`}>
            <Image
              src={s.src}
              alt={s.alt}
              width={780}
              height={1688}
              className="block h-auto w-full rounded-[42px]"
            />
          </div>
        ))}
      </div>
    </section>
  );
}
