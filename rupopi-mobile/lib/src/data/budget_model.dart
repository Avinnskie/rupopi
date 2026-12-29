import 'package:cloud_firestore/cloud_firestore.dart';

enum BudgetHealth { safe, warning, exceeded }

class BudgetModel {
  const BudgetModel({
    required this.id,
    required this.categoryId,
    required this.monthKey,
    required this.limitAmount,
    this.warningThreshold = 0.80,
  });

  final String id;
  final String categoryId;
  final String monthKey; // YYYY-MM
  final double limitAmount;
  final double warningThreshold;

  /// Budget yang berlaku di bulan [monthKey], satu untuk tiap kategori.
  ///
  /// Kategori yang belum diatur di bulan itu memakai batas terakhirnya dari
  /// bulan sebelumnya. Hasilnya selalu bertanda [monthKey], supaya peringatan
  /// yang sudah terkirim bulan lalu tidak dianggap milik bulan ini.
  ///
  /// Batasnya dihitung, bukan disalin menjadi dokumen baru. Dua HP yang dibuka
  /// di awal bulan jadi tidak bisa menggandakannya.
  static List<BudgetModel> activeIn(
    String monthKey,
    Iterable<BudgetModel> budgets,
  ) {
    final latest = <String, BudgetModel>{};
    for (final b in budgets) {
      if (b.monthKey.compareTo(monthKey) > 0) continue;
      final known = latest[b.categoryId];
      if (known == null || b.monthKey.compareTo(known.monthKey) > 0) {
        latest[b.categoryId] = b;
      }
    }
    return [
      for (final b in latest.values)
        b.monthKey == monthKey ? b : b.copyWith(monthKey: monthKey),
    ];
  }

  BudgetHealth evaluateHealth(double spent) {
    if (limitAmount <= 0) return BudgetHealth.safe;
    final ratio = spent / limitAmount;
    if (ratio >= 1.0) return BudgetHealth.exceeded;
    if (ratio >= warningThreshold) return BudgetHealth.warning;
    return BudgetHealth.safe;
  }

  double usageRatio(double spent) {
    if (limitAmount <= 0) return 0;
    return (spent / limitAmount).clamp(0.0, 2.0);
  }

  BudgetModel copyWith({
    String? id,
    String? categoryId,
    String? monthKey,
    double? limitAmount,
    double? warningThreshold,
  }) {
    return BudgetModel(
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      monthKey: monthKey ?? this.monthKey,
      limitAmount: limitAmount ?? this.limitAmount,
      warningThreshold: warningThreshold ?? this.warningThreshold,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'category_id': categoryId,
      'month_key': monthKey,
      'limit_amount': limitAmount,
      'warning_threshold': warningThreshold,
    };
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'categoryId': categoryId,
      'monthKey': monthKey,
      'limitAmount': limitAmount,
      'warningThreshold': warningThreshold,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  factory BudgetModel.fromMap(Map<String, dynamic> map) {
    return BudgetModel(
      id: map['id'] as String,
      categoryId: (map['categoryId'] ?? map['category_id']) as String,
      monthKey: (map['monthKey'] ?? map['month_key']) as String,
      limitAmount:
          ((map['limitAmount'] ?? map['limit_amount']) as num?)?.toDouble() ?? 0,
      warningThreshold: ((map['warningThreshold'] ?? map['warning_threshold'])
                  as num?)
              ?.toDouble() ??
          0.80,
    );
  }

  factory BudgetModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return BudgetModel.fromMap({...data, 'id': doc.id});
  }
}
