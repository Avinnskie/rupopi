import { mutation, reply } from "@/server/early-access/http";
import { Problem } from "@/server/early-access/problem";
import { limit } from "@/server/early-access/rateLimit";
import { submitAccountDeletionRequest } from "@/server/early-access/research";

export const POST = mutation(async (body, request) => {
  await limit(request, "deleteRequest");
  if (typeof body.website === "string" && body.website.trim() !== "") {
    throw new Problem(400, "Permintaan tidak valid.");
  }
  if (typeof body.email !== "string" || !body.email.trim()) {
    throw new Problem(422, "Masukkan alamat email akun Rupopi-mu.");
  }
  const result = await submitAccountDeletionRequest({
    email: body.email,
    reason: typeof body.reason === "string" ? body.reason : undefined,
  });
  return reply({ ok: true, ...result });
});
