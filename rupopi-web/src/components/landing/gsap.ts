import gsap from "gsap";
import { CustomEase } from "gsap/CustomEase";
import { MotionPathPlugin } from "gsap/MotionPathPlugin";
import { Physics2DPlugin } from "gsap/Physics2DPlugin";
import { ScrollTrigger } from "gsap/ScrollTrigger";
import { SplitText } from "gsap/SplitText";
import { useGSAP } from "@gsap/react";

gsap.registerPlugin(useGSAP, ScrollTrigger, SplitText, MotionPathPlugin, Physics2DPlugin, CustomEase);

CustomEase.create("rupi", "M0,0 C0.16,1 0.3,1 1,1");

/** Kondisi bersama untuk gsap.matchMedia di semua bagian landing page. */
export const MEDIA = {
  motion: "(prefers-reduced-motion: no-preference)",
  desktop: "(min-width: 900px)",
} as const;

export { gsap, ScrollTrigger, SplitText, useGSAP };
