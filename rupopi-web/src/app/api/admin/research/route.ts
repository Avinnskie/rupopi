import { mutation, reply } from "@/server/early-access/http";
import { Problem } from "@/server/early-access/problem";
import { createUxResearch, updateUxResearchStatus } from "@/server/early-access/research";
import { requireAdmin } from "@/server/early-access/session";

export const POST = mutation(async (body) => {
  const admin = await requireAdmin();
  if (body.action === "create") {
    const item = await createUxResearch(body, admin.uid);
    return reply({ ok: true, item });
  }
  if (body.action === "status" && typeof body.id === "string") {
    await updateUxResearchStatus(body.id, body.status);
    return reply({ ok: true });
  }
  throw new Problem(400, "Aksi riset UX tidak dikenali.");
});
