import 'entrusted_fund_model.dart';
import 'transaction_model.dart';
import 'wallet_model.dart';

/// Dompet bawaan untuk yang melewati pengaturan awal, supaya tetap bisa
/// langsung mencatat.
class StarterWallets {
  StarterWallets._();

  static const idPrefix = 'starter-';

  static bool isStarter(WalletModel wallet) => wallet.id.startsWith(idPrefix);

  /// [wallets] tanpa dompet bawaan yang tidak pernah dipakai, kalau pemiliknya
  /// sudah punya dompet pilihan sendiri.
  ///
  /// Dompet bawaan yang saldonya sudah diisi, atau pernah dipakai mencatat,
  /// tetap ada. Dokumennya di server tidak dihapus, jadi dompet yang ternyata
  /// dipakai dari HP lain muncul lagi beserta catatannya.
  static List<WalletModel> hideUnused(
    List<WalletModel> wallets, {
    required Iterable<TransactionModel> transactions,
    required Iterable<EntrustedFundModel> entrustedFunds,
  }) {
    if (!wallets.any(isStarter) || wallets.every(isStarter)) return wallets;
    final usedIds = {
      for (final t in transactions) ...[t.walletId, ?t.destinationWalletId],
      for (final f in entrustedFunds) f.walletId,
    };
    return [
      for (final w in wallets)
        if (!isStarter(w) ||
            w.isBalanceKnown ||
            w.balance != 0 ||
            usedIds.contains(w.id))
          w,
    ];
  }
}
