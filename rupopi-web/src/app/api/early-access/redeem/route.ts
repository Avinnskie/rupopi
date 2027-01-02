import { isToken } from "@/server/early-access/crypto";
import { clientApi, corsPreflight, reply } from "@/server/early-access/http";
import { Problem } from "@/server/early-access/problem";
import { limit } from "@/server/early-access/rateLimit";
import { redeemInvitation } from "@/server/early-access/registrations";

export const OPTIONS = (request: Request): Response => corsPreflight(request);

export const POST = clientApi(async (body, request, _context, cors) => {
  await limit(request, "participant");
  const { inviteToken, idToken, deviceId, researchConsent } = body;
  if (typeof inviteToken !== "string" || !isToken(inviteToken)) {
    throw new Problem(400, "Kode undangan tidak valid.");
  }
  if (typeof idToken !== "string" || !idToken.trim()) {
    throw new Problem(401, "Masuk ke akun Rupopi terlebih dahulu.");
  }
  if (deviceId !== undefined && deviceId !== null && typeof deviceId !== "string") {
    throw new Problem(400, "Penanda perangkat tidak valid.");
  }
  if (researchConsent !== undefined && typeof researchConsent !== "boolean") {
    throw new Problem(400, "Persetujuan riset tidak valid.");
  }

  const result = await redeemInvitation({
    inviteToken,
    idToken,
    deviceId: typeof deviceId === "string" ? deviceId : null,
    researchConsent: typeof researchConsent === "boolean" ? researchConsent : undefined,
  });
  return reply({ ok: true, ...result }, 200, cors);
});
