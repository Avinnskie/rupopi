import "server-only";

import { Problem } from "./problem";

const MAX_BODY = 8 * 1024;
const HEADERS = { "Cache-Control": "no-store", "X-Content-Type-Options": "nosniff" };

export const reply = (data: unknown, status = 200): Response =>
  Response.json(data, { status, headers: HEADERS });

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

async function readBody(request: Request): Promise<Record<string, unknown>> {
  if (Number(request.headers.get("content-length") ?? 0) > MAX_BODY) {
    throw new Problem(413, "Isi permintaan terlalu besar.");
  }
  const text = await request.text();
  if (text.length > MAX_BODY) throw new Problem(413, "Isi permintaan terlalu besar.");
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
