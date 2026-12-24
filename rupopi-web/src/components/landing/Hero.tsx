"use client";

import React, { useRef } from "react";

import { DownloadLink } from "./DownloadLink";
import { RupiMascot } from "./RupiMascot";
import { gsap, MEDIA, SplitText, useGSAP } from "./gsap";
import { createRupiRig, type RupiRig } from "./rupiRig";

const CLOUD =
  "M28 78C10 78 0 66 0 53C0 40 11 31 25 32C28 14 45 2 64 3C82 4 95 15 99 30C104 26 111 24 118 25C133 27 143 39 142 52C141 67 130 78 114 78Z";

/** Punggung bukit tengah, dipakai sebagai jalur mobil. */
const RIDGE =
  "M-160 740C-90 724 -50 700 0 670C150 580 360 566 560 660C720 734 880 744 1040 690C1220 628 1420 600 1600 676C1680 716 1720 736 1780 760";

const COINS = Array.from({ length: 12 }, (_, i) => i);

function Scenery() {
  return (
    <svg
      className="lp-hero__land"
      viewBox="0 0 1600 900"
      preserveAspectRatio="xMidYMax slice"
      aria-hidden
    >
      <g className="lp-halo">
        <circle cx="800" cy="640" r="700" fill="#B9EDFF" />
        <circle cx="800" cy="640" r="520" fill="#C9F2FF" />
        <circle cx="800" cy="640" r="360" fill="#DBF7FF" />
      </g>
      <g className="lp-hill lp-hill--back">
        <path
          d="M0 640C130 560 330 540 520 610C700 676 900 690 1080 610C1260 530 1450 540 1600 610V900H0Z"
          fill="#A5D84A"
        />
        <g fill="#7DB52F">
          <rect x="452" y="560" width="9" height="46" rx="4" fill="#5E8F1E" />
          <ellipse cx="456" cy="536" rx="30" ry="40" />
          <rect x="1168" y="528" width="9" height="46" rx="4" fill="#5E8F1E" />
          <ellipse cx="1172" cy="500" rx="34" ry="46" />
          <rect x="1236" y="528" width="8" height="34" rx="4" fill="#5E8F1E" />
          <ellipse cx="1240" cy="514" rx="24" ry="31" />
          <rect x="92" y="548" width="9" height="46" rx="4" fill="#5E8F1E" />
          <ellipse cx="96" cy="528" rx="32" ry="42" />
        </g>
      </g>
      <image
        className="lp-house"
        href="/landing/goal_home.webp"
        x="208"
        y="404"
        width="190"
        height="190"
      />
      {/* Mobil melaju di punggung bukit, rodanya tertutup rumput */}
      <g className="lp-car">
        <image href="/landing/goal_car.webp" x="-66" y="-112" width="132" height="132" />
      </g>
      <g className="lp-hill lp-hill--mid">
        <path
          d="M0 670C150 580 360 566 560 660C720 734 880 744 1040 690C1220 628 1420 600 1600 676V900H0Z"
          fill="#BDE95A"
        />
      </g>
    </svg>
  );
}

