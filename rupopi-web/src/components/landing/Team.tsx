"use client";

import React, { useRef } from "react";
import Image from "next/image";

import { TEAM } from "./copy";
import { gsap, MEDIA, ScrollTrigger, useGSAP } from "./gsap";

export function Team() {
  const root = useRef<HTMLElement>(null);

  useGSAP(
    () => {
      const mm = gsap.matchMedia();
      mm.add(MEDIA.motion, () => {
        const q = gsap.utils.selector(root.current);
        const rail = q(".lp-team__rail")[0] as HTMLElement;
        const cards = q(".lp-mate");
        const distance = () => rail.scrollWidth - window.innerWidth;

        root.current!.classList.add("is-live");

        const slide = gsap.to(rail, {
          x: () => -distance(),
          ease: "none",
          scrollTrigger: {
            trigger: root.current,
            start: "top top",
            end: () => `+=${distance()}`,
            pin: true,
            scrub: 0.5,
            invalidateOnRefresh: true,
          },
        });

        // Tiap karakter naik dari dasar kartunya saat kartu masuk layar
        cards.forEach((card) => {
          gsap.fromTo(
            card.querySelector("img"),
            { yPercent: 62, rotation: 8 },
            {
              yPercent: 0,
              rotation: 0,
              ease: "back.out(1.6)",
              scrollTrigger: {
                trigger: card,
                containerAnimation: slide,
                start: "left 96%",
                end: "left 58%",
                scrub: true,
              },
            }
          );
        });

        // Kartu condong mengikuti kecepatan gulir
        const tilt = gsap.quickTo(cards, "rotation", { duration: 0.5, ease: "power3" });
        const st = ScrollTrigger.create({
          trigger: root.current,
          start: "top top",
          end: () => `+=${distance()}`,
          onUpdate: (self) => tilt(gsap.utils.clamp(-5, 5, self.getVelocity() / -420)),
        });
        const settle = () => tilt(0);
        ScrollTrigger.addEventListener("scrollEnd", settle);

        return () => {
          st.kill();
          ScrollTrigger.removeEventListener("scrollEnd", settle);
          root.current?.classList.remove("is-live");
        };
      });
    },
    { scope: root }
  );

  return (
    <section ref={root} id="tim" className="lp-team" aria-labelledby="team-title">
      <ul className="lp-team__rail">
        <li className="lp-team__intro">
          <h2 id="team-title">Rupi tidak kerja sendirian.</h2>
          <p>Tiap urusan uang ada yang pegang.</p>
        </li>
        {TEAM.map((m) => (
          <li key={m.name} className="lp-mate" style={{ backgroundColor: m.tint }}>
            <h3>{m.name}</h3>
            <p>{m.body}</p>
            <Image src={`/landing/${m.img}.webp`} alt="" width={768} height={768} />
          </li>
        ))}
      </ul>
    </section>
  );
}
