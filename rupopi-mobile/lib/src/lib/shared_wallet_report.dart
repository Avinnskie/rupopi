import '../data/shared_wallet_model.dart';
import '../data/transaction_model.dart';

/// Pengeluaran satu orang di dompet bersama selama sebulan.
class MemberSpending {
  const MemberSpending({
    required this.member,
    required this.spent,
    required this.share,
    required this.count,
    required this.saved,
    required this.voucherCount,
    required this.deposited,
  });

  final SharedMember member;
  final double spent;

  /// Bagian dari seluruh pengeluaran dompet, 0 sampai 1.
  final double share;
  final int count;

  /// Potongan voucher yang dipakai orang ini.
  final double saved;
  final int voucherCount;

  /// Uang yang dimasukkan orang ini ke dompet bersama.
  final double deposited;
}

class SharedCategorySpending {
  const SharedCategorySpending({
    required this.categoryId,
    required this.total,
    required this.byMember,
  });

  final String categoryId;
  final double total;
  final Map<String, double> byMember;
}

/// Laporan satu bulan: siapa belanja berapa, siapa hemat berapa.
class SharedWalletReport {
  const SharedWalletReport({
    required this.month,
    required this.members,
    required this.categories,
    required this.entries,
    required this.previousSpent,
  });

  factory SharedWalletReport.from({
    required SharedWalletModel wallet,
    required List<SharedEntry> entries,
    required DateTime month,
  }) {
    bool isIn(SharedEntry e, DateTime m) =>
        e.transaction.occurredAt.year == m.year &&
        e.transaction.occurredAt.month == m.month;

    final spent = <String, double>{};
    final counts = <String, int>{};
    final saved = <String, double>{};
    final vouchers = <String, int>{};
    final deposited = <String, double>{};
    final categories = <String, Map<String, double>>{};
    final current = [
      for (final e in entries)
        if (isIn(e, month)) e,
    ];
    for (final e in current) {
      final tx = e.transaction;
      final by = e.createdBy;
      if (tx.type == TransactionType.income) {
        deposited[by] = (deposited[by] ?? 0) + tx.amount;
      } else if (tx.isNetOutflow) {
        spent[by] = (spent[by] ?? 0) + tx.amount;
        counts[by] = (counts[by] ?? 0) + 1;
        if (tx.discountAmount > 0) {
          saved[by] = (saved[by] ?? 0) + tx.discountAmount;
          vouchers[by] = (vouchers[by] ?? 0) + 1;
        }
        final perMember = categories.putIfAbsent(tx.categoryId, () => {});
        perMember[by] = (perMember[by] ?? 0) + tx.amount;
      }
    }

    final total = spent.values.fold(0.0, (sum, v) => sum + v);
    // Yang sudah keluar tetap dihitung kalau bulan itu masih mencatat.
    final ids = {...wallet.memberIds, ...spent.keys, ...deposited.keys};
    final members =
        [
          for (final id in ids)
            MemberSpending(
              member: wallet.member(id),
              spent: spent[id] ?? 0,
              share: total == 0 ? 0 : (spent[id] ?? 0) / total,
              count: counts[id] ?? 0,
              saved: saved[id] ?? 0,
              voucherCount: vouchers[id] ?? 0,
              deposited: deposited[id] ?? 0,
            ),
        ]..sort((a, b) {
          final bySpent = b.spent.compareTo(a.spent);
          return bySpent != 0
              ? bySpent
              : a.member.name.compareTo(b.member.name);
        });

    final before = DateTime(month.year, month.month - 1);
    return SharedWalletReport(
      month: month,
      members: members,
      categories: [
        for (final MapEntry(:key, :value) in categories.entries)
          SharedCategorySpending(
            categoryId: key,
            total: value.values.fold(0.0, (sum, v) => sum + v),
            byMember: value,
          ),
      ]..sort((a, b) => b.total.compareTo(a.total)),
      entries: current,
      previousSpent: entries
          .where((e) => isIn(e, before) && e.transaction.isNetOutflow)
          .fold(0.0, (sum, e) => sum + e.transaction.amount),
    );
  }

  final DateTime month;

  /// Paling banyak belanja lebih dulu.
  final List<MemberSpending> members;
  final List<SharedCategorySpending> categories;

  /// Semua catatan bulan ini, terbaru lebih dulu.
  final List<SharedEntry> entries;
  final double previousSpent;

  double get totalSpent => members.fold(0.0, (sum, m) => sum + m.spent);
  double get totalSaved => members.fold(0.0, (sum, m) => sum + m.saved);
  int get voucherCount => members.fold(0, (sum, m) => sum + m.voucherCount);

  /// Diurutkan dari yang paling hemat, hanya yang memakai voucher.
  List<MemberSpending> get savers => [
    for (final m in members)
      if (m.saved > 0) m,
  ]..sort((a, b) => b.saved.compareTo(a.saved));
}
