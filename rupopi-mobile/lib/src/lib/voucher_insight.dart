import 'dart:math' as math;

import '../data/transaction_model.dart';
import 'formatters.dart';
import 'insight_summary.dart';

/// Jawaban atas "beneran hemat atau tidak, walau sudah pakai voucher?".
enum VoucherOutcome { saving, even, notSaving, unknown }

/// Potongan voucher satu bulan.
typedef VoucherMonth = ({DateTime month, double saved});

/// Besar sekali belanja saat pakai voucher, disandingkan dengan belanja biasa
/// tanpa voucher di kategori yang sama.
class VoucherHabit {
  const VoucherHabit({
    required this.averagePaid,
    required this.usualPaid,
    required this.comparedCount,
  });

  final double averagePaid;
  final double usualPaid;

  /// Banyaknya belanja bervoucher yang punya pembanding.
  final int comparedCount;

  double get difference => averagePaid - usualPaid;

  bool get isSame => difference.abs() < math.max(usualPaid * 0.05, 1000);
  bool get isBigger => !isSame && difference > 0;
}

/// Hitungan di balik sorotan voucher di halaman Insight.
///
/// Potongan yang besar belum tentu berarti hemat. Karena itu kesimpulannya
/// melihat total pengeluaran, bukan hanya jumlah potongannya.
class VoucherInsight {
  const VoucherInsight._({
    required this.summary,
    required this.items,
    required this.saved,
    required this.paid,
    required this.habit,
    required this.outcome,
    required this.reason,
  });

  factory VoucherInsight.from({
    required List<TransactionModel> transactions,
    required InsightSummary summary,
  }) {
    final items =
        transactions
            .where(
              (t) => usesVoucher(t) && summary.filter.matches(t.occurredAt),
            )
            .toList()
          ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
    final saved = items.fold(0.0, (sum, t) => sum + t.discountAmount);
    final habit = _habit(transactions, items, summary);
    final (outcome, reason) = _judge(summary, saved, habit);
    return VoucherInsight._(
      summary: summary,
      items: items,
      saved: saved,
      paid: items.fold(0.0, (sum, t) => sum + t.amount),
      habit: habit,
      outcome: outcome,
      reason: reason,
    );
  }

  /// Belanja tanpa voucher yang dibutuhkan per kategori sebelum disebut "biasa".
  static const minimumUsual = 3;
  static const _usualWindowDays = 90;

  /// Hari pertama kesimpulan dari uang masuk mulai dianggap adil. Awal bulan
  /// sering dipenuhi bayar kos dan tagihan.
  static const _fairDay = 7;

  final InsightSummary summary;

  /// Belanja bervoucher di periode ini, terbaru lebih dulu.
  final List<TransactionModel> items;
  final double saved;
  final double paid;

  /// Null kalau belanja tanpa voucher di kategori yang sama masih sedikit.
  final VoucherHabit? habit;
  final VoucherOutcome outcome;

  /// Satu atau dua kalimat yang menjelaskan [outcome].
  final String reason;

  bool get isEmpty => items.isEmpty;
  double get originalPrice => paid + saved;
  double get savedShare => originalPrice > 0 ? saved / originalPrice : 0;

  String get title => switch (outcome) {
    VoucherOutcome.saving => 'Beneran hemat',
    VoucherOutcome.even => 'Masih imbang',
    VoucherOutcome.notSaving => 'Belum hemat',
    VoucherOutcome.unknown => 'Belum bisa dibandingkan',
  };

  static bool usesVoucher(TransactionModel t) =>
      t.isNetOutflow && !t.isEntrusted && t.discountAmount > 0;

  /// Potongan per bulan yang berakhir di bulan [last], dimulai dari bulan
  /// pertama yang ada vouchernya.
  static List<VoucherMonth> monthly(
    List<TransactionModel> transactions,
    DateTime last, {
    int count = 6,
  }) {
    final months = <VoucherMonth>[
      for (var i = count - 1; i >= 0; i--)
        (
          month: DateTime(last.year, last.month - i),
          saved: transactions
              .where(
                (t) =>
                    usesVoucher(t) &&
                    DateTime(t.occurredAt.year, t.occurredAt.month) ==
                        DateTime(last.year, last.month - i),
              )
              .fold(0.0, (sum, t) => sum + t.discountAmount),
        ),
    ];
    final first = months.indexWhere((m) => m.saved > 0);
    return first < 0 ? const [] : months.sublist(first);
  }

