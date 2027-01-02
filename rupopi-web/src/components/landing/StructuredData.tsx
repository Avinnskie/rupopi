import React from "react";

import { SITE } from "@/lib/site";
import { TEAM } from "./copy";
import { DOWNLOAD } from "./download";

const id = (name: string) => `${SITE.url}/#${name}`;

/**
 * Keterangan situs dan aplikasi untuk mesin pencari (JSON-LD), tidak terlihat di halaman.
 * Tautan tokonya ikut muncul begitu DOWNLOAD diisi.
 */
export function StructuredData() {
  const stores = Object.values(DOWNLOAD).filter((url): url is string => Boolean(url));

  const data = {
    "@context": "https://schema.org",
    "@graph": [
      {
        "@type": "Organization",
        "@id": id("organization"),
        name: SITE.name,
        url: `${SITE.url}/`,
        logo: `${SITE.url}/icons/icon-512.png`,
      },
      {
        "@type": "WebSite",
        "@id": id("website"),
        name: SITE.name,
        url: `${SITE.url}/`,
        inLanguage: "id",
        publisher: { "@id": id("organization") },
      },
      {
        "@type": "MobileApplication",
        "@id": id("app"),
        name: SITE.name,
        url: `${SITE.url}/`,
        description: SITE.description,
        applicationCategory: "FinanceApplication",
        operatingSystem: "Android, iOS (Web App / PWA)",
        inLanguage: "id",
        image: `${SITE.url}/icons/icon-512.png`,
        screenshot: ["hp-beranda", "hp-rencana", "hp-suara"].map(
          (name) => `${SITE.url}/landing/${name}.webp`
        ),
        featureList: TEAM.map((m) => `${m.name}: ${m.body}`),
        publisher: { "@id": id("organization") },
        ...(stores.length > 0 && {
          installUrl: stores,
          offers: { "@type": "Offer", price: 0, priceCurrency: "IDR" },
        }),
      },
    ],
  };

  return (
    <script
      type="application/ld+json"
      dangerouslySetInnerHTML={{ __html: JSON.stringify(data).replace(/</g, "\\u003c") }}
    />
  );
}