export function Hero() {
  const root = useRef<HTMLElement>(null);
  const rig = useRef<RupiRig | null>(null);

  const { contextSafe } = useGSAP(
    () => {
      const scope = root.current!;
      const q = gsap.utils.selector(scope);
      const svg = q(".lp-rupi svg")[0] as unknown as SVGSVGElement;
      const mm = gsap.matchMedia();

      mm.add(
        { motion: MEDIA.motion, desktop: MEDIA.desktop, reduced: "(prefers-reduced-motion: reduce)" },
        (ctx) => {
          const { motion, desktop } = ctx.conditions as Record<string, boolean>;
          if (!motion) {
            gsap.set(q("[data-intro]"), { autoAlpha: 1 });
            gsap.set(q(".lp-car"), { x: 1290, y: 640 });
            return;
          }

          const rupi = createRupiRig(svg);
          rig.current = rupi;

          /* ---------- Masuk ---------- */
          const split = SplitText.create(q(".lp-hero h1"), {
            type: "lines,chars",
            mask: "lines",
            linesClass: "lp-line",
          });

          gsap.set(q("[data-intro]"), { autoAlpha: 1 });
          gsap.set(q(".lp-car"), { x: -220, y: 740, svgOrigin: "0 0" });

          const intro = gsap.timeline({ defaults: { ease: "rupi" } });
          intro
            .from(q(".lp-halo circle"), {
              scale: 0,
              transformOrigin: "50% 50%",
              duration: 1.5,
              stagger: { each: 0.09, from: "end" },
            })
            .from(q(".lp-hill--back"), { yPercent: 70, duration: 1.2 }, 0.1)
            .from(q(".lp-hill--mid"), { yPercent: 90, duration: 1.2 }, 0.18)
            .from(q(".lp-hero__front"), { yPercent: 110, duration: 1.2 }, 0.26)
            .from(q(".lp-rupi__rise"), { yPercent: 96, duration: 1.25, ease: "back.out(1.25)" }, 0.55)
            .add(() => rupi.look(0, -1), 0.55)
            .fromTo(
              q(".rupi-ear-l"),
              { rotation: 34 },
              { rotation: 0, duration: 1.7, ease: "elastic.out(1.1,0.34)" },
              0.95
            )
            .fromTo(
              q(".rupi-ear-r"),
              { rotation: -34 },
              { rotation: 0, duration: 1.7, ease: "elastic.out(1.1,0.34)" },
              1.02
            )
            .from(
              split.chars,
              { yPercent: 115, rotation: 7, duration: 0.9, stagger: 0.022 },
              0.7
            )
            .from(
              q(".lp-house"),
              { scaleY: 0, transformOrigin: "50% 100%", duration: 0.9, ease: "elastic.out(1,0.5)" },
              1.2
            )
            .from(
              q(".lp-cloud"),
              {
                x: (i) => (i % 2 ? 1 : -1) * window.innerWidth * 0.5,
                autoAlpha: 0,
                duration: 1.8,
                stagger: 0.08,
              },
              0.35
            )
            .from(q(".lp-hero__foot > *"), { y: 40, autoAlpha: 0, duration: 0.9, stagger: 0.12 }, 1.35)
            .add(() => rupi.look(0, 0), 1.9)
            .add(() => rupi.blink(), 2.1);

          /* ---------- Hidup terus ---------- */
          gsap.to(q(".lp-car"), {
            motionPath: { path: RIDGE, autoRotate: true },
            duration: 28,
            ease: "none",
            repeat: -1,
            delay: 1.6,
          });
          gsap.to(q(".lp-cloud path"), {
            x: (i) => (i % 2 ? -16 : 16),
            duration: (i) => 5 + i,
            ease: "sine.inOut",
            yoyo: true,
            repeat: -1,
          });

          const onMove = (e: PointerEvent) => rupi.lookAt(e.clientX, e.clientY);
          window.addEventListener("pointermove", onMove, { passive: true });

          /* ---------- Gulir: kamera masuk ke dalam dompet ---------- */
          // Dihitung dari layout, bukan dari posisi saat intro masih berjalan.
          const target = () => {
            const slot = q(".lp-rupi")[0] as HTMLElement;
            return {
              x: slot.offsetLeft + slot.offsetWidth * 0.5,
              y: slot.offsetTop + slot.offsetHeight * (70 / 154),
            };
          };

          // Lingkaran kuning selalu mengikuti Rupi yang sedang membesar
          const scene = q(".lp-scene")[0] as HTMLElement;
          const cover = q(".lp-dive")[0] as HTMLElement;
          const lens = { r: 0 };
          const openWallet = () => {
            const y = target().y + Number(gsap.getProperty(scene, "y"));
            cover.style.clipPath = `circle(${lens.r}px at 50% ${y}px)`;
          };
          openWallet();

          const dive = gsap.timeline({
            defaults: { ease: "none" },
            onUpdate: openWallet,
            scrollTrigger: {
              trigger: scope,
              start: "top top",
              end: () => `+=${window.innerHeight * (desktop ? 1.5 : 1.2)}`,
              pin: true,
              scrub: 0.5,
              invalidateOnRefresh: true,
            },
          });
          dive
            .to(q(".lp-hero__title"), { yPercent: -70, autoAlpha: 0, duration: 0.32, ease: "power1.in" }, 0)
            .to(q(".lp-hero__foot"), { y: 90, autoAlpha: 0, duration: 0.22, ease: "power1.in" }, 0)
            .to(
              scene,
              {
                scale: desktop ? 3.4 : 3,
                transformOrigin: () => `${target().x}px ${target().y}px`,
                y: () => window.innerHeight * 0.5 - target().y,
                duration: 1,
                ease: "power2.in",
              },
              0
            )
            .fromTo(
              lens,
              { r: 0 },
              {
                r: () => Math.hypot(scope.offsetWidth, scope.offsetHeight) * 0.62,
                duration: 0.62,
                ease: "power2.in",
              },
              0.38
            );

          return () => {
            window.removeEventListener("pointermove", onMove);
            split.revert();
            cover.style.clipPath = "";
            rig.current = null;
          };
        }
      );
    },
    { scope: root }
  );

  /** Colek Rupi: lompat, mata berbintang, koin berhamburan. */
  const poke = () => {
    const rupi = rig.current;
    if (!rupi || !root.current) return;
    const coins = root.current.querySelectorAll(".lp-coin");
    contextSafe(() => {
      rupi.jump();
      rupi.mood("happy", 0.25);
      gsap.delayedCall(1.5, () => rupi.mood("calm"));
      gsap.killTweensOf(coins);
      gsap.set(coins, { x: 0, y: 0, rotation: 0, scale: () => gsap.utils.random(0.6, 1.15), autoAlpha: 1 });
      gsap.to(coins, {
        duration: 1.9,
        physics2D: {
          velocity: () => gsap.utils.random(420, 860),
          angle: () => gsap.utils.random(-128, -52),
          gravity: 1500,
        },
        rotation: () => gsap.utils.random(-360, 360),
        ease: "none",
      });
      gsap.to(coins, { autoAlpha: 0, duration: 0.3, delay: 1.4 });
    })();
  };

  return (
    <section ref={root} className="lp-hero" aria-labelledby="hero-title">
      <div className="lp-scene">
        <div data-intro className="lp-hero__sky">
          <Scenery />
        </div>

        <div className="lp-clouds" aria-hidden>
          {["a", "b", "c", "d"].map((k) => (
            <svg key={k} data-intro className={`lp-cloud lp-cloud--${k}`} viewBox="-20 0 182 80">
              <path d={CLOUD} fill="#fff" />
            </svg>
          ))}
        </div>

        <div className="lp-rupi">
          <div data-intro className="lp-rupi__rise">
            <button type="button" onClick={poke} aria-label="Colek Rupi" className="lp-rupi__btn">
              <RupiMascot title="Rupi, maskot Rupopi: dompet kuning dengan telinga dari uang kertas" />
            </button>
            <div className="lp-coins" aria-hidden>
              {COINS.map((i) => (
                <span key={i} className="lp-coin" />
              ))}
            </div>
          </div>
        </div>

        <svg
          data-intro
          className="lp-hero__front"
          viewBox="0 0 1600 260"
          preserveAspectRatio="none"
          aria-hidden
        >
          <path
            d="M0 66C170 38 330 52 470 146C570 208 1030 208 1130 146C1270 52 1430 38 1600 66V260H0Z"
            fill="#D4F872"
          />
        </svg>
        <div className="lp-ground" aria-hidden />
      </div>

      <div className="lp-hero__title">
        <h1 id="hero-title" data-intro>
          Belanja tenang.
          <br />
          Rupi yang hitung.
        </h1>
      </div>

      <div className="lp-hero__foot">
        <p data-intro>
          Rupopi mencatat pengeluaranmu, mengingat tagihanmu, lalu memberi tahu
          berapa yang aman dibelanjakan hari ini.
        </p>
        <div data-intro className="lp-actions">
          <DownloadLink className="lp-btn">Download aplikasinya</DownloadLink>
        </div>
      </div>

      <div className="lp-dive" aria-hidden />
    </section>
  );
}
