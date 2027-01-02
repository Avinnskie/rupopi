import type { MetadataRoute } from "next";

import { SITE } from "@/lib/site";

export const dynamic = "force-static";

export default function sitemap(): MetadataRoute.Sitemap {
  const lastModified = new Date();
  return ["/", "/early-access/", "/privasi/", "/hapus-akun/"].map((path) => ({
    url: `${SITE.url}${path}`,
    lastModified,
  }));
}
