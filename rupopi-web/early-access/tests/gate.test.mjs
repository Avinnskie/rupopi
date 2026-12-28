import assert from "node:assert/strict";
import { generateKeyPairSync } from "node:crypto";
import { test } from "node:test";

import { NOTICE_VERSION } from "./helpers.mjs";
import { startServer } from "./server.mjs";

const emulators = ["FIRESTORE_EMULATOR_HOST", "FIREBASE_AUTH_EMULATOR_HOST", "GCLOUD_PROJECT", "EARLY_ACCESS_ADMINS"];
const clean = Object.fromEntries(Object.entries(process.env).filter(([name]) => !emulators.includes(name)));

const storage = {
  EARLY_ACCESS_PROJECT_ID: "rupopi-early-contoh",
  EARLY_ACCESS_CLIENT_EMAIL: "server@rupopi-early-contoh.iam.gserviceaccount.com",
  // Kunci sekali pakai, dibuat saat tes berjalan. Tidak terhubung ke proyek mana pun.
  EARLY_ACCESS_PRIVATE_KEY: generateKeyPairSync("rsa", {
    modulusLength: 2048,
    privateKeyEncoding: { type: "pkcs8", format: "pem" },
    publicKeyEncoding: { type: "spki", format: "pem" },
  }).privateKey,
  EARLY_ACCESS_PEPPER: "x".repeat(40),
};
const owner = { EARLY_ACCESS_OPERATOR: "Pengelola Contoh", EARLY_ACCESS_CONTACT: "kontak@contoh.test" };
const approved = { EARLY_ACCESS_APPROVED_NOTICE: NOTICE_VERSION };
const open = { EARLY_ACCESS_REGISTRATION: "open" };

const cases = [
  ["tanpa pengaturan apa pun", {}, "closed"],
  ["dibuka, tetapi penyimpanannya belum ada", { ...owner, ...approved, ...open }, "closed"],
  ["pemberitahuan privasi belum disetujui", { ...storage, ...owner, ...open }, "closed"],
  ["yang disetujui versi lama", { ...storage, ...owner, ...open, EARLY_ACCESS_APPROVED_NOTICE: "2020-01-01" }, "closed"],
  ["penanggung jawab belum diisi", { ...storage, ...approved, ...open }, "closed"],
  ["semua siap, tetapi belum diizinkan dibuka", { ...storage, ...owner, ...approved }, "closed"],
  ["mode percobaan di produksi", { ...storage, EARLY_ACCESS_REGISTRATION: "trial", VERCEL_ENV: "production" }, "closed"],
  ["semua syarat terpenuhi", { ...storage, ...owner, ...approved, ...open }, "open"],
  ["proyek data keuangan", { ...storage, ...owner, ...approved, ...open, EARLY_ACCESS_PROJECT_ID: "sakuflow-42219" }, "broken"],
  ["emulator terpasang di produksi", { FIRESTORE_EMULATOR_HOST: "x:1", FIREBASE_AUTH_EMULATOR_HOST: "x:2", VERCEL_ENV: "production" }, "broken"],
  ["hanya emulator Auth yang terpasang", { ...storage, FIREBASE_AUTH_EMULATOR_HOST: "x:2" }, "broken"],
];

for (const [name, env, expected] of cases) {
  test(`${name}: ${expected}`, async () => {
    const { base, stop } = await startServer({ ...clean, ...env });
    try {
      const page = await fetch(`${base}/early-access/`);
      const html = await page.text();
      const submit = await fetch(`${base}/api/early-access/register/`, {
        method: "POST",
        headers: { "Content-Type": "application/json", Origin: base },
        body: JSON.stringify({ answers: {}, website: "", elapsedMs: 9000 }),
      });
      const hasForm = html.includes("Usiamu sudah 18 tahun?");
      if (expected === "open") {
        assert.ok(hasForm);
        assert.equal(submit.status, 422);
      } else {
        assert.ok(!hasForm);
        assert.equal(submit.status, expected === "closed" ? 503 : 500);
      }
    } finally {
      await stop();
    }
  });
}
