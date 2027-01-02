import "server-only";

import { isEmulator } from "./config";
import { Problem } from "./problem";

const MAX_BODY = 8 * 1024;
const HEADERS = { "Cache-Control": "no-store", "X-Content-Type-Options": "nosniff" };

const ALLOWED_CLIENT_ORIGINS = new Set([
  "https://app.rupopi.com",
  "https://www.rupopi.com",
  "https://rupopi.com",
]);

export const reply = (data: unknown, status = 200, extraHeaders?: Record<string, string>): Response =>
  Response.json(data, { status, headers: extraHeaders ? { ...HEADERS, ...extraHeaders } : HEADERS });

/** Permintaan yang mengubah data hanya diterima dari situs ini sendiri. */
function assertSameSite(request: Request): void {
  const origin = request.headers.get("origin") ?? "";
  const host = request.headers.get("x-forwarded-host") ?? request.headers.get("host");
  if (!host || !URL.canParse(origin) || new URL(origin).host !== host) {
    throw new Problem(403, "Permintaan ini tidak berasal dari halaman Rupopi.");
  }
  if (!request.headers.get("content-type")?.startsWith("application/json")) {
    throw new Problem(415, "Format permintaan tidak dikenali.");
  }
}

function resolveAllowedOrigin(request: Request): string | null {
  const origin = request.headers.get("origin");
  if (!origin) return null; // Native Android/iOS client (non-browser).
  if (!URL.canParse(origin)) {
    throw new Problem(403, "Asal permintaan tidak dikenali.");
  }
  const parsed = new URL(origin);
  const host = request.headers.get("x-forwarded-host") ?? request.headers.get("host");
  if (host && parsed.host === host) return origin;
  if (ALLOWED_CLIENT_ORIGINS.has(parsed.origin)) return origin;
  if (isEmulator && (parsed.hostname === "localhost" || parsed.hostname === "127.0.0.1")) {
    return origin;
  }
  throw new Problem(403, "Permintaan tidak berasal dari alamat resmi Rupopi.");
}

function corsHeaders(origin: string | null): Record<string, string> {
  if (!origin) return {};
  return {
    "Access-Control-Allow-Origin": origin,
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Access-Control-Allow-Headers": "Content-Type, Authorization",
    Vary: "Origin",
  };
}

export function corsPreflight(request: Request): Response {
  try {
    const origin = resolveAllowedOrigin(request);
    return new Response(null, { status: 204, headers: { ...HEADERS, ...corsHeaders(origin) } });
  } catch (error) {
    if (error instanceof Problem) {
      return reply({ ok: false, message: error.message }, error.status);
    }
    return reply({ ok: false, message: "Permintaan ditolak." }, 403);
  }
}

async function readBody(request: Request, maxBytes = MAX_BODY): Promise<Record<string, unknown>> {
  if (Number(request.headers.get("content-length") ?? 0) > maxBytes) {
    throw new Problem(413, "Isi permintaan terlalu besar.");
  }
  const text = await request.text();
  if (text.length > maxBytes) throw new Problem(413, "Isi permintaan terlalu besar.");
  try {
    const data: unknown = text ? JSON.parse(text) : {};
    if (typeof data === "object" && data !== null && !Array.isArray(data)) {
      return data as Record<string, unknown>;
    }
  } catch {
    // Ditangani di bawah.
  }
  throw new Problem(400, "Isi permintaan tidak terbaca.");
}

/**
 * Bungkus untuk semua rute yang mengubah data. Kesalahan yang tidak terduga
 * tidak pernah membocorkan rinciannya, dan log-nya tidak memuat isian orang.
 */
export function mutation<C>(
  run: (body: Record<string, unknown>, request: Request, context: C) => Promise<Response>
): (request: Request, context: C) => Promise<Response> {
  return async (request, context) => {
    try {
      assertSameSite(request);
      return await run(await readBody(request), request, context);
    } catch (error) {
      if (error instanceof Problem) {
        return reply({ ok: false, message: error.message, fields: error.fields }, error.status);
      }
      const { name, code } = error as { name?: string; code?: unknown };
      console.error("[early-access]", new URL(request.url).pathname, name, code);
      return reply({ ok: false, message: "Ada gangguan di server. Coba lagi sebentar." }, 500);
    }
  };
}

/**
 * Bungkus untuk rute API yang dipanggil oleh aplikasi Android/iOS maupun PWA
 * `app.rupopi.com` menggunakan Firebase ID token (bukan cookie admin).
 */
export function clientApi<C>(
  run: (
    body: Record<string, unknown>,
    request: Request,
    context: C,
    cors: Record<string, string>
  ) => Promise<Response>,
  options?: { maxBytes?: number }
): (request: Request, context: C) => Promise<Response> {
  return async (request, context) => {
    let cors: Record<string, string> = {};
    try {
      const origin = resolveAllowedOrigin(request);
      cors = corsHeaders(origin);
      if (!request.headers.get("content-type")?.startsWith("application/json")) {
        throw new Problem(415, "Format permintaan tidak dikenali.");
      }
      return await run(await readBody(request, options?.maxBytes ?? MAX_BODY), request, context, cors);
    } catch (error) {
      if (error instanceof Problem) {
        return reply({ ok: false, message: error.message, fields: error.fields }, error.status, cors);
      }
      const { name, code } = error as { name?: string; code?: unknown };
      console.error("[client-api]", new URL(request.url).pathname, name, code);
      return reply({ ok: false, message: "Ada gangguan di server. Coba lagi sebentar." }, 500, cors);
    }
  };
}
