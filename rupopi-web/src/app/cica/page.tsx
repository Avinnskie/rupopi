import { connection } from "next/server";

import { ControlCenter } from "@/components/control-center/ControlCenter";
import { SignIn } from "@/components/control-center/SignIn";
import { admins, isStorageReady, missingForOpening, registrationMode, webConfig } from "@/server/early-access/config";
import { isFinanceBridgeReady } from "@/server/early-access/entitlement";
import { getFeatureFlagConfig } from "@/server/early-access/featureFlags";
import { overview } from "@/server/early-access/registrations";
import { listDeletionRequests, listUxResearch } from "@/server/early-access/research";
import { currentAdmin } from "@/server/early-access/session";
import { getControlCenterTelemetry } from "@/server/early-access/telemetry";

/** Data pendaftar & telemetri baru dibaca setelah server memastikan yang membuka adalah admin. */
export default async function CicaPage() {
  await connection();
  const admin = await currentAdmin();
  if (!admin) {
    if (!isStorageReady) {
      return (
        <SignIn
          config={null}
          missingHint="Penyimpanan Early Access belum disiapkan di server ini (EARLY_ACCESS_PROJECT_ID, CLIENT_EMAIL, PRIVATE_KEY, PEPPER)."
        />
      );
    }
    if (!webConfig.apiKey) {
      return (
        <SignIn
          config={null}
          missingHint="Variabel EARLY_ACCESS_WEB_API_KEY belum diisi di pengaturan server untuk tombol masuk Google."
        />
      );
    }
    if (admins.length === 0) {
      return (
        <SignIn
          config={null}
          missingHint="Daftar email admin (EARLY_ACCESS_ADMINS) belum diisi di pengaturan server."
        />
      );
    }
    return <SignIn config={webConfig} />;
  }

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
