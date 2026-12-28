import type { Metadata, Viewport } from "next";
import { Plus_Jakarta_Sans } from "next/font/google";

import { SITE } from "@/lib/site";

import "./globals.css";

const plusJakartaSans = Plus_Jakarta_Sans({
  subsets: ["latin"],
  weight: ["400", "500", "600", "700", "800"],
  variable: "--font-plus-jakarta",
  display: "swap",
});

/** Dipakai semua halaman. Gambar pratinjau tautannya diambil dari opengraph-image.png. */
export const metadata: Metadata = {
  metadataBase: new URL(SITE.url),
  title: { default: SITE.title, template: `%s | ${SITE.name}` },
  description: SITE.description,
  applicationName: SITE.name,
  openGraph: {
    type: "website",
    url: "/",
    siteName: SITE.name,
    locale: "id_ID",
  },
  twitter: {
    card: "summary_large_image",
  },
  verification: SITE.googleVerification ? { google: SITE.googleVerification } : undefined,
  formatDetection: {
    telephone: false,
  },
  icons: {
    icon: [{ url: "/icons/icon-192.png", sizes: "192x192", type: "image/png" }],
    apple: [
      {
        url: "/icons/apple-touch-icon.png",
        sizes: "180x180",
        type: "image/png",
      },
    ],
  },
};

export const viewport: Viewport = {
  width: "device-width",
  initialScale: 1,
  maximumScale: 1,
  userScalable: false,
  viewportFit: "cover",
  themeColor: "#F5F6F2",
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html
      lang="id"
      // Bilah gulir hanya disembunyikan di landing page (.lp). Halamannya tetap bisa digulir.
      className={`${plusJakartaSans.variable} overscroll-y-none bg-canvas font-sans text-ink antialiased [-webkit-tap-highlight-color:transparent] has-[.lp]:[scrollbar-width:none] has-[.lp]:[&::-webkit-scrollbar]:hidden`}
    >
      <body className="overscroll-y-none bg-canvas selection:bg-lime-rupopi selection:text-ink">
        {children}
      </body>
    </html>
  );
}
