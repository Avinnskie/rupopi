"use client";

import React from "react";
import Link from "next/link";

import { isReleased, linkForThisDevice } from "./download";
import { gsap, MEDIA, ScrollTrigger } from "./gsap";

/** Lompat ke bagian download di ujung halaman, dengan semua adegan sudah selesai. */
function jumpToDownload() {
  window.scrollTo(0, document.documentElement.scrollHeight);
  ScrollTrigger.update();
  ScrollTrigger.getAll().forEach((t) => {
    // getTween() bernilai 0 bila scrub-nya tanpa jeda
    const scrub = t.getTween();
    if (scrub) scrub.progress(1);
  });
  document.getElementById("finale-title")?.focus({ preventScroll: true });
}

/** Layar tertutup kuning Rupi dari titik yang ditekan, lalu membuka di bagian download. */
function diveToDownload(x: number, y: number) {
  const root = document.querySelector(".lp");
  if (!root || !window.matchMedia(MEDIA.motion).matches) {
    jumpToDownload();
    return;
  }
  if (root.querySelector(".lp-wipe")) return;

  const w = window.innerWidth;
  const h = window.innerHeight;
  const full = Math.hypot(w, h);
  const wipe = document.createElement("div");
  wipe.className = "lp-wipe fixed inset-0 z-80 bg-rupi";
  root.append(wipe);

  gsap
    .timeline({ onComplete: () => wipe.remove() })
    .fromTo(
      wipe,
      { clipPath: `circle(0px at ${x}px ${y}px)` },
      { clipPath: `circle(${full}px at ${x}px ${y}px)`, duration: 0.6, ease: "power3.in" }
    )
    .add(jumpToDownload)
    .fromTo(
      wipe,
      { clipPath: `circle(${full * 0.55}px at ${w / 2}px ${h / 2}px)` },
      {
        clipPath: `circle(0px at ${w / 2}px ${h / 2}px)`,
        duration: 0.75,
        ease: "power3.inOut",
        immediateRender: false,
      },
      "+=0.12"
    );
}

/** Tombol utama landing page: pendaftaran Early Access dulu, download setelah rilis. */
export function MainCta({ className, download }: Readonly<{ className?: string; download: string }>) {
  if (isReleased) return <DownloadLink className={className}>{download}</DownloadLink>;
  return (
    <Link href="/early-access/" data-press className={className}>
      Daftar Early Access
    </Link>
  );
}

/** Tombol download: di HP langsung ke tokonya, selain itu ke bagian download. */
function DownloadLink({
  className,
  children,
}: Readonly<{ className?: string; children: React.ReactNode }>) {
  const onClick = (e: React.MouseEvent<HTMLAnchorElement>) => {
    e.preventDefault();
    const url = linkForThisDevice();
    if (url) {
      window.location.assign(url);
      return;
    }
    const box = e.currentTarget.getBoundingClientRect();
    diveToDownload(e.clientX || box.left + box.width / 2, e.clientY || box.top + box.height / 2);
  };

  return (
    <a href="#download" data-press className={className} onClick={onClick}>
      {children}
    </a>
  );
}
