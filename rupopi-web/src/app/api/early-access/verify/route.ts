import { isToken } from "@/server/early-access/crypto";
import { mutation, reply } from "@/server/early-access/http";
import { Problem } from "@/server/early-access/problem";
import { limit } from "@/server/early-access/rateLimit";
import { confirmEmail, denyEmail, viewByVerifyToken } from "@/server/early-access/registrations";

export const POST = mutation(async ({ token, action, manageToken }, request) => {
  if (!isToken(token)) throw new Problem(400, "Tautannya tidak lengkap. Buka lagi dari email undanganmu.");
  await limit(request, "participant");
  switch (action) {
    case "view":
      return reply({ ok: true, participant: await viewByVerifyToken(token) });
    case "confirm":
      if (!isToken(manageToken)) throw new Problem(400, "Muat ulang halaman ini, lalu coba lagi.");
      await confirmEmail(token, manageToken);
      return reply({ ok: true });
    case "deny":
      await denyEmail(token);
      return reply({ ok: true });
    default:
      throw new Problem(400, "Permintaan tidak dikenali.");
  }
});
