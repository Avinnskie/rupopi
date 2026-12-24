"use client";

import React from "react";

interface GlassSurfaceProps {
  children: React.ReactNode;
  className?: string;
  showMeshGlow?: boolean;
  onClick?: () => void;
}

export function GlassSurface({
  children,
  className = "",
  showMeshGlow = false,
  onClick,
}: GlassSurfaceProps) {
  return (
    <div
      onClick={onClick}
      className={[
        "rounded-[24px] border border-[#E7EAE3] shadow-[0_8px_28px_rgba(17,19,21,0.035)]",
        showMeshGlow ? "rupopi-mesh-card" : "bg-white",
        onClick ? "cursor-pointer active:scale-[0.99] transition-transform" : "",
        className,
      ].join(" ")}
    >
      {children}
    </div>
  );
}
