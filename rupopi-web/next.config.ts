import path from "node:path";
import type { NextConfig } from "next";

const GLOBAL_SECURITY = [
  { key: "Strict-Transport-Security", value: "max-age=63072000; includeSubDomains; preload" },
  { key: "X-Content-Type-Options", value: "nosniff" },
  { key: "X-Frame-Options", value: "DENY" },
  { key: "Referrer-Policy", value: "strict-origin-when-cross-origin" },
  { key: "Permissions-Policy", value: "camera=(), microphone=(), geolocation=()" },
];

const PRIVATE = [
  { key: "Referrer-Policy", value: "no-referrer" },
  { key: "X-Content-Type-Options", value: "nosniff" },
  { key: "X-Frame-Options", value: "DENY" },
  { key: "Content-Security-Policy", value: "frame-ancestors 'none'; base-uri 'self'; form-action 'self'" },
];

const nextConfig: NextConfig = {
  // Landing page tetap dibuat statis saat build. Yang berjalan di server hanya
  // pendaftaran Early Access, Control Center, telemetri, dan penghapusan akun.
  trailingSlash: true,
  poweredByHeader: false,
  serverExternalPackages: ["firebase-admin", "@google-cloud/firestore"],
  outputFileTracingRoot: path.join(__dirname),
  images: {
    unoptimized: true,
  },
  headers: async () => [
    { source: "/:path*", headers: GLOBAL_SECURITY },
    { source: "/early-access/:path*", headers: PRIVATE },
    { source: "/hapus-akun/:path*", headers: PRIVATE },
    {
      source: "/cica/:path*",
      headers: [...PRIVATE, { key: "X-Robots-Tag", value: "noindex, nofollow" }],
    },
    {
      source: "/api/cica/:path*",
      headers: [...PRIVATE, { key: "X-Robots-Tag", value: "noindex, nofollow" }],
    },
  ],
  turbopack: {
    rules: {
      "*.css": {
        loaders: ["@tailwindcss/turbopack"],
        as: "*.css",
      },
    },
  },
};

export default nextConfig;
