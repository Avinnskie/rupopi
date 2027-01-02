import '../data/transaction_model.dart';

/// Aplikasi bank & e-wallet Indonesia yang didukung untuk auto-catat lokal
/// 100% di perangkat (Android NotificationListenerService).
class SupportedNotificationApp {
  const SupportedNotificationApp({
    required this.packageName,
    required this.label,
    required this.defaultWalletHint,
  });

  final String packageName;
  final String label;
  final String defaultWalletHint;
}

/// Draf transaksi hasil pembacaan notifikasi bank/e-wallet lokal.
class CapturedNotificationDraft {
  const CapturedNotificationDraft({
    required this.id,
    required this.sourceApp,
    required this.packageName,
    required this.title,
    required this.merchant,
    required this.amount,
    required this.type,
    required this.categoryId,
    required this.capturedAt,
    this.isSimulated = false,
  });

  final String id;
  final String sourceApp;
  final String packageName;
  final String title;
  final String merchant;
  final double amount;
  final TransactionType type;
  final String categoryId;
  final DateTime capturedAt;
  final bool isSimulated;

  Map<String, dynamic> toMap() => {
    'id': id,
    'sourceApp': sourceApp,
    'packageName': packageName,
    'title': title,
    'merchant': merchant,
    'amount': amount,
    'type': type.name,
    'categoryId': categoryId,
    'capturedAt': capturedAt.millisecondsSinceEpoch,
    'isSimulated': isSimulated,
  };

  factory CapturedNotificationDraft.fromMap(Map<String, dynamic> map) =>
      CapturedNotificationDraft(
        id: map['id'] as String? ?? '',
        sourceApp: map['sourceApp'] as String? ?? 'Bank',
        packageName: map['packageName'] as String? ?? '',
        title: map['title'] as String? ?? 'Transaksi Otomatis',
        merchant: map['merchant'] as String? ?? '',
        amount: (map['amount'] as num?)?.toDouble() ?? 0,
        type: map['type'] == 'income'
            ? TransactionType.income
            : TransactionType.expense,
        categoryId: map['categoryId'] as String? ?? 'other',
        capturedAt: DateTime.fromMillisecondsSinceEpoch(
          (map['capturedAt'] as num?)?.toInt() ??
              DateTime.now().millisecondsSinceEpoch,
        ),
        isSimulated: map['isSimulated'] as bool? ?? false,
      );
}

/// Parser murni 100% on-device untuk notifikasi transaksi bank & e-wallet
/// Indonesia.
///
/// Prinsip privasi keras:
/// - Hanya memproses paket dari [supportedApps] (tidak pernah membaca chat,
///   SMS pribadi, atau email).
/// - Menolak keras seluruh notifikasi yang mengandung OTP, kode verifikasi,
///   PIN, password, atau promo cashback tanpa mutasi riil.
class BankNotificationParser {
  BankNotificationParser._();

  static const List<SupportedNotificationApp> supportedApps = [
    SupportedNotificationApp(
      packageName: 'com.bca',
      label: 'BCA mobile',
      defaultWalletHint: 'BCA',
    ),
    SupportedNotificationApp(
      packageName: 'com.bca.mybca.omni.android',
      label: 'myBCA',
      defaultWalletHint: 'BCA',
    ),
    SupportedNotificationApp(
      packageName: 'id.bmri.livin',
      label: "Livin' by Mandiri",
      defaultWalletHint: 'Mandiri',
    ),
    SupportedNotificationApp(
      packageName: 'id.co.bri.brimo',
      label: 'BRImo',
      defaultWalletHint: 'BRI',
    ),
    SupportedNotificationApp(
      packageName: 'id.bni.wondr',
      label: 'wondr by BNI',
      defaultWalletHint: 'BNI',
    ),
    SupportedNotificationApp(
      packageName: 'id.co.bankbkemobile.digitalbank',
      label: 'SeaBank',
      defaultWalletHint: 'SeaBank',
    ),
    SupportedNotificationApp(
      packageName: 'com.jago.digitalBanking',
      label: 'Bank Jago',
      defaultWalletHint: 'Jago',
    ),
    SupportedNotificationApp(
      packageName: 'com.gojek.gopay',
      label: 'GoPay',
      defaultWalletHint: 'GoPay',
    ),
    SupportedNotificationApp(
      packageName: 'com.gojek.app',
      label: 'Gojek',
      defaultWalletHint: 'GoPay',
    ),
    SupportedNotificationApp(
      packageName: 'ovo.id',
      label: 'OVO',
      defaultWalletHint: 'OVO',
    ),
    SupportedNotificationApp(
      packageName: 'id.dana',
      label: 'DANA',
      defaultWalletHint: 'DANA',
    ),
    SupportedNotificationApp(
      packageName: 'com.shopee.id',
      label: 'ShopeePay',
      defaultWalletHint: 'ShopeePay',
    ),
  ];

  static final Set<String> allowlistPackages = {
    for (final app in supportedApps) app.packageName,
  };

  static final RegExp _blockedSensitivePattern = RegExp(
    r'\b(otp|kode\s*verifikasi|verification\s*code|kode\s*rahasia|pin\b|password|kata\s*sandi|jangan\s*berikan|rahasia|promo|diskon\s*hingga|cashback\s*hingga|voucher\s*menanti|klaim\s*sekarang)\b',
    caseSensitive: false,
  );

  static final RegExp _amountPattern = RegExp(
    r'(?:Rp\.?|IDR)\s*([0-9]{1,3}(?:[.,][0-9]{3})+|[0-9]+)(?:[,.]([0-9]{2}))?',
    caseSensitive: false,
  );

