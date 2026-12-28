import type { NextConfig } from "next";

const PRIVATE = [
  { key: "Referrer-Policy", value: "no-referrer" },
  { key: "X-Content-Type-Options", value: "nosniff" },
  { key: "X-Frame-Options", value: "DENY" },
  { key: "Content-Security-Policy", value: "frame-ancestors 'none'; base-uri 'self'; form-action 'self'" },
];

const nextConfig: NextConfig = {
  // Landing page tetap dibuat statis saat build. Yang berjalan di server hanya
  // pendaftaran Early Access dan Control Center, jadi "output: export" dilepas.
  trailingSlash: true,
  poweredByHeader: false,
  images: {
    unoptimized: true,
  },
  headers: async () => [
    { source: "/early-access/:path*", headers: PRIVATE },
    {
      source: "/admin/:path*",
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
