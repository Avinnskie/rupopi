import { clientApi, corsPreflight, reply } from "@/server/early-access/http";
import { Problem } from "@/server/early-access/problem";
import { limit } from "@/server/early-access/rateLimit";
import { deleteSelfAccount } from "@/server/early-access/registrations";

export const OPTIONS = (request: Request): Response => corsPreflight(request);

/**
 * Menghapus akun dan seluruh data keuangan, entitlement `/beta_access/{uid}`,
 * PII pendaftaran Early Access, dan rekaman telemetri pseudonim secara tuntas
 * dari server. Memerlukan ID token segar (re-autentikasi <= 5 menit) dan tetap
 * bekerja bagi peserta yang akses betanya ditangguhkan atau dicabut.
 */
export const POST = clientApi(async (body, request, _context, cors) => {
  await limit(request, "deleteRequest");
  const { idToken, researchId } = body;
  if (typeof idToken !== "string" || !idToken.trim()) {
    throw new Problem(401, "Masuk ulang terlebih dahulu sebelum menghapus akun.");
  }
  if (researchId !== undefined && researchId !== null && typeof researchId !== "string") {
    throw new Problem(400, "Penanda riset tidak valid.");
  }

  const result = await deleteSelfAccount({
    idToken,
    researchId: typeof researchId === "string" ? researchId : null,
  });
  return reply({ ok: true, ...result }, 200, cors);
});
