import { connection } from "next/server";

import { ControlCenter } from "@/components/control-center/ControlCenter";
import { SignIn } from "@/components/control-center/SignIn";
import { isStorageReady, missingForOpening, registrationMode, webConfig } from "@/server/early-access/config";
import { isFinanceBridgeReady } from "@/server/early-access/entitlement";
import { getFeatureFlagConfig } from "@/server/early-access/featureFlags";
import { overview } from "@/server/early-access/registrations";
import { listDeletionRequests, listUxResearch } from "@/server/early-access/research";
import { currentAdmin } from "@/server/early-access/session";
import { getControlCenterTelemetry } from "@/server/early-access/telemetry";

/** Data pendaftar & telemetri baru dibaca setelah server memastikan yang membuka adalah admin. */
export default async function AdminPage() {
  await connection();
  const admin = await currentAdmin();
  if (!admin) return <SignIn config={isStorageReady ? webConfig : null} />;

  const [regOverview, telemetry, research, deletionRequests, featureFlags] = await Promise.all([
    overview(),
    getControlCenterTelemetry(),
    listUxResearch(),
    listDeletionRequests(),
    getFeatureFlagConfig(),
  ]);

  return (
    <ControlCenter
      {...regOverview}
      telemetry={telemetry}
      initialResearch={research}
      deletionRequests={deletionRequests}
      initialFeatureFlags={featureFlags}
      financeBridgeReady={isFinanceBridgeReady()}
      email={admin.email}
      mode={registrationMode()}
      missing={missingForOpening()}
    />
  );
}
