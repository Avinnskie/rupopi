"use client";

import React, { createContext, useCallback, useContext, useEffect, useSyncExternalStore } from "react";

export type ThemeMode = "system" | "light" | "dark";
export type ResolvedTheme = "light" | "dark";

export const THEME_STORAGE_KEY = "rupopi-web-theme";

interface ThemeContextValue {
  mode: ThemeMode;
  resolvedTheme: ResolvedTheme;
  isDark: boolean;
  setMode: (mode: ThemeMode) => void;
  toggleTheme: () => void;
}

const ThemeContext = createContext<ThemeContextValue | null>(null);

const listeners = new Set<() => void>();

function emitChange() {
  listeners.forEach((listener) => listener());
}

function readSystemTheme(): ResolvedTheme {
  if (typeof window === "undefined") return "light";
  return window.matchMedia("(prefers-color-scheme: dark)").matches ? "dark" : "light";
}

function readStoredMode(): ThemeMode {
  if (typeof window === "undefined") return "system";
  try {
    const raw = window.localStorage.getItem(THEME_STORAGE_KEY);
    if (raw === "light" || raw === "dark" || raw === "system") return raw;
  } catch {
    // Abaikan jika penyimpanan browser tidak tersedia.
  }
  return "system";
}

type ThemeSnapshot = `${ThemeMode}:${ResolvedTheme}`;
const SERVER_SNAPSHOT: ThemeSnapshot = "system:light";

function getClientSnapshot(): ThemeSnapshot {
  const mode = readStoredMode();
  const resolved: ResolvedTheme = mode === "system" ? readSystemTheme() : mode;
  return `${mode}:${resolved}`;
}

function subscribe(callback: () => void): () => void {
  listeners.add(callback);
  if (typeof window === "undefined") {
    return () => listeners.delete(callback);
  }
  const media = window.matchMedia("(prefers-color-scheme: dark)");
  const onMediaChange = () => callback();
  const onStorage = (event: StorageEvent) => {
    if (event.key === null || event.key === THEME_STORAGE_KEY) callback();
  };
  media.addEventListener("change", onMediaChange);
  window.addEventListener("storage", onStorage);
  return () => {
    listeners.delete(callback);
    media.removeEventListener("change", onMediaChange);
    window.removeEventListener("storage", onStorage);
  };
}

function applyThemeToDom(resolved: ResolvedTheme) {
  const root = document.documentElement;
  root.classList.toggle("dark", resolved === "dark");
  root.dataset.theme = resolved;
  root.style.colorScheme = resolved;
}

export function ThemeProvider({ children }: Readonly<{ children: React.ReactNode }>) {
  const snapshot = useSyncExternalStore(subscribe, getClientSnapshot, () => SERVER_SNAPSHOT);
  const [mode, resolvedTheme] = snapshot.split(":") as [ThemeMode, ResolvedTheme];

  useEffect(() => {
    applyThemeToDom(resolvedTheme);
  }, [resolvedTheme]);

  const setMode = useCallback((nextMode: ThemeMode) => {
    try {
      window.localStorage.setItem(THEME_STORAGE_KEY, nextMode);
    } catch {
      // Tetap lanjut memperbarui DOM meski localStorage dibatasi.
    }
    const resolved: ResolvedTheme = nextMode === "system" ? readSystemTheme() : nextMode;
    applyThemeToDom(resolved);
    emitChange();
  }, []);

  const toggleTheme = useCallback(() => {
    setMode(resolvedTheme === "dark" ? "light" : "dark");
  }, [resolvedTheme, setMode]);

  return (
    <ThemeContext.Provider
      value={{
        mode,
        resolvedTheme,
        isDark: resolvedTheme === "dark",
        setMode,
        toggleTheme,
      }}
    >
      {children}
    </ThemeContext.Provider>
  );
}

export function useTheme(): ThemeContextValue {
  const ctx = useContext(ThemeContext);
  if (!ctx) {
    throw new Error("useTheme must be used within a ThemeProvider");
  }
  return ctx;
}
