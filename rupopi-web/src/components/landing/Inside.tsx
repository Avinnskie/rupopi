"use client";

import React, { useRef } from "react";

import { gsap, MEDIA, SplitText, useGSAP } from "./gsap";

/** Siluet uang kertas yang sama dengan telinga Rupi. */
function Note({ className }: { className: string }) {
  return (
    <svg className={`lp-float absolute overflow-visible ${className}`} viewBox="28 -2 60 60" aria-hidden>
      <path
        d="M40.2 53.8C33 27.1 30.3 13.6 32 13.2C33.8 13 44.5 8.8 64 0.5C65.9 -0.2 66.9 0.7 67 3C70.6 29.6 76 46 83.2 52.3L40.2 53.8Z"
        fill="#41CAFA"
      />
      <circle cx="55.4" cy="31.8" r="11.9" fill="#AAE8FF" />
    </svg>
  );
}

function Coin({ className }: { className: string }) {
  return (
    <svg className={`lp-float absolute overflow-visible ${className}`} viewBox="0 0 60 60" aria-hidden>
      <circle cx="30" cy="30" r="30" fill="#FFDF8E" />
      <circle cx="30" cy="30" r="17" fill="#FFF1CC" />
    </svg>
  );
}

function Slip({ className }: { className: string }) {
  return (
    <svg className={`lp-float absolute overflow-visible ${className}`} viewBox="0 0 80 112" aria-hidden>
      <path d="M0 8L10 0L20 8L30 0L40 8L50 0L60 8L70 0L80 8V104L70 112L60 104L50 112L40 104L30 112L20 104L10 112L0 104Z" fill="#FBF2E2" />
      <path d="M14 30H54M14 46H64M14 62H46M14 82H64" stroke="#E9B94F" strokeWidth="6" strokeLinecap="round" />
    </svg>
  );
}

export function Inside() {
  const root = useRef<HTMLElement>(null);

  useGSAP(
    () => {
      const mm = gsap.matchMedia();
      mm.add(MEDIA.motion, () => {
        const q = gsap.utils.selector(root.current);
        const split = SplitText.create(q("p"), { type: "words" });

        gsap.fromTo(
          split.words,
          { opacity: 0.16 },
          {
            opacity: 1,
            stagger: 0.12,
            ease: "none",
            scrollTrigger: {
              trigger: q("p"),
              start: "top 78%",
              end: "bottom 48%",
              scrub: 0.4,
            },
          }
        );

        q(".lp-float").forEach((el, i) => {
          gsap.fromTo(
            el,
            { yPercent: 90 + (i % 3) * 70, rotation: (i % 2 ? 1 : -1) * (30 + i * 9) },
            {
              yPercent: -120 - (i % 3) * 80,
              rotation: (i % 2 ? -1 : 1) * (18 + i * 7),
              ease: "none",
              scrollTrigger: {
                trigger: root.current,
                start: "top bottom",
                end: "bottom top",
                scrub: 0.4 + (i % 3) * 0.3,
              },
            }
          );
        });

        return () => split.revert();
      });
    },
    { scope: root }
  );

  return (
    <section
      ref={root}
      className="relative overflow-hidden bg-rupi px-gutter pb-[30svh] pt-[24svh] text-night"
      aria-label="Kenapa Rupopi"
    >
      <Note className="left-[-2%] top-[20%] w-[clamp(80px,13vw,200px)]" />
      <Slip className="right-[3%] top-[14%] w-[clamp(60px,9vw,140px)]" />
      <Coin className="right-[15%] top-[58%] w-[clamp(46px,6vw,92px)]" />
      <Slip className="left-[7%] top-[78%] w-[clamp(54px,7vw,110px)]" />
      <Note className="right-[-1%] top-[84%] w-[clamp(80px,11vw,170px)]" />
      <Coin className="left-[34%] top-[88%] w-[clamp(38px,5vw,76px)]" />
      <p className="relative mx-auto max-w-[15.5em] text-pretty font-display text-[clamp(2.3rem,6vw,6rem)] font-extrabold leading-[1.04] tracking-[-0.03em]">
        Isi dompet itu berantakan. Struk kusut, tagihan yang hampir lupa, uang
        titipan teman. Rupi merapikan semuanya.
      </p>
    </section>
  );
}
