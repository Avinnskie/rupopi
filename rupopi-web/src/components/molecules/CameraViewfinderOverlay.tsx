"use client";

import React from "react";

interface CameraViewfinderOverlayProps {
  hintText?: string;
}

export function CameraViewfinderOverlay({
  hintText = "Arahkan struk di dalam bingkai",
}: CameraViewfinderOverlayProps) {
  return (
    <div className="pointer-events-none absolute inset-0 flex flex-col items-center justify-center px-7 pb-12">
      <div className="relative w-full max-w-[330px] aspect-[3/4] rounded-[26px] border border-white/55 shadow-[0_0_0_9999px_rgba(10,12,14,0.48)]" />
      <div className="mt-5 rounded-full bg-black/55 backdrop-blur-md border border-white/15 px-4 py-1.5">
        <p className="text-[12px] font-semibold text-white/90 tracking-tight">
          {hintText}
        </p>
      </div>
    </div>
  );
}
