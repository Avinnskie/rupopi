import '../data/wallet_model.dart';
import 'voice_transaction_parser.dart';

/// Kata yang dititipkan ke pengenal suara ponsel supaya lebih sering benar:
/// nama dompetmu, catatan yang sering kamu ulang, dan istilah uang.
class VoiceHints {
  VoiceHints._();

  static const _everyday = [
    'ribu', 'juta', 'goceng', 'ceban', 'noban', 'gocap', 'goban', 'cepek', //
    'tunai', 'GoPay', 'OVO', 'DANA', 'ShopeePay', 'QRIS', 'BCA', 'BRI', //
    'BNI', 'Mandiri', 'top up', 'tarik tunai', 'transfer ke', 'voucher', //
    'Indomaret', 'Alfamart', 'GoFood', 'GrabFood', 'ShopeeFood', 'warteg', //
    'pertalite', 'token listrik', 'kemarin', 'tadi pagi',
  ];

  static List<String> phrases(
    List<WalletModel> wallets,
    List<SpokenHabit> habits,
  ) => <String>{
    for (final w in wallets) w.name.trim(),
    for (final h in habits.take(50)) h.title,
    ..._everyday,
  }.where((p) => p.isNotEmpty).take(100).toList();
}
