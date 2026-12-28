/**
 * Menyalakan server Next.js ke emulator, menjalankan tes, lalu mematikannya.
 * Dipanggil lewat `npm run early:test`, yang lebih dulu menyalakan emulator.
 */
import { spawnSync } from "node:child_process";

import { startServer } from "./server.mjs";

const env = {
  ...process.env,
  CRON_SECRET: "rahasia-penjadwal-untuk-tes",
  EARLY_ACCESS_ADMINS: "admin@contoh.test,admin2@contoh.test,admin3@contoh.test",
};
const run = (file, extra = {}) =>
  spawnSync("node", ["--test", `early-access/tests/${file}`], { env: { ...env, ...extra }, stdio: "inherit" }).status;

const { base, stop } = await startServer(env);
const api = run("api.test.mjs", { BASE_URL: base });
await stop();
process.exit(api || run("gate.test.mjs"));
