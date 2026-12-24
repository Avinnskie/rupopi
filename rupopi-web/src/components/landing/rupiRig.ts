import { RUPI_SMILE, type RupiMood } from "./RupiMascot";
import { gsap } from "./gsap";

/** Sejauh apa pupil boleh bergeser, dalam satuan viewBox (176 x 154). */
const PUPIL_REACH = 4.4;

export interface RupiRig {
  /** Arah pandang, -1 sampai 1 untuk tiap sumbu. */
  look: (x: number, y: number) => void;
  /** Pandang ke titik layar, misalnya posisi kursor. */
  lookAt: (clientX: number, clientY: number) => void;
  mood: (mood: RupiMood, duration?: number) => void;
  blink: () => void;
  jump: () => gsap.core.Timeline;
  ears: (degrees: number, duration?: number) => void;
}

/**
 * Menghidupkan SVG Rupi dengan GSAP. Panggil di dalam useGSAP supaya semua
 * tween ikut dibersihkan saat komponennya dilepas.
 */
export function createRupiRig(
  svg: SVGSVGElement,
  { idle = true }: { idle?: boolean } = {}
): RupiRig {
  const q = gsap.utils.selector(svg);
  const pupils = q(".rupi-pupil");
  const eyes = q(".rupi-eye");
  const stars = q(".rupi-star");
  const smile = q(".rupi-smile");
  const earL = q(".rupi-ear-l");
  const earR = q(".rupi-ear-r");

  gsap.set(q(".rupi-eye-l"), { svgOrigin: "56.6 114" });
  gsap.set(q(".rupi-eye-r"), { svgOrigin: "119.5 114" });
  gsap.set(earL, { svgOrigin: "66 54" });
  gsap.set(earR, { svgOrigin: "110 54" });
  gsap.set(stars, { transformOrigin: "50% 50%" });
  gsap.set(svg, { transformOrigin: "50% 100%" });

  const px = gsap.quickTo(pupils, "x", { duration: 0.45, ease: "power3" });
  const py = gsap.quickTo(pupils, "y", { duration: 0.45, ease: "power3" });

  const look = (x: number, y: number) => {
    const len = Math.hypot(x, y) || 1;
    const k = Math.min(1, len) / len;
    px(x * k * PUPIL_REACH);
    py(y * k * PUPIL_REACH * 0.8);
  };

  const lookAt = (clientX: number, clientY: number) => {
    const box = svg.getBoundingClientRect();
    if (box.width === 0) return;
    const dx = clientX - (box.left + box.width / 2);
    const dy = clientY - (box.top + box.height * 0.73);
    look(dx / (box.width * 0.6), dy / (box.width * 0.6));
  };

  const blink = () => {
    gsap
      .timeline({ defaults: { overwrite: "auto" } })
      .to(eyes, { scaleY: 0.06, duration: 0.07, ease: "power2.in" })
      .to(eyes, { scaleY: 1, duration: 0.16, ease: "power2.out" });
  };

  const mood = (next: RupiMood, duration = 0.35) => {
    const happy = next === "happy";
    gsap.to(smile, { attr: { d: RUPI_SMILE[next] }, duration, overwrite: "auto" });
    gsap.to(stars, {
      opacity: happy ? 1 : 0,
      scale: happy ? 1 : 0.2,
      rotation: happy ? 0 : -60,
      duration,
      ease: happy ? "back.out(2.4)" : "power2.in",
      overwrite: "auto",
    });
  };

  const ears = (degrees: number, duration = 0.5) => {
    gsap.to(earL, { rotation: -degrees, duration, ease: "power3.out", overwrite: "auto" });
    gsap.to(earR, { rotation: degrees, duration, ease: "power3.out", overwrite: "auto" });
  };

  const jump = () =>
    gsap
      .timeline()
      .to(svg, { scaleX: 1.08, scaleY: 0.86, duration: 0.13, ease: "power2.out" })
      .to(svg, { scaleX: 0.95, scaleY: 1.07, yPercent: -13, duration: 0.24, ease: "power2.out" })
      .to(earL, { rotation: -15, duration: 0.24 }, "<")
      .to(earR, { rotation: 15, duration: 0.24 }, "<")
      .to(svg, { yPercent: 0, duration: 0.22, ease: "power2.in" })
      .to(svg, { scaleX: 1.07, scaleY: 0.9, duration: 0.09, ease: "power1.out" })
      .to(svg, { scaleX: 1, scaleY: 1, duration: 0.7, ease: "elastic.out(1.1,0.35)" })
      .to([earL, earR], { rotation: 0, duration: 0.9, ease: "elastic.out(1.2,0.3)" }, "<-0.05");

  if (idle) {
    const next = () => {
      blink();
      gsap.delayedCall(gsap.utils.random(2.2, 5.2), next);
    };
    gsap.delayedCall(2.4, next);
  }

  return { look, lookAt, mood, blink, jump, ears };
}