  static VoucherHabit? _habit(
    List<TransactionModel> transactions,
    List<TransactionModel> items,
    InsightSummary summary,
  ) {
    if (items.isEmpty) return null;
    final from = DateTime(
      summary.start.year,
      summary.start.month,
      summary.start.day - _usualWindowDays,
    );
    final until = summary.dateAt(summary.totalDays);
    final usualByCategory = <String, double?>{};
    double? usualFor(String categoryId) =>
        usualByCategory.putIfAbsent(categoryId, () {
          final amounts = [
            for (final t in transactions)
              if (t.categoryId == categoryId &&
                  t.isNetOutflow &&
                  !t.isEntrusted &&
                  t.discountAmount <= 0 &&
                  !t.occurredAt.isBefore(from) &&
                  t.occurredAt.isBefore(until))
                t.amount,
          ]..sort();
          if (amounts.length < minimumUsual) return null;
          // Nilai tengah, supaya satu belanja besar tidak menggeser "biasanya".
          final middle = amounts.length ~/ 2;
          return amounts.length.isOdd
              ? amounts[middle]
              : (amounts[middle - 1] + amounts[middle]) / 2;
        });

    var paid = 0.0;
    var usual = 0.0;
    var compared = 0;
    for (final t in items) {
      final typical = usualFor(t.categoryId);
      if (typical == null) continue;
      paid += t.amount;
      usual += typical;
      compared++;
    }
    if (compared == 0) return null;
    return VoucherHabit(
      averagePaid: paid / compared,
      usualPaid: usual / compared,
      comparedCount: compared,
    );
  }

  static (VoucherOutcome, String) _judge(
    InsightSummary summary,
    double saved,
    VoucherHabit? habit,
  ) {
    final cut = SakuFormatters.rupiah(saved);
    final (outcome, reason) =
        _againstPrevious(summary, saved, cut) ??
        _againstIncome(summary, cut) ??
        (
          VoucherOutcome.unknown,
          'Potongannya $cut. Setelah catatanmu lebih banyak, Rupi bisa '
              'menilai pengeluaranmu ikut turun atau tidak.',
        );
    // Total pengeluaran bisa turun karena hal lain, jadi kebiasaan belanja
    // bervoucher tetap perlu disebut.
    if (outcome == VoucherOutcome.saving && (habit?.isBigger ?? false)) {
      return (
        outcome,
        '$reason Tapi sekali belanja pakai voucher, kamu bayar lebih banyak '
            'dari biasanya.',
      );
    }
    return (outcome, reason);
  }

  static (VoucherOutcome, String)? _againstPrevious(
    InsightSummary summary,
    double saved,
    String cut,
  ) {
    final before = summary.previousAtSamePoint(InsightMetric.expense);
    if (before == null || before <= 0) return null;
    final reference =
        '${summary.previousName}'
        '${summary.isRunning ? ' di hari yang sama' : ''}';
    final difference = summary.expense - before;
    if (difference.abs() < math.max(before * 0.01, 1000)) {
      return (
        VoucherOutcome.even,
        'Pengeluaranmu hampir sama dengan $reference. Tanpa voucher, '
            '$cut lebih banyak.',
      );
    }
    final gap = SakuFormatters.rupiah(difference.abs());
    if (difference > 0) {
      return (
        VoucherOutcome.notSaving,
        'Pengeluaranmu tetap naik $gap dari $reference, walau voucher sudah '
            'memotong $cut.',
      );
    }
    final withoutVoucher = saved + difference;
    return (
      VoucherOutcome.saving,
      withoutVoucher > 0
          ? 'Pengeluaranmu turun $gap dari $reference. Tanpa voucher, malah '
                'naik ${SakuFormatters.rupiah(withoutVoucher)}.'
          : 'Pengeluaranmu turun $gap dari $reference, $cut di antaranya '
                'berkat voucher.',
    );
  }

  /// Pengganti saat belum ada periode sebelumnya: laju uang masuk yang
  /// terpakai dibanding jalannya periode.
  static (VoucherOutcome, String)? _againstIncome(
    InsightSummary summary,
    String cut,
  ) {
    final share = summary.spentShare;
    if (share == null) return null;
    if (!summary.isRunning) {
      final gap = SakuFormatters.rupiah(summary.remaining.abs());
      return summary.remaining >= 0
          ? (VoucherOutcome.saving, 'Uang masukmu masih sisa $gap.')
          : (
              VoucherOutcome.notSaving,
              'Uang keluar $gap lebih besar dari uang masuk, walau voucher '
                  'sudah memotong $cut.',
            );
    }
    if (summary.elapsedDays < _fairDay && share <= 1) return null;
    final percent = (share * 100).round();
    final day = 'di hari ke-${summary.elapsedDays} dari ${summary.totalDays}';
    return share <= summary.elapsedDays / summary.totalDays + 0.05
        ? (
            VoucherOutcome.saving,
            percent < 1
                ? 'Uang masukmu hampir belum terpakai $day.'
                : 'Baru $percent% uang masuk yang terpakai $day.',
          )
        : (
            VoucherOutcome.notSaving,
            'Sudah $percent% uang masuk terpakai $day, walau voucher sudah '
                'memotong $cut.',
          );
  }
}
