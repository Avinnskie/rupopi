import { clientApi, corsPreflight, reply } from "@/server/early-access/http";
import { limit } from "@/server/early-access/rateLimit";
import { recordTelemetryEvents } from "@/server/early-access/telemetry";

export const OPTIONS = (request: Request): Response => corsPreflight(request);

export const POST = clientApi(
  async (body, request, _context, cors) => {
    await limit(request, "telemetry");
    const result = await recordTelemetryEvents(body.events);
    return reply({ ok: true, ...result }, 200, cors);
  },
  { maxBytes: 16 * 1024 }
);
