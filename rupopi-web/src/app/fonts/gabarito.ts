import localFont from "next/font/local";

/** Huruf judul landing page dan halaman turunannya. */
export const gabarito = localFont({
  src: "./Gabarito-Variable.woff2",
  weight: "400 900",
  variable: "--font-gabarito",
  display: "swap",
});
