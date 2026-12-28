import { readFileSync } from "node:fs";
import { initializeTestEnvironment } from "@firebase/rules-unit-testing";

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
