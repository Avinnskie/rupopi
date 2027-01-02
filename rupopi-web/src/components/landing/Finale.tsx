"use client";

import React, { useRef } from "react";

import { DOWNLOAD, isReleased, PLATFORMS } from "./download";
import { MainCta } from "./MainCta";
import { RupiMascot } from "./RupiMascot";
import { gsap, MEDIA, SplitText, useGSAP } from "./gsap";
import { createRupiRig } from "./rupiRig";
import { BUTTON } from "./styles";

const STAR =
  "M50 0C54 30 70 47 100 50C70 54 54 70 50 100C46 70 30 54 0 50C30 47 46 30 50 0Z";

/** Di layar sempit bintangnya menjauh dari judul dan catatan kecil. */
const STARS = [
  "left-[8%] top-[16%] w-[74px] max-desk:top-[10%] max-desk:w-[58px]",
  "left-[21%] top-[30%] w-[26px] max-desk:top-[21%]",
  "left-[13%] top-[66%] w-10 max-desk:left-[5%] max-desk:top-[70%]",
  "left-[32%] top-[14%] w-5 max-desk:top-[9%]",
  "left-[5%] top-[44%] w-[30px]",
  "left-[28%] top-[82%] w-[22px] max-desk:top-[73%]",
  "right-[10%] top-[22%] w-14 max-desk:top-[15%] max-desk:w-[46px]",
  "right-[26%] top-[13%] w-6 max-desk:top-[8%]",
  "right-[5%] top-[56%] w-[34px] max-desk:top-[62%]",
  "right-[15%] top-[74%] w-[62px] max-desk:top-[71%] max-desk:w-[46px]",
  "right-[33%] top-[86%] w-[18px] max-desk:top-[76%]",
];

