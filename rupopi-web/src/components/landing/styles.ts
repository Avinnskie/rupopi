/**
 * Kelas Tailwind yang dipakai bersama di landing page.
 * Kelas berawalan `lp-` di komponen bukan styling, melainkan pegangan untuk GSAP.
 */
export const HEADING = "font-display font-extrabold leading-[0.96] tracking-[-0.03em]";

/** Ukuran judul bagian, kalau tidak diatur sendiri. */
export const HEADING_SIZE = "text-[clamp(2.6rem,6.2vw,6.4rem)]";

/** Topeng SplitText diberi ruang supaya ekor huruf g, j, p, y tidak terpotong. */
export const WORD_MASK = "[&_.lp-word-mask]:-mb-[0.2em] [&_.lp-word-mask]:pb-[0.2em]";
export const LINE_MASK = "[&_.lp-line-mask]:-mb-[0.2em] [&_.lp-line-mask]:pb-[0.2em]";

/** Bentuk tombol, warnanya ditentukan di tempat pakainya. */
export const BUTTON =
  "inline-flex min-h-[58px] items-center justify-center whitespace-nowrap rounded-full px-7 text-[17px] font-semibold";
