import { getFeatureFlagConfig } from "@/server/early-access/featureFlags";
import { isEmulator } from "@/server/early-access/config";

const ALLOWED_ORIGINS = new Set([
  "https://app.rupopi.com",
  "https://www.rupopi.com",
  "https://rupopi.com",
]);

function publicCorsHeaders(request: Request): Record<string, string> {
  const origin = request.headers.get("origin");
  if (!origin || !URL.canParse(origin)) return {};
  const parsed = new URL(origin);
  const host = request.headers.get("x-forwarded-host") ?? request.headers.get("host");
  const allowed =
    (host && parsed.host === host) ||
    ALLOWED_ORIGINS.has(parsed.origin) ||
    (isEmulator && (parsed.hostname === "localhost" || parsed.hostname === "127.0.0.1"));
  if (!allowed) return {};
  return {
    "Access-Control-Allow-Origin": origin,
    "Access-Control-Allow-Methods": "GET, OPTIONS",
    "Access-Control-Allow-Headers": "Content-Type",
    Vary: "Origin",
  };
}

export async function OPTIONS(request: Request): Promise<Response> {
  return new Response(null, {
    status: 204,
    headers: {
      "X-Content-Type-Options": "nosniff",
      ...publicCorsHeaders(request),
    },
  });
}

/**
 * Snapshot read-only Feature Flag untuk klien Android, iOS, dan PWA `app.rupopi.com`.
 * Hanya mengembalikan konfigurasi fitur non-sensitif (tanpa email admin atau PII).
 */
export async function GET(request: Request): Promise<Response> {
  const config = await getFeatureFlagConfig();
  return Response.json(
    {
      ok: true,
      closedBetaUnlockAll: config.closedBetaUnlockAll,
      flags: config.flags,
      updatedAt: config.updatedAt,
    },
    {
      status: 200,
      headers: {
        "Cache-Control": "public, max-age=60, stale-while-revalidate=300",
        "X-Content-Type-Options": "nosniff",
        ...publicCorsHeaders(request),
      },
    }
  );
}
