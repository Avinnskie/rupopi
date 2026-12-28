import { mutation, reply } from "@/server/early-access/http";
import { Problem } from "@/server/early-access/problem";
import { limit } from "@/server/early-access/rateLimit";
import { endSession, startSession } from "@/server/early-access/session";

export const POST = mutation(async ({ idToken }, request) => {
  if (typeof idToken !== "string" || !idToken) throw new Problem(400, "Token masuknya kosong.");
  await limit(request, "signIn");
  await startSession(idToken);
  return reply({ ok: true });
});

export const DELETE = mutation(async () => {
  await endSession();
  return reply({ ok: true });
});
