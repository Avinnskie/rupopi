import { readFileSync } from "node:fs";
import { initializeTestEnvironment } from "@firebase/rules-unit-testing";
import { doc, serverTimestamp, setDoc } from "firebase/firestore";

/// Awalan "demo-" membuat Firebase menolak menyentuh proyek sungguhan, jadi
/// tes ini tidak mungkin mengenai data pengguna.
const projectId = "demo-rupopi";

export async function openTestEnvironment() {
  if (!process.env.FIRESTORE_EMULATOR_HOST) {
    throw new Error("Jalankan lewat `npm test`, supaya memakai emulator.");
  }
  return initializeTestEnvironment({
    projectId,
    firestore: {
      rules: readFileSync(new URL("../firestore.rules", import.meta.url), "utf8"),
    },
  });
}

/// Menulis dokumen `/beta_access/{uid}` seolah-olah oleh server/Admin SDK
/// (melewati aturan klien) agar skenario uji mencerminkan peserta yang sah.
export async function seedBetaAccess(
  env,
  uid,
  {
    status = "active",
    cohort = "batch-1",
    activeDeviceId = null,
    sessionMinAuthTime = null,
  } = {},
) {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), `beta_access/${uid}`), {
      status,
      cohort,
      registrationId: `reg_${uid}`,
      activeDeviceId,
      ...(activeDeviceId ? { sessionId: "test-session" } : { internalDev: true }),
      ...(sessionMinAuthTime !== null ? { sessionMinAuthTime } : {}),
      maxDevices: 1,
      grantedAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
  });
}

export async function seedBetaUsers(env, uids) {
  for (const uid of uids) {
    await seedBetaAccess(env, uid);
  }
}
