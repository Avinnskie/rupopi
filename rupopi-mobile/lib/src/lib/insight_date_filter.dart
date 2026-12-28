import 'formatters.dart';

enum InsightPeriodPreset {
  thisMonth,
  last7Days,
  last30Days,
  last3Months,
  allTime,
  specificMonth,
  customRange,
}

/// Immutable date/month range filter shared between the Statistik and Riwayat
/// tabs inside the Insight screen.
class InsightDateFilter {
  const InsightDateFilter._({
    required this.preset,
    this.startDate,
    this.endDate,
    this.monthAnchor,
  });

  factory InsightDateFilter.thisMonth([DateTime? now]) {
    final ref = now ?? DateTime.now();
    final start = DateTime(ref.year, ref.month, 1);
    final end = DateTime(ref.year, ref.month + 1, 0);
    return InsightDateFilter._(
      preset: InsightPeriodPreset.thisMonth,
      startDate: start,
      endDate: end,
      monthAnchor: start,
    );
  }

  factory InsightDateFilter.last7Days([DateTime? now]) {
    final ref = now ?? DateTime.now();
    final end = DateTime(ref.year, ref.month, ref.day);
    final start = end.subtract(const Duration(days: 6));
    return InsightDateFilter._(
      preset: InsightPeriodPreset.last7Days,
      startDate: start,
      endDate: end,
      monthAnchor: DateTime(end.year, end.month, 1),
    );
  }

  factory InsightDateFilter.last30Days([DateTime? now]) {
    final ref = now ?? DateTime.now();
    final end = DateTime(ref.year, ref.month, ref.day);
    final start = end.subtract(const Duration(days: 29));
    return InsightDateFilter._(
      preset: InsightPeriodPreset.last30Days,
      startDate: start,
      endDate: end,
      monthAnchor: DateTime(end.year, end.month, 1),
    );
  }

  factory InsightDateFilter.last3Months([DateTime? now]) {
    final ref = now ?? DateTime.now();
    final end = DateTime(ref.year, ref.month, ref.day);
    final start = DateTime(ref.year, ref.month - 2, 1);
    return InsightDateFilter._(
      preset: InsightPeriodPreset.last3Months,
      startDate: start,
      endDate: end,
      monthAnchor: DateTime(end.year, end.month, 1),
    );
  }

  const factory InsightDateFilter.allTime() = InsightDateFilter._allTime;

  const InsightDateFilter._allTime()
      : preset = InsightPeriodPreset.allTime,
        startDate = null,
        endDate = null,
        monthAnchor = null;

  factory InsightDateFilter.forMonth(int year, int month, [DateTime? now]) {
    final ref = now ?? DateTime.now();
    final start = DateTime(year, month, 1);
    final end = DateTime(year, month + 1, 0);
    final isCurrent = year == ref.year && month == ref.month;
    return InsightDateFilter._(
      preset: isCurrent
          ? InsightPeriodPreset.thisMonth
          : InsightPeriodPreset.specificMonth,
      startDate: start,
      endDate: end,
      monthAnchor: start,
    );
  }

  factory InsightDateFilter.customRange(DateTime start, DateTime end) {
    final s = DateTime(start.year, start.month, start.day);
    final e = DateTime(end.year, end.month, end.day);
    final orderedStart = s.isAfter(e) ? e : s;
    final orderedEnd = s.isAfter(e) ? s : e;
    return InsightDateFilter._(
      preset: InsightPeriodPreset.customRange,
      startDate: orderedStart,
      endDate: orderedEnd,
      monthAnchor: DateTime(orderedEnd.year, orderedEnd.month, 1),
    );
  }

  final InsightPeriodPreset preset;
  final DateTime? startDate;
  final DateTime? endDate;
  final DateTime? monthAnchor;

  bool matches(DateTime occurredAt) {
    if (preset == InsightPeriodPreset.allTime) return true;
    final day = DateTime(occurredAt.year, occurredAt.month, occurredAt.day);
    if (startDate != null && day.isBefore(startDate!)) return false;
    if (endDate != null && day.isAfter(endDate!)) return false;
    return true;
  }

  DateTime get chartAnchorMonth {
    if (monthAnchor != null) return monthAnchor!;
    final now = DateTime.now();
    return DateTime(now.year, now.month, 1);
  }

