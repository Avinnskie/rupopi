import { COHORTS, type Cohort } from "@/lib/early-access/options";
import { mutation, reply } from "@/server/early-access/http";
import { Problem } from "@/server/early-access/problem";
import { setQuota } from "@/server/early-access/registrations";
import { requireAdmin } from "@/server/early-access/session";

const isSeats = (value: unknown): value is number =>
  typeof value === "number" && Number.isInteger(value) && value >= 0;

export const POST = mutation(async ({ total, capacity }) => {
  const admin = await requireAdmin();
  const given = (capacity ?? {}) as Record<string, unknown>;
  if (!isSeats(total) || !COHORTS.every((c) => isSeats(given[c.value]))) {
    throw new Problem(400, "Kuota harus berupa angka bulat.");
  }
  const clean = Object.fromEntries(COHORTS.map((c) => [c.value, given[c.value]])) as Record<Cohort, number>;
  return reply({ ok: true, quota: await setQuota(total, clean, admin.uid) });
});
