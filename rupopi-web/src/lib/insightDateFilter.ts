import { monthLabel, monthShortName } from "./formatters";

export type InsightPeriodPreset =
  | "thisMonth"
  | "last7Days"
  | "last30Days"
  | "last3Months"
  | "allTime"
  | "specificMonth"
  | "customRange";

export interface InsightDateFilter {
  preset: InsightPeriodPreset;
  startDate: Date | null;
  endDate: Date | null;
  monthAnchor: Date | null;
}

function startOfDay(d: Date): Date {
  return new Date(d.getFullYear(), d.getMonth(), d.getDate());
}

export function createThisMonthFilter(now = new Date()): InsightDateFilter {
  const start = new Date(now.getFullYear(), now.getMonth(), 1);
  const end = new Date(now.getFullYear(), now.getMonth() + 1, 0);
  return { preset: "thisMonth", startDate: start, endDate: end, monthAnchor: start };
}

export function createLast7DaysFilter(now = new Date()): InsightDateFilter {
  const end = startOfDay(now);
  const start = new Date(end);
  start.setDate(start.getDate() - 6);
  return {
    preset: "last7Days",
    startDate: start,
    endDate: end,
    monthAnchor: new Date(end.getFullYear(), end.getMonth(), 1),
  };
}

export function createLast30DaysFilter(now = new Date()): InsightDateFilter {
  const end = startOfDay(now);
  const start = new Date(end);
  start.setDate(start.getDate() - 29);
  return {
    preset: "last30Days",
    startDate: start,
    endDate: end,
    monthAnchor: new Date(end.getFullYear(), end.getMonth(), 1),
  };
}

export function createLast3MonthsFilter(now = new Date()): InsightDateFilter {
  const end = startOfDay(now);
  const start = new Date(now.getFullYear(), now.getMonth() - 2, 1);
  return {
    preset: "last3Months",
    startDate: start,
    endDate: end,
    monthAnchor: new Date(end.getFullYear(), end.getMonth(), 1),
  };
}

export function createAllTimeFilter(): InsightDateFilter {
  return { preset: "allTime", startDate: null, endDate: null, monthAnchor: null };
}

export function createMonthFilter(
  year: number,
  month0Based: number,
  now = new Date()
): InsightDateFilter {
  const start = new Date(year, month0Based, 1);
  const end = new Date(year, month0Based + 1, 0);
  const isCurrent = year === now.getFullYear() && month0Based === now.getMonth();
  return {
    preset: isCurrent ? "thisMonth" : "specificMonth",
    startDate: start,
    endDate: end,
    monthAnchor: start,
  };
}

export function createCustomRangeFilter(
  startInput: Date,
  endInput: Date
): InsightDateFilter {
  const s = startOfDay(startInput);
  const e = startOfDay(endInput);
  const start = s <= e ? s : e;
  const end = s <= e ? e : s;
  return {
    preset: "customRange",
    startDate: start,
    endDate: end,
    monthAnchor: new Date(end.getFullYear(), end.getMonth(), 1),
  };
}

export function matchesInsightFilter(
  filter: InsightDateFilter,
  occurredAt: Date | string
): boolean {
  if (filter.preset === "allTime") return true;
  const d = typeof occurredAt === "string" ? new Date(occurredAt) : occurredAt;
  if (Number.isNaN(d.getTime())) return false;
  const day = startOfDay(d);
  if (filter.startDate && day < startOfDay(filter.startDate)) return false;
  if (filter.endDate && day > startOfDay(filter.endDate)) return false;
  return true;
}

export function getInsightChipLabel(filter: InsightDateFilter): string {
  switch (filter.preset) {
    case "thisMonth":
    case "specificMonth":
      return monthLabel(filter.monthAnchor ?? new Date());
    case "last7Days":
      return "7 Hari";
    case "last30Days":
      return "30 Hari";
    case "last3Months":
      return "3 Bulan";
    case "allTime":
      return "Semua";
    case "customRange": {
      const s = filter.startDate ?? new Date();
      const e = filter.endDate ?? s;
      const sm = monthShortName(s.getMonth() + 1);
      const em = monthShortName(e.getMonth() + 1);
      if (s.getFullYear() === e.getFullYear() && s.getMonth() === e.getMonth()) {
        return `${s.getDate()}-${e.getDate()} ${em}`;
      }
      return `${s.getDate()} ${sm} - ${e.getDate()} ${em}`;
    }
  }
}

export function getInsightPeriodHeading(filter: InsightDateFilter): string {
  switch (filter.preset) {
    case "thisMonth":
      return "Bulan Ini";
    case "specificMonth":
      return monthLabel(filter.monthAnchor ?? new Date());
    case "last7Days":
      return "7 Hari Terakhir";
    case "last30Days":
      return "30 Hari Terakhir";
    case "last3Months":
      return "3 Bulan Terakhir";
    case "allTime":
      return "Semua Waktu";
    case "customRange":
      return getInsightChipLabel(filter);
  }
}

export function getRecentMonths(now = new Date(), count = 6): Date[] {
  return Array.from(
    { length: count },
    (_, i) => new Date(now.getFullYear(), now.getMonth() - i, 1)
  );
}
