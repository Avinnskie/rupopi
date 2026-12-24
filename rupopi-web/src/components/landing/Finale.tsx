"use client";

import React, { useRef } from "react";

import { DOWNLOAD, PLATFORMS } from "./download";
import { RupiMascot } from "./RupiMascot";
import { gsap, MEDIA, SplitText, useGSAP } from "./gsap";
import { createRupiRig } from "./rupiRig";

const STAR =
  "M50 0C54 30 70 47 100 50C70 54 54 70 50 100C46 70 30 54 0 50C30 47 46 30 50 0Z";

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
          .from(q(".lp-night .lp-actions, .lp-night__small"), { y: 30, autoAlpha: 0, duration: 0.3, stagger: 0.08 }, 1.5)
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
    <section ref={root} id="download" className="lp-finale" aria-labelledby="finale-title">
      <div className="lp-eye">
        <div className="lp-eye__face" aria-hidden>
          <RupiMascot />
        </div>
        <div className="lp-night">
          {Array.from({ length: 11 }, (_, i) => (
            <svg key={i} className={`lp-star lp-star--${i}`} viewBox="0 0 100 100" aria-hidden>
              <path d={STAR} fill="#FBF2E2" />
            </svg>
          ))}
          <h2 id="finale-title" tabIndex={-1}>Mulai dari satu struk.</h2>
          <div className="lp-actions">
            {PLATFORMS.map(({ key, name }) => {
              const url = DOWNLOAD[key];
              if (url === null) return null;
              return url ? (
                <a key={key} href={url} className="lp-btn lp-btn--rupi">
                  Download untuk {name}
                </a>
              ) : (
                <span key={key} className="lp-btn lp-btn--night">
                  {name}, segera hadir
                </span>
              );
            })}
          </div>
          <p className="lp-night__small">
            Semua fitur utamanya gratis. Angka di halaman ini hanya contoh.
          </p>
        </div>
      </div>
    </section>
  );
}
