"use client";

import React, { useRef } from "react";
import Image from "next/image";

import { TEAM } from "./copy";
import { gsap, MEDIA, ScrollTrigger, useGSAP } from "./gsap";
import { HEADING, HEADING_SIZE } from "./styles";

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
    <section
      ref={root}
      id="tim"
      className="overflow-hidden bg-page py-24 transition-colors duration-300 live:flex live:h-lvh live:items-center live:pb-bar live:pt-0"
      aria-labelledby="team-title"
    >
      <ul className="lp-team__rail grid grid-cols-[repeat(auto-fit,minmax(min(280px,100%),1fr))] gap-4 px-gutter live:flex live:w-max live:items-center live:gap-[clamp(14px,1.6vw,26px)]">
        <li className="col-span-full pb-8 live:w-[min(86vw,760px)] live:flex-none live:pb-0 live:pr-10">
          <h2 id="team-title" className={`${HEADING} ${HEADING_SIZE} max-w-[7.5em] text-balance`}>
            Rupi tidak kerja sendirian.
          </h2>
          <p className="mt-[22px] text-pretty text-[clamp(17px,1.5vw,22px)] text-ink-soft">
            Tiap urusan uang ada yang pegang.
          </p>
        </li>
        {TEAM.map((m) => (
          <li
            key={m.name}
            className={`lp-mate relative flex flex-col overflow-hidden rounded-[36px] px-7 pt-[30px] live:h-[min(70svh,600px)] live:w-[min(78vw,400px,52svh)] live:flex-none live:justify-between ${m.tint}`}
          >
            <h3 className={`${HEADING} text-[clamp(28px,2.7vw,40px)]`}>{m.name}</h3>
            <p className="mt-2.5 max-w-[17em] text-pretty text-[17px] leading-[1.4]">{m.body}</p>
            <Image
              src={`/landing/${m.img}.webp`}
              alt=""
              width={768}
              height={768}
              className="-ml-7 mt-3 block h-auto w-[calc(100%+28px)] max-w-none origin-[20%_100%] live:mt-auto"
            />
          </li>
        ))}
      </ul>
    </section>
  );
}