export function Finale() {
  const root = useRef<HTMLElement>(null);

  useGSAP(
    () => {
      const mm = gsap.matchMedia();
      mm.add({ motion: MEDIA.motion, desktop: MEDIA.desktop }, (ctx) => {
        const { motion, desktop } = ctx.conditions as Record<string, boolean>;
        if (!motion) return;
        const q = gsap.utils.selector(root.current);
        const stage = q(".lp-eye")[0] as HTMLElement;
        const face = q(".lp-eye__face")[0] as HTMLElement;
        const svg = face.querySelector("svg") as SVGSVGElement;
        createRupiRig(svg, { idle: false });

        // Titik tengah pupil kanan Rupi, dihitung dari layout wajah raksasa
        const pupil = () => ({
          x: face.offsetLeft + face.offsetWidth * (119.5 / 176),
          y: face.offsetTop + face.offsetHeight * (112.9 / 154),
        });

        // Malam tumbuh dari titik tengah pupil, ke mana pun wajahnya bergeser
        const night = q(".lp-night")[0] as HTMLElement;
        const lens = { r: 0 };
        const openNight = () => {
          const p = pupil();
          const x = p.x + Number(gsap.getProperty(face, "x"));
          const y = p.y + Number(gsap.getProperty(face, "y"));
          night.style.clipPath = `circle(${lens.r}px at ${x}px ${y}px)`;
        };
        openNight();

        const split = SplitText.create(q(".lp-night h2"), { type: "words,chars" });
        gsap.set(night, { autoAlpha: 1 });

        const tl = gsap.timeline({
          defaults: { ease: "none" },
          onUpdate: openNight,
          scrollTrigger: {
            trigger: stage,
            start: "top top",
            end: () => `+=${window.innerHeight * (desktop ? 1.9 : 1.6)}`,
            pin: true,
            scrub: 0.5,
            invalidateOnRefresh: true,
          },
        });

        tl.fromTo(q(".rupi-ear-l"), { rotation: 6 }, { rotation: -8, duration: 0.5 }, 0)
          .fromTo(q(".rupi-ear-r"), { rotation: -6 }, { rotation: 8, duration: 0.5 }, 0)
          .to(q(".rupi-star"), { opacity: 1, duration: 0.2 }, 0.1)
          .fromTo(q(".rupi-star"), { scale: 0.2, transformOrigin: "50% 50%" }, { scale: 1, rotation: 90, duration: 0.45, ease: "back.out(2)" }, 0.1)
          .to(q(".rupi-star"), { scale: 0, duration: 0.2, ease: "power2.in" }, 0.55)
          // Geser dulu sampai matanya di tengah, baru membesar
          .to(
            face,
            {
              x: () => window.innerWidth / 2 - pupil().x,
              y: () => window.innerHeight / 2 - pupil().y,
              duration: 0.5,
              ease: "power2.inOut",
            },
            0.35
          )
          .to(
            face,
            {
              scale: desktop ? 2.6 : 3,
              transformOrigin: () =>
                `${pupil().x - face.offsetLeft}px ${pupil().y - face.offsetTop}px`,
              duration: 1,
              ease: "power2.in",
            },
            0.35
          )
          // Pupilnya melebar sampai jadi malam
          .fromTo(
            lens,
            { r: 0 },
            {
              r: () => Math.hypot(stage.offsetWidth, stage.offsetHeight) * 0.62,
              duration: 0.75,
              ease: "power2.in",
            },
            0.62
          )
          .from(
            q(".lp-star"),
            {
              scale: 0,
              rotation: -120,
              transformOrigin: "50% 50%",
              stagger: { each: 0.03, from: "random" },
              duration: 0.4,
              ease: "back.out(2)",
            },
            1.2
          )
          .from(
            split.chars,
            { yPercent: 60, autoAlpha: 0, duration: 0.3, stagger: 0.012, ease: "power2.out" },
            1.24
          )
          .from(q(".lp-actions, .lp-night__small"), { y: 30, autoAlpha: 0, duration: 0.3, stagger: 0.08 }, 1.5)
          .to({}, { duration: 0.35 });

        gsap.to(q(".lp-star path"), {
          scale: 0.55,
          transformOrigin: "50% 50%",
          duration: () => gsap.utils.random(1.1, 2.4),
          ease: "sine.inOut",
          yoyo: true,
          repeat: -1,
          stagger: { each: 0.2, from: "random" },
        });

        return () => {
          split.revert();
          night.style.clipPath = "";
        };
      });
    },
    { scope: root }
  );

  return (
    <section ref={root} id="download" aria-labelledby="finale-title">
      <div className="lp-eye relative h-lvh overflow-hidden bg-rupi">
        {/* Wajah Rupi memenuhi layar: hanya mata dan senyumnya yang terlihat */}
        <div
          className="lp-eye__face absolute left-1/2 top-[50svh] -ml-[95vw] -mt-[125.4vw] aspect-[176/154] w-[190vw]"
          aria-hidden
        >
          <RupiMascot className="block w-full" />
        </div>
        <div className="lp-night absolute inset-0 flex flex-col items-center justify-center gap-[38px] bg-night px-gutter pb-[calc(60px+var(--spacing-bar))] pt-20 text-center text-cream">
          {STARS.map((place) => (
            <svg key={place} className={`lp-star absolute overflow-visible ${place}`} viewBox="0 0 100 100" aria-hidden>
              <path d={STAR} fill="#FBF2E2" />
            </svg>
          ))}
          <h2
            id="finale-title"
            tabIndex={-1}
            className="relative max-w-[8em] text-balance font-display text-[clamp(3.2rem,10vw,10.5rem)] font-extrabold leading-[0.92] tracking-[-0.03em] focus:outline-none"
          >
            Mulai dari satu struk.
          </h2>
          {isReleased ? (
            <div className="lp-actions relative flex flex-wrap justify-center gap-2.5">
              {PLATFORMS.map(({ key, name }) => {
                const url = DOWNLOAD[key];
                if (url === null) return null;
                return url ? (
                  <a key={key} href={url} data-press className={`${BUTTON} bg-rupi text-night`}>
                    Download untuk {name}
                  </a>
                ) : (
                  <span key={key} data-press className={`${BUTTON} bg-[#443a4b] text-cream`}>
                    {name}, segera hadir
                  </span>
                );
              })}
            </div>
          ) : (
            <div className="lp-actions relative flex max-w-[27rem] flex-col items-center gap-7">
              <p className="text-pretty text-[18px] leading-relaxed">
                Rupopi sedang dalam closed beta terbatas untuk 20–30 peserta terpilih: aplikasi Android (segera tersedia)
                dan versi web/PWA untuk iPhone.
              </p>
              <MainCta download="Download" className={`${BUTTON} bg-rupi text-night`} />
            </div>
          )}
          <p className="lp-night__small absolute inset-x-gutter bottom-[calc(max(26px,env(safe-area-inset-bottom,0px))+var(--spacing-bar))] text-pretty text-[15px] text-[#b9adbf]">
            Semua fitur utamanya gratis. Angka di halaman ini hanya contoh.
          </p>
        </div>
      </div>
    </section>
  );
}
