import { mutation, reply } from "@/server/early-access/http";
import { requireAdmin } from "@/server/early-access/session";
import { saveBetaTargets, type BetaTargets } from "@/server/early-access/telemetry";

export const POST = mutation(async (body) => {
  await requireAdmin();
  const saved = await saveBetaTargets({
    onboardingPct: Number(body.onboardingPct),
    firstTransactionPct: Number(body.firstTransactionPct),
    d1RetentionPct: Number(body.d1RetentionPct),
    d7RetentionPct: Number(body.d7RetentionPct),
    d14RetentionPct: Number(body.d14RetentionPct),
    maxConfirmedIncidents: Number(body.maxConfirmedIncidents),
  } satisfies BetaTargets);
  return reply({ ok: true, targets: saved });
});