  static final RegExp _incomeCuePattern = RegExp(
    r'\b(dana\s*masuk|transfer\s*masuk|uang\s*masuk|terima\s*(?:dana|transfer|pembayaran|uang)|berhasil\s*diterima|top\s*up\s*berhasil|isi\s*saldo\s*berhasil|kredit\s*rekening|masuk\s*ke\s*rekening|dikirim\s*oleh|received)\b',
    caseSensitive: false,
  );

  static final RegExp _expenseCuePattern = RegExp(
    r'\b(pembayaran|bayar|qris|transaksi\s*berhasil|debit|keluar|transfer\s*(?:ke|berhasil)|pembelian|tagihan|potongan|paid|payment|berhasil\s*dibayar)\b',
    caseSensitive: false,
  );

  static final RegExp _merchantAfterCuePattern = RegExp(
    r'(?:\bdi\b|\bke\b|\bkepada\b|\bmerchant\b|\boutlet\b|\bto\b|\bat\b)\s+([A-Za-z0-9][A-Za-z0-9\s&.\-/]{1,36})',
    caseSensitive: false,
  );

  /// Mengubah teks notifikasi bank/e-wallet menjadi [CapturedNotificationDraft].
  /// Mengembalikan `null` jika paket tidak masuk allowlist, mengandung OTP/PIN/
  /// promo, atau tidak memuat nominal transaksi yang valid.
  static CapturedNotificationDraft? parse({
    required String packageName,
    required String notifTitle,
    required String notifBody,
    DateTime? timestamp,
    String? id,
    bool isSimulated = false,
  }) {
    final app = _findApp(packageName);
    if (app == null) return null;

    final combined = '${notifTitle.trim()} ${notifBody.trim()}'.trim();
    if (combined.isEmpty) return null;

    // Filter keras anti-OTP, anti-PIN, dan anti-promo.
    if (_blockedSensitivePattern.hasMatch(combined)) return null;

    final amountMatch = _amountPattern.firstMatch(combined);
    if (amountMatch == null) return null;

    final digits = (amountMatch.group(1) ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    final amount = double.tryParse(digits) ?? 0;
    if (amount <= 0 || amount > 1e12) return null;

    final isIncome = _incomeCuePattern.hasMatch(combined);
    final isExpense = _expenseCuePattern.hasMatch(combined);
    if (!isIncome && !isExpense) return null;

    final type = isIncome && !combined.toLowerCase().contains('qris')
        ? TransactionType.income
        : TransactionType.expense;

    final merchant = _extractMerchant(combined, fallback: app.label);
    final title = type == TransactionType.income
        ? (merchant == app.label ? 'Dana Masuk ${app.label}' : 'Masuk · $merchant')
        : (merchant == app.label ? 'Transaksi ${app.label}' : merchant);
    final categoryId = _guessCategory(merchant, combined, type);
    final when = timestamp ?? DateTime.now();

    return CapturedNotificationDraft(
      id: id ?? 'notif_${when.microsecondsSinceEpoch}',
      sourceApp: app.label,
      packageName: app.packageName,
      title: title,
      merchant: merchant,
      amount: amount,
      type: type,
      categoryId: categoryId,
      capturedAt: when,
      isSimulated: isSimulated,
    );
  }

  static SupportedNotificationApp? _findApp(String packageName) {
    for (final app in supportedApps) {
      if (app.packageName == packageName) return app;
    }
    return null;
  }

  static String _extractMerchant(String text, {required String fallback}) {
    final match = _merchantAfterCuePattern.firstMatch(text);
    if (match == null) return fallback;
    var raw = (match.group(1) ?? '').trim();
    raw = raw.replaceAll(
      RegExp(
        r'\b(sebesar|senilai|dengan|menggunakan|via|pada|tanggal|jam|berhasil|sukses|rp\.?|idr)\b.*$',
        caseSensitive: false,
      ),
      '',
    );
    raw = raw.replaceAll(RegExp(r'[\s.,:-]+$'), '').trim();
    if (raw.length < 2) return fallback;
    return raw.length > 40 ? raw.substring(0, 40).trim() : raw;
  }

  static String _guessCategory(
    String merchant,
    String text,
    TransactionType type,
  ) {
    if (type == TransactionType.income) return 'income';
    final hay = '$merchant $text'.toLowerCase();
    if (RegExp(
      r'kopi|coffee|cafe|resto|warung|makan|bakso|mie|ayam|sushi|kfc|mcd|starbucks|fore|kenangan|gofood|grabfood|shopeefood',
    ).hasMatch(hay)) {
      return 'food';
    }
    if (RegExp(
      r'gojek|goride|gocar|grab|transjakarta|mrt|krl|kai|bensin|pertamina|shell|parkir|tol',
    ).hasMatch(hay)) {
      return 'transport';
    }
    if (RegExp(
      r'indomaret|alfamart|superindo|hypermart|tokopedia|shopee|lazada|blibli|uniqlo|mall',
    ).hasMatch(hay)) {
      return 'shopping';
    }
    if (RegExp(
      r'pln|listrik|pdam|indihome|biznet|telkomsel|xl|indosat|wifi|pulsa|paket\s*data|bpjs',
    ).hasMatch(hay)) {
      return 'bills';
    }
    if (RegExp(r'netflix|spotify|youtube|bioskop|xxi|cgv|steam|game').hasMatch(hay)) {
      return 'entertainment';
    }
    return 'other';
  }
}
