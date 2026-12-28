import { connection } from "next/server";

import { ControlCenter } from "@/components/control-center/ControlCenter";
import { SignIn } from "@/components/control-center/SignIn";
import { isStorageReady, missingForOpening, registrationMode, webConfig } from "@/server/early-access/config";
import { overview } from "@/server/early-access/registrations";
import { currentAdmin } from "@/server/early-access/session";

/** Data pendaftar baru dibaca setelah server memastikan yang membuka adalah admin. */
export default async function AdminPage() {
  await connection();
  const admin = await currentAdmin();
  if (!admin) return <SignIn config={isStorageReady ? webConfig : null} />;
  return (
    <ControlCenter
      {...await overview()}
      email={admin.email}
      mode={registrationMode()}
      missing={missingForOpening()}
    />
  );
}
