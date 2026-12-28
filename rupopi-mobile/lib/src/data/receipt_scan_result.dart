import '../lib/receipt_total_finder.dart';
import 'transaction_model.dart';
import 'wallet_model.dart';

class ReceiptScanResult {
  const ReceiptScanResult({
    required this.merchant,
    required this.totalAmount,
    this.discountAmount = 0,
    this.adminFee = 0,
    required this.categoryId,
    required this.detectedDate,
    required this.items,
    required this.rawText,
    required this.confidence,
    this.totalCheck = ReceiptTotalCheck.guessed,
    this.alternativeTotals = const [],
    this.detectedType = TransactionType.expense,
    this.suggestedSourceWalletType,
    this.suggestedDestinationWalletType,
    this.suggestedDestinationHint,
    this.imagePath,
    this.isSimulated = false,
    this.isAppScreen = false,
    this.isMerchantRecognized = false,
  });

  final String merchant;
  final double totalAmount;
  final double discountAmount;
  final double adminFee;
  final String categoryId;
  final DateTime detectedDate;
  final List<ReceiptLineItem> items;
  final String rawText;
  final double confidence;

  /// Bukti yang mendukung [totalAmount].
  final ReceiptTotalCheck totalCheck;

  /// Angka lain di struk yang mungkin totalnya.
  final List<double> alternativeTotals;
  final TransactionType detectedType;
  final WalletType? suggestedSourceWalletType;
  final WalletType? suggestedDestinationWalletType;
  final String? suggestedDestinationHint;
  final String? imagePath;
  final bool isSimulated;

  /// Tangkapan layar aplikasi, bukan struk kertas.
  final bool isAppScreen;

  /// Namanya cocok dengan merek terkenal atau toko yang pernah dicatat.
  final bool isMerchantRecognized;

  double get originalAmount => totalAmount + discountAmount;
  bool get isTopUp => detectedType == TransactionType.transfer;

  ReceiptScanResult copyWith({
    String? merchant,
    double? totalAmount,
    double? discountAmount,
    double? adminFee,
    String? categoryId,
    DateTime? detectedDate,
    List<ReceiptLineItem>? items,
    String? rawText,
    double? confidence,
    ReceiptTotalCheck? totalCheck,
    List<double>? alternativeTotals,
    TransactionType? detectedType,
    WalletType? suggestedSourceWalletType,
    WalletType? suggestedDestinationWalletType,
    String? suggestedDestinationHint,
    String? imagePath,
    bool? isSimulated,
    bool? isAppScreen,
    bool? isMerchantRecognized,
  }) {
    return ReceiptScanResult(
      merchant: merchant ?? this.merchant,
      totalAmount: totalAmount ?? this.totalAmount,
      discountAmount: discountAmount ?? this.discountAmount,
      adminFee: adminFee ?? this.adminFee,
      categoryId: categoryId ?? this.categoryId,
      detectedDate: detectedDate ?? this.detectedDate,
      items: items ?? this.items,
      rawText: rawText ?? this.rawText,
      confidence: confidence ?? this.confidence,
      totalCheck: totalCheck ?? this.totalCheck,
      alternativeTotals: alternativeTotals ?? this.alternativeTotals,
      detectedType: detectedType ?? this.detectedType,
      suggestedSourceWalletType:
          suggestedSourceWalletType ?? this.suggestedSourceWalletType,
      suggestedDestinationWalletType:
          suggestedDestinationWalletType ?? this.suggestedDestinationWalletType,
      suggestedDestinationHint:
          suggestedDestinationHint ?? this.suggestedDestinationHint,
      imagePath: imagePath ?? this.imagePath,
      isSimulated: isSimulated ?? this.isSimulated,
      isAppScreen: isAppScreen ?? this.isAppScreen,
      isMerchantRecognized: isMerchantRecognized ?? this.isMerchantRecognized,
    );
  }
}
