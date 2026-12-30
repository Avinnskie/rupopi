import 'entrusted_fund_model.dart';
import 'savings_goal_model.dart';
import 'transaction_model.dart';

/// Hubungan antara catatan dan yang dibayarnya, disimpan di ID catatan itu.
///
/// Dengan begitu dokumennya tidak butuh kolom baru, dan catatan yang sudah
/// tersimpan maupun aturan server yang terpasang tetap berlaku.
///
/// - Setoran tabungan dan uang titipan yang masuk memakai ID yang sama dengan
///   catatannya.
/// - Pembayaran tagihan dan pencairan titipan memakai ID yang diawali ID
///   tagihan atau titipannya, karena bisa terjadi berkali-kali.
class PaymentLink {
  PaymentLink._();

  static const _payment = '_';
  static const _renewed = '~';

  /// ID awal tagihan, sebelum pernah ditulis ulang oleh [renewedId].
  static String _rootOf(String id) => id.split(_renewed).first;

  static String paymentId(String targetId, String unique) =>
      '${_rootOf(targetId)}$_payment$unique';

  /// Benar kalau catatan ber-ID [transactionId] membayar tagihan atau
  /// mencairkan titipan, apa pun yang dibayarnya.
  static bool isPayment(String transactionId) =>
      transactionId.contains(_payment);

  static bool isPaymentFor(String targetId, String transactionId) =>
      transactionId.startsWith('${_rootOf(targetId)}$_payment');

  /// ID baru yang tetap dikenali oleh pembayaran lamanya: `abc`, `abc~2`,
  /// `abc~3`, dan seterusnya.
  static String renewedId(String id) {
    final parts = id.split(_renewed);
    final round = parts.length > 1 ? int.tryParse(parts.last) ?? 1 : 1;
    return '${parts.first}$_renewed${round + 1}';
  }

  /// Mengganti ID dengan [rename] tanpa memutus hubungannya.
  static String rename(String id, String Function(String part) rename) {
    final payment = id.indexOf(_payment);
    if (payment != -1) {
      return '${rename(id.substring(0, payment))}$_payment'
          '${rename(id.substring(payment + 1))}';
    }
    final renewed = id.indexOf(_renewed);
    if (renewed == -1) return rename(id);
    return '${rename(id.substring(0, renewed))}${id.substring(renewed)}';
  }

  /// Setoran di [goal] yang dicatat oleh [tx].
  static SavingsContribution? depositOf(
    SavingsGoalModel goal,
    TransactionModel tx,
  ) {
    if (tx.type != TransactionType.savings) return null;
    for (final c in goal.contributions) {
      if (c.id == tx.id) return c;
    }
    // Setoran lama punya ID sendiri, tetapi dibuat di detik yang sama.
    for (final c in goal.contributions) {
      if (c.walletId == tx.walletId &&
          c.amount == tx.amount &&
          _isSameMoment(c.contributedAt, tx.occurredAt)) {
        return c;
      }
    }
    return null;
  }

  /// Benar kalau [tx] adalah catatan saat uang titipan [fund] diterima.
  static bool isIntakeOf(EntrustedFundModel fund, TransactionModel tx) =>
      tx.isEntrusted &&
      tx.type == TransactionType.income &&
      (tx.id == fund.id ||
          tx.walletId == fund.walletId &&
              tx.amount == fund.amount &&
              _isSameMoment(fund.createdAt, tx.occurredAt));

  static bool _isSameMoment(DateTime a, DateTime b) =>
      a.difference(b).abs() < const Duration(seconds: 3);
}
