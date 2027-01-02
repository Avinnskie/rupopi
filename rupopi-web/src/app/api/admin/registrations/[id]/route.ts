import { COHORTS, STATUSES, type Cohort, type Status } from "@/lib/early-access/options";
import { mutation, reply } from "@/server/early-access/http";
import { Problem } from "@/server/early-access/problem";
import { administer, history, type AdminAction } from "@/server/early-access/registrations";
import { requireAdmin } from "@/server/early-access/session";

const isStatus = (value: unknown): value is Status => STATUSES.some((s) => s.value === value);
const isCohort = (value: unknown): value is Cohort => COHORTS.some((c) => c.value === value);

function toAction(body: Record<string, unknown>): AdminAction {
  const { type, to, from, cohort } = body;
  if (cohort !== undefined && !isCohort(cohort)) throw new Problem(400, "Batch tidak dikenali.");
  if (type === "status" && isStatus(to) && isStatus(from)) return { type, to, from, cohort };
  if (type === "cohort" && cohort) return { type, cohort };
  if (
    type === "verification" ||
    type === "invite" ||
    type === "reset_device" ||
    type === "release" ||
    type === "erase"
  ) {
    return { type };
  }
  throw new Problem(400, "Permintaan tidak dikenali.");
}

type Context = { params: Promise<{ id: string }> };

export const POST = mutation<Context>(async (body, _request, { params }) => {
  const admin = await requireAdmin();
  const { id } = await params;
  if (!/^[A-Za-z0-9]{20}$/.test(id)) throw new Problem(404, "Pendaftaran ini tidak ada.");
  if (body.type === "history") return reply({ ok: true, history: await history(id) });
  return reply({ ok: true, ...(await administer(id, toAction(body), admin.uid)) });
});
