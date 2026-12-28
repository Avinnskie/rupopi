import { isToken } from "@/server/early-access/crypto";
import { mutation, reply } from "@/server/early-access/http";
import { Problem } from "@/server/early-access/problem";
import { limit } from "@/server/early-access/rateLimit";
import { eraseByToken, viewByToken, withdrawByToken } from "@/server/early-access/registrations";

/** Lihat status, mundur, atau hapus data. Tetap jalan walau pendaftaran ditutup. */
export const POST = mutation(async ({ token, action }, request) => {
  if (!isToken(token)) throw new Problem(400, "Tautannya tidak lengkap. Buka lagi dari tautan aslinya.");
  await limit(request, "participant");
  switch (action) {
    case "view":
      return reply({ ok: true, participant: await viewByToken(token) });
    case "withdraw":
      return reply({ ok: true, participant: await withdrawByToken(token) });
    case "erase":
      await eraseByToken(token);
      return reply({ ok: true });
    default:
      throw new Problem(400, "Permintaan tidak dikenali.");
  }
});
