const MONTHS_SHORT = [
  "Jan", "Feb", "Mar", "Apr", "Mei", "Jun",
  "Jul", "Agu", "Sep", "Okt", "Nov", "Des",
];

const MONTHS_LONG = [
  "Januari", "Februari", "Maret", "April", "Mei", "Juni",
  "Juli", "Agustus", "September", "Oktober", "November", "Desember",
];

const WEEKDAYS_LONG = [
  "Minggu", "Senin", "Selasa", "Rabu", "Kamis", "Jumat", "Sabtu",
];

export function formatDigitsWithDots(digits: string): string {
  const clean = digits.replace(/\D/g, "");
  if (!clean) return "";
  const trimmed = clean.replace(/^0+(?=\d)/, "");
  return trimmed.replace(/\B(?=(\d{3})+(?!\d))/g, ".");
}

export function formatPlainNumber(value: number): string {
  const rounded = Math.round(value);
  const isNeg = rounded < 0;
  const grouped = formatDigitsWithDots(String(Math.abs(rounded)));
  return isNeg ? `-${grouped}` : grouped || "0";
}

export function parseRupiahInput(raw: string): number {
  const trimmed = raw.trim();
  if (!trimmed) return 0;
  const isNeg = trimmed.startsWith("-");
  const digits = trimmed.replace(/\D/g, "");
  if (!digits) return 0;
  const parsed = Number.parseInt(digits, 10);
  if (Number.isNaN(parsed)) return 0;
  return isNeg ? -parsed : parsed;
}

export function formatRupiahInputLive(
  raw: string,
  allowNegative = false
): string {
  const isNeg = allowNegative && raw.trim().startsWith("-");
  const digits = raw.replace(/\D/g, "");
  if (!digits) return isNeg ? "-" : "";
  const formatted = formatDigitsWithDots(digits);
  return isNeg ? `-${formatted}` : formatted;
}

export function formatRupiah(
  amount: number,
  options?: { withSign?: boolean; isPositive?: boolean }
): string {
  const rounded = Math.round(amount);
  const absStr = formatDigitsWithDots(String(Math.abs(rounded))) || "0";
  if (!options?.withSign) {
    return rounded < 0 ? `-Rp ${absStr}` : `Rp ${absStr}`;
  }
  return options.isPositive ? `+Rp ${absStr}` : `-Rp ${absStr}`;
}

export function splitHeroRupiah(amount: number): {
  major: string;
  minor: string;
} {
  const rounded = Math.round(amount);
  const isNeg = rounded < 0;
  const absVal = Math.abs(rounded);
  const formatted = formatDigitsWithDots(String(absVal)) || "0";
  const prefix = isNeg ? "-Rp " : "Rp ";
  const lastDot = formatted.lastIndexOf(".");
  if (lastDot !== -1 && absVal >= 1000) {
    return {
      major: `${prefix}${formatted.slice(0, lastDot)}`,
      minor: formatted.slice(lastDot),
    };
  }
  return { major: `${prefix}${formatted}`, minor: ",00" };
}

export function formatCompactRupiah(amount: number): string {
  const absVal = Math.abs(amount);
  const prefix = amount < 0 ? "-Rp " : "Rp ";
  if (absVal >= 1_000_000_000) {
    return `${prefix}${(absVal / 1_000_000_000).toFixed(1).replace(".", ",")}M`;
  }
  if (absVal >= 1_000_000) {
    return `${prefix}${(absVal / 1_000_000).toFixed(1).replace(".", ",")}jt`;
  }
  if (absVal >= 1_000) {
    return `${prefix}${Math.round(absVal / 1_000)}rb`;
  }
  return `${prefix}${Math.round(absVal)}`;
}

export function shortDate(dateInput: Date | string): string {
  const d = typeof dateInput === "string" ? new Date(dateInput) : dateInput;
  if (Number.isNaN(d.getTime())) return "-";
  return `${d.getDate()} ${MONTHS_SHORT[d.getMonth()]} ${d.getFullYear()}`;
}

export function fullDayDate(dateInput: Date | string = new Date()): string {
  const d = typeof dateInput === "string" ? new Date(dateInput) : dateInput;
  if (Number.isNaN(d.getTime())) return "";
  return `${WEEKDAYS_LONG[d.getDay()]}, ${d.getDate()} ${MONTHS_LONG[d.getMonth()]}`;
}

export function relativeDay(dateInput: Date | string): string {
  const d = typeof dateInput === "string" ? new Date(dateInput) : dateInput;
  if (Number.isNaN(d.getTime())) return "-";
  const now = new Date();
  const today = new Date(now.getFullYear(), now.getMonth(), now.getDate());
  const target = new Date(d.getFullYear(), d.getMonth(), d.getDate());
  const diffDays = Math.round(
    (today.getTime() - target.getTime()) / (1000 * 60 * 60 * 24)
  );
  const hh = String(d.getHours()).padStart(2, "0");
  const mm = String(d.getMinutes()).padStart(2, "0");
  if (diffDays === 0) return `Hari ini, ${hh}:${mm}`;
  if (diffDays === 1) return `Kemarin, ${hh}:${mm}`;
  return `${d.getDate()} ${MONTHS_SHORT[d.getMonth()]}, ${hh}:${mm}`;
}

export function dateGroupHeader(dateInput: Date | string): string {
  const d = typeof dateInput === "string" ? new Date(dateInput) : dateInput;
  if (Number.isNaN(d.getTime())) return "LAINNYA";
  const now = new Date();
  const today = new Date(now.getFullYear(), now.getMonth(), now.getDate());
  const target = new Date(d.getFullYear(), d.getMonth(), d.getDate());
  const diffDays = Math.round(
    (today.getTime() - target.getTime()) / (1000 * 60 * 60 * 24)
  );
  if (diffDays === 0) return "HARI INI";
  if (diffDays === 1) return "KEMARIN";
  return shortDate(d).toUpperCase();
}

export function monthLabel(date: Date): string {
  return `${MONTHS_SHORT[date.getMonth()]} ${date.getFullYear()}`;
}

export function monthShortName(monthIndex1Based: number): string {
  const idx = Math.max(0, Math.min(11, monthIndex1Based - 1));
  return MONTHS_SHORT[idx];
}

export function monthKey(date: Date = new Date()): string {
  return `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, "0")}`;
}

export function formatCalculatorExpression(expr: string): string {
  return expr.replace(/\d+/g, (digits) => formatDigitsWithDots(digits));
}
