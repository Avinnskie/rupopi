import 'starter_wallets.dart';
import 'transaction_model.dart';

/// Hasil satu kali pemindaian riwayat lengkap. Tidak disimpan di server:
/// penghapusan, koreksi, dan perubahan dari perangkat lain dihitung ulang.
class FinanceSummary {
  const FinanceSummary({
    required this.totalAllTimeExpense,
    required this.totalAllTimeIncome,
    required this.totalAllTimeVoucherSavings,
    required this.totalAllTimeOutflowVoucherSavings,
    required this.transactionCount,
    required this.dayCounts,
    this.usedStarterWalletIds = const <String>{},
    this.lastTransactionAt,
  });

  final double totalAllTimeExpense;
  final double totalAllTimeIncome;
  final double totalAllTimeVoucherSavings;
  final double totalAllTimeOutflowVoucherSavings;
  final int transactionCount;

  /// Jumlah transaksi per tanggal lokal.
  final Map<String, int> dayCounts;

  /// ID dompet bawaan (`starter-*`) yang pernah disentuh transaksi, agar dompet
  /// bawaan yang pernah dipakai ratusan transaksi lalu tidak tersembunyi.
  final Set<String> usedStarterWalletIds;

  final DateTime? lastTransactionAt;
  static String dayKeyOf(DateTime dt) =>
      '${dt.year.toString().padLeft(4, '0')}-'
      '${dt.month.toString().padLeft(2, '0')}-'
      '${dt.day.toString().padLeft(2, '0')}';

  static DateTime? parseDayKey(String key) {
    final parts = key.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  /// Menghitung ringkasan deterministik dari kumpulan transaksi lengkap.
  /// Semantik persis sama dengan `FinanceProvider` & `FinancePlannerEngine`.
  factory FinanceSummary.fromTransactions(Iterable<TransactionModel> txs) {
    var expense = 0.0;
    var income = 0.0;
    var voucherAll = 0.0;
    var voucherOutflow = 0.0;
    var count = 0;
    final days = <String, int>{};
    final starters = <String>{};
    DateTime? latest;

    for (final tx in txs) {
      count++;
      if (tx.isNetOutflow) {
        expense += tx.amount;
      }
      if (tx.type == TransactionType.income && !tx.isEntrusted) {
        income += tx.amount;
      }
      if (!tx.isEntrusted && tx.discountAmount > 0) {
        voucherAll += tx.discountAmount;
        if (tx.isNetOutflow) {
          voucherOutflow += tx.discountAmount;
        }
      }
      final key = dayKeyOf(tx.occurredAt);
      days[key] = (days[key] ?? 0) + 1;

      if (tx.walletId.startsWith(StarterWallets.idPrefix)) {
        starters.add(tx.walletId);
      }
      final dest = tx.destinationWalletId;
      if (dest != null && dest.startsWith(StarterWallets.idPrefix)) {
        starters.add(dest);
      }
      if (latest == null || tx.occurredAt.isAfter(latest)) {
        latest = tx.occurredAt;
      }
    }

    return FinanceSummary(
      totalAllTimeExpense: expense,
      totalAllTimeIncome: income,
      totalAllTimeVoucherSavings: voucherAll,
      totalAllTimeOutflowVoucherSavings: voucherOutflow,
      transactionCount: count,
      dayCounts: Map.unmodifiable(days),
      usedStarterWalletIds: Set.unmodifiable(starters),
      lastTransactionAt: latest,
    );
  }
}
