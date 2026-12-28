/// Hitungan tanggal gajian atau kiriman yang berulang tiap bulan.
class Payday {
  Payday._();

  /// Tanggal rutin [day] di bulan itu. Tanggal 31 jatuh di hari terakhir pada
  /// bulan yang lebih pendek.
  static DateTime inMonth(int year, int month, int day) {
    final lastDay = DateTime(year, month + 1, 0).day;
    return DateTime(year, month, day.clamp(1, lastDay));
  }

  /// Sisa hari ke tanggal rutin [day], 0 kalau hari ini.
  static int daysUntil(DateTime now, int day) {
    final today = DateTime.utc(now.year, now.month, now.day);
    var next = inMonth(now.year, now.month, day);
    if (next.day < now.day) next = inMonth(now.year, now.month + 1, day);
    // Lewat UTC supaya pergantian jam di negara lain tidak menggeser hari.
    return DateTime.utc(
      next.year,
      next.month,
      next.day,
    ).difference(today).inDays;
  }

  /// Gajian pertama sesudah hari ini.
  static DateTime nextAfter(DateTime now, int day) {
    final today = DateTime(now.year, now.month, now.day);
    final thisMonth = inMonth(now.year, now.month, day);
    return thisMonth.isAfter(today)
        ? thisMonth
        : inMonth(now.year, now.month + 1, day);
  }
}
