"use client";

import React from "react";
import { Moon, Sun } from "lucide-react";

import { useTheme } from "@/components/providers/ThemeProvider";

interface ThemeToggleProps {
  className?: string;
  variant?: "surface" | "soft";
}

/**
 * Tombol tunggal untuk beralih antara mode terang dan gelap.
 * Ikon matahari/bulan dirender bersamaan lewat kelas `dark:` agar tidak berkedip saat hidrasi.
 */
export function ThemeToggle({ className = "", variant = "soft" }: Readonly<ThemeToggleProps>) {
  const { isDark, toggleTheme } = useTheme();
  const label = isDark ? "Ganti ke mode terang" : "Ganti ke mode gelap";

  const tone =
    variant === "surface"
      ? "bg-card text-ink-main ring-1 ring-ink-main/10 hover:bg-mist"
      : "bg-mist text-ink-main hover:bg-ink-main/10";

  return (
    <button
      type="button"
      onClick={toggleTheme}
      aria-label={label}
      title={label}
      className={[
        "inline-flex size-11 shrink-0 cursor-pointer items-center justify-center rounded-full transition-colors duration-200",
        "focus-visible:outline-3 focus-visible:outline-offset-2 focus-visible:outline-ink-main",
        tone,
        className,
      ]
        .filter(Boolean)
        .join(" ")}
    >
      <Moon className="size-[19px] dark:hidden" strokeWidth={2.2} aria-hidden />
      <Sun className="hidden size-[19px] dark:block" strokeWidth={2.2} aria-hidden />
    </button>
  );
}
