import type { Metadata, Viewport } from "next";
import { Plus_Jakarta_Sans } from "next/font/google";

import { ThemeProvider } from "@/components/providers";
import { SITE } from "@/lib/site";

import "./globals.css";

const plusJakartaSans = Plus_Jakarta_Sans({
  subsets: ["latin"],
  weight: ["400", "500", "600", "700", "800"],
  variable: "--font-plus-jakarta",
  display: "swap",
});

/** Menerapkan tema tersimpan sebelum render pertama agar halaman tidak berkedip putih. */
const THEME_INIT_SCRIPT = `(function(){try{var m=localStorage.getItem('rupopi-web-theme');var d=m==='dark'||(m!=='light'&&window.matchMedia('(prefers-color-scheme: dark)').matches);var r=document.documentElement;r.classList.toggle('dark',d);r.dataset.theme=d?'dark':'light';r.style.colorScheme=d?'dark':'light';}catch(e){}})();`;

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
  themeColor: [
    { media: "(prefers-color-scheme: light)", color: "#FFFFFF" },
    { media: "(prefers-color-scheme: dark)", color: "#16121A" },
  ],
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html
      lang="id"
      suppressHydrationWarning
      // Bilah gulir hanya disembunyikan di landing page (.lp). Halamannya tetap bisa digulir.
      className={`${plusJakartaSans.variable} overscroll-y-none bg-page font-sans text-ink-main antialiased [-webkit-tap-highlight-color:transparent] has-[.lp]:[scrollbar-width:none] has-[.lp]:[&::-webkit-scrollbar]:hidden`}
    >
      <head>
        <script dangerouslySetInnerHTML={{ __html: THEME_INIT_SCRIPT }} />
      </head>
      <body className="overscroll-y-none bg-page text-ink-main selection:bg-rupi selection:text-night">
        <ThemeProvider>{children}</ThemeProvider>
      </body>
    </html>
  );
}
