"use client";

import { useSyncExternalStore } from "react";

export class ApiError extends Error {
  constructor(
    message: string,
    readonly status = 0,
    readonly fields: Record<string, string> = {}
  ) {
    super(message);
  }
}

/** Semua permintaan ke server. Pesan kesalahannya siap ditampilkan apa adanya. */
export async function post<T = object>(path: string, body: unknown, method = "POST"): Promise<T> {
  let response: Response;
  try {
    response = await fetch(path, {
      method,
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(body),
      signal: AbortSignal.timeout(25_000),
    });
  } catch {
    throw new ApiError("Koneksinya terputus. Isianmu masih ada di sini, coba lagi.");
  }
  const data = await response.json().catch(() => null);
  if (!response.ok || !data?.ok) {
    throw new ApiError(data?.message ?? "Ada gangguan di server. Coba lagi sebentar.", response.status, data?.fields);
  }
  return data as T;
}

/**
 * Kunci tautan pribadi. Dibuat di HP pendaftar, jadi pengiriman ulang karena
 * sinyal jelek tetap memakai kunci yang sama dan tidak terdaftar dua kali.
 */
export function newManageToken(): string {
  const bytes = crypto.getRandomValues(new Uint8Array(32));
  return btoa(String.fromCharCode(...bytes))
    .replaceAll("+", "-")
    .replaceAll("/", "_")
    .replace(/=+$/, "");
}

const onHashChange = (notify: () => void) => {
  window.addEventListener("hashchange", notify);
  return () => window.removeEventListener("hashchange", notify);
};

/** Bagian setelah tanda # tidak pernah dikirim browser ke server atau ke situs lain. */
export const useHashToken = (): string | null =>
  useSyncExternalStore(
    onHashChange,
    () => window.location.hash.slice(1),
    () => null
  );
