import { createHash, timingSafeEqual } from "node:crypto";

import { cronSecret, isStorageReady } from "@/server/early-access/config";
import { reply } from "@/server/early-access/http";
import { purgeExpired } from "@/server/early-access/registrations";

const digest = (value: string) => createHash("sha256").update(value).digest();

/** Dipanggil penjadwal Vercel sekali sehari dengan CRON_SECRET. */
export async function GET(request: Request): Promise<Response> {
  const given = request.headers.get("authorization") ?? "";
  if (cronSecret.length < 16 || !timingSafeEqual(digest(given), digest(`Bearer ${cronSecret}`))) {
    return reply({ ok: false }, 401);
  }
  if (!isStorageReady) return reply({ ok: true, skipped: true });
  return reply({ ok: true, ...(await purgeExpired()) });
}
