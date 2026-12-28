import { NOTICE } from "@/lib/early-access/notice";
import { validateRegistration } from "@/lib/early-access/validate";
import { registrationMode } from "@/server/early-access/config";
import { isToken } from "@/server/early-access/crypto";
import { mutation, reply } from "@/server/early-access/http";
import { Problem } from "@/server/early-access/problem";
import { limit } from "@/server/early-access/rateLimit";
import { register } from "@/server/early-access/registrations";

const MIN_FILL_MS = 4000;

export const POST = mutation(async (body, request) => {
  if (registrationMode() === "closed") throw new Problem(503, "Pendaftaran Early Access belum dibuka.");

  const { answers, manageToken, website, elapsedMs } = body;
  // Kolom jebakan yang tidak terlihat, dan pengisian yang terlalu cepat.
  if (website !== "" || typeof elapsedMs !== "number" || elapsedMs < MIN_FILL_MS) {
    throw new Problem(400, "Formulirnya belum bisa diproses. Tunggu sebentar lalu kirim lagi.");
  }
  const checked = validateRegistration(answers, NOTICE.version);
  if (!checked.ok) throw new Problem(422, "Ada isian yang perlu dicek lagi.", checked.errors as Record<string, string>);
  if (!isToken(manageToken)) throw new Problem(400, "Muat ulang halaman ini, lalu coba lagi.");

  await limit(request, "register");
  await register(checked.value, manageToken);
  return reply({ ok: true });
});
