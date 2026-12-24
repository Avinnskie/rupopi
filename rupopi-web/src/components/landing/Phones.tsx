"use client";

import React, { useRef } from "react";
import Image from "next/image";

import { gsap, MEDIA, SplitText, useGSAP } from "./gsap";

const SCREENS = [
  { src: "/landing/hp-rencana.webp", alt: "Halaman Perencanaan di aplikasi Rupopi: sisa aman dan tiga target tabungan" },
  { src: "/landing/hp-beranda.webp", alt: "Beranda aplikasi Rupopi: total saldo, tombol cepat, pengeluaran bulan ini, dan streak mencatat" },
  { src: "/landing/hp-suara.webp", alt: "Catat Suara di aplikasi Rupopi: Rupi mendengarkan lalu mencatat belanjaan" },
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
    <section ref={root} className="lp-phones" aria-labelledby="phones-title">
      <h2 id="phones-title">Semuanya ada di satu aplikasi.</h2>
      <div className="lp-phones__stage">
        {SCREENS.map((s, i) => (
          <div key={s.src} className={`lp-phone lp-phone--${i}`}>
            <Image src={s.src} alt={s.alt} width={780} height={1688} />
          </div>
        ))}
      </div>
    </section>
  );
}
