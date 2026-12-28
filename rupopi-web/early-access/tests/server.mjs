import { spawn } from "node:child_process";
import { once } from "node:events";
import { createServer } from "node:net";

async function freePort() {
  const probe = createServer().listen(0);
  await once(probe, "listening");
  const { port } = probe.address();
  probe.close();
  await once(probe, "close");
  return port;
}

/** Menyalakan `next dev` dengan env tertentu dan menunggu sampai menjawab. */
export async function startServer(env) {
  const port = await freePort();
  const base = `http://localhost:${port}`;
  const server = spawn("npx", ["next", "dev", "-p", String(port)], {
    env,
    stdio: ["ignore", "ignore", "ignore"],
    detached: true,
  });
  const stop = async () => {
    if (server.exitCode !== null) return;
    process.kill(-server.pid);
    await once(server, "exit");
  };
  const deadline = Date.now() + 90_000;
  while (!(await fetch(`${base}/robots.txt`).then((r) => r.ok, () => false))) {
    if (Date.now() > deadline) {
      await stop();
      throw new Error("Server tidak menyala.");
    }
    await new Promise((r) => setTimeout(r, 300));
  }
  return { base, stop };
}
