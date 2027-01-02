import { mutation, reply } from "@/server/early-access/http";
import { completeWebDeletionRequest } from "@/server/early-access/registrations";
import { requireAdmin } from "@/server/early-access/session";

type Context = { params: Promise<{ id: string }> };

export const POST = mutation<Context>(async (body, _request, { params }) => {
  const admin = await requireAdmin();
  const { id } = await params;
  const result = await completeWebDeletionRequest(id, admin.email,
    typeof body.verifiedEmail === "string" ? body.verifiedEmail : "");
  return reply({ ok: true, ...result });
});
