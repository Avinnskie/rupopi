import { clientApi, corsPreflight, reply } from "@/server/early-access/http";
import { Problem } from "@/server/early-access/problem";
import { limit } from "@/server/early-access/rateLimit";
import { replaceActiveDevice } from "@/server/early-access/registrations";

export const OPTIONS = (request: Request): Response => corsPreflight(request);

export const POST = clientApi(async (body, request, _context, cors) => {
  await limit(request, "participant");
  const { idToken, deviceId } = body;
  if (typeof idToken !== "string" || !idToken.trim()) {
    throw new Problem(401, "Masuk ulang ke akun Rupopi terlebih dahulu.");
  }
  if (typeof deviceId !== "string" || !deviceId.trim()) {
    throw new Problem(400, "Penanda perangkat harus disertakan.");
  }

  const result = await replaceActiveDevice({ idToken, deviceId });
  return reply({ ok: true, ...result }, 200, cors);
});