  bool get isMonth =>
      preset == InsightPeriodPreset.thisMonth ||
      preset == InsightPeriodPreset.specificMonth;

  /// Jumlah hari dalam rentang ini. Nol untuk "Semua Waktu".
  int get lengthInDays => startDate == null || endDate == null
      ? 0
      : daysBetween(startDate!, endDate!) + 1;

  static int daysBetween(DateTime from, DateTime to) =>
      DateTime.utc(to.year, to.month, to.day)
          .difference(DateTime.utc(from.year, from.month, from.day))
          .inDays;

  /// Periode sebelum ([steps] negatif) atau sesudahnya. Bulan bergeser per
  /// bulan, rentang lain bergeser sepanjang rentangnya. "Semua Waktu" tidak
  /// punya tetangga.
  InsightDateFilter? shifted(int steps, [DateTime? now]) {
    final start = startDate;
    final end = endDate;
    if (start == null || end == null || steps == 0) return null;
    if (isMonth) {
      final month = DateTime(start.year, start.month + steps);
      return InsightDateFilter.forMonth(month.year, month.month, now);
    }
    final offset = lengthInDays * steps;
    return InsightDateFilter.customRange(
      DateTime(start.year, start.month, start.day + offset),
      DateTime(end.year, end.month, end.day + offset),
    );
  }

  /// Periode berikutnya masih punya hari yang sudah lewat.
  bool canMoveForward([DateTime? now]) {
    final end = endDate;
    if (end == null) return false;
    final ref = now ?? DateTime.now();
    return end.isBefore(DateTime(ref.year, ref.month, ref.day));
  }

  /// Nama periode yang tampil di halaman Insight.
  String get title => switch (preset) {
        InsightPeriodPreset.thisMonth ||
        InsightPeriodPreset.specificMonth =>
          SakuFormatters.monthLongLabel(monthAnchor ?? DateTime.now()),
        InsightPeriodPreset.customRange =>
          '${SakuFormatters.dayMonth(startDate!)} - ${SakuFormatters.dayMonth(endDate!)}',
        _ => periodHeading,
      };

  /// Compact label displayed inside the top-right Insight filter chip.
  String get chipLabel {
    switch (preset) {
      case InsightPeriodPreset.thisMonth:
      case InsightPeriodPreset.specificMonth:
        return SakuFormatters.monthLabel(monthAnchor ?? DateTime.now());
      case InsightPeriodPreset.last7Days:
        return '7 Hari';
      case InsightPeriodPreset.last30Days:
        return '30 Hari';
      case InsightPeriodPreset.last3Months:
        return '3 Bulan';
      case InsightPeriodPreset.allTime:
        return 'Semua';
      case InsightPeriodPreset.customRange:
        final s = startDate!;
        final e = endDate!;
        final sm = SakuFormatters.monthShortName(s.month);
        final em = SakuFormatters.monthShortName(e.month);
        if (s.year == e.year && s.month == e.month) {
          return '${s.day}-${e.day} $em';
        }
        return '${s.day} $sm - ${e.day} $em';
    }
  }

  /// Readable suffix for headings inside Statistik cards.
  String get periodHeading {
    switch (preset) {
      case InsightPeriodPreset.thisMonth:
        return 'Bulan Ini';
      case InsightPeriodPreset.specificMonth:
        return SakuFormatters.monthLabel(monthAnchor ?? DateTime.now());
      case InsightPeriodPreset.last7Days:
        return '7 Hari Terakhir';
      case InsightPeriodPreset.last30Days:
        return '30 Hari Terakhir';
      case InsightPeriodPreset.last3Months:
        return '3 Bulan Terakhir';
      case InsightPeriodPreset.allTime:
        return 'Semua Waktu';
      case InsightPeriodPreset.customRange:
        return chipLabel;
    }
  }

  bool isSameMonth(DateTime month) {
    if (preset != InsightPeriodPreset.thisMonth &&
        preset != InsightPeriodPreset.specificMonth) {
      return false;
    }
    final anchor = monthAnchor;
    return anchor != null &&
        anchor.year == month.year &&
        anchor.month == month.month;
  }

  static List<DateTime> recentMonths([DateTime? now, int count = 6]) {
    final ref = now ?? DateTime.now();
    return List.generate(
      count,
      (i) => DateTime(ref.year, ref.month - i, 1),
    );
  }
}
