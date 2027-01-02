import { getFeatureFlagConfig, saveFeatureFlagConfig } from "@/server/early-access/featureFlags";
import { mutation, reply } from "@/server/early-access/http";
import { Problem } from "@/server/early-access/problem";
import { requireAdmin } from "@/server/early-access/session";

export async function GET(): Promise<Response> {
  try {
    await requireAdmin();
    const config = await getFeatureFlagConfig();
    return reply({ ok: true, config });
  } catch (error) {
    if (error instanceof Problem) {
      return reply({ ok: false, message: error.message }, error.status);
    }
    return reply({ ok: false, message: "Gagal memuat feature flag." }, 500);
  }
}

export const POST = mutation(async (body) => {
  const admin = await requireAdmin();
  const saved = await saveFeatureFlagConfig(
    {
      closedBetaUnlockAll: body.closedBetaUnlockAll,
      flags: body.flags,
    },
    admin
  );
  return reply({ ok: true, config: saved });
});
