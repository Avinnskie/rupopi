import 'package:cloud_firestore/cloud_firestore.dart';

import 'field_limits.dart';

enum PlannedPurchaseStatus { saved, bought, cancelled }

extension PlannedPurchaseStatusX on PlannedPurchaseStatus {
  String get code => name;

  String get label {
    switch (this) {
      case PlannedPurchaseStatus.saved:
        return 'Ditinjau Nanti';
      case PlannedPurchaseStatus.bought:
        return 'Sudah Dibeli';
      case PlannedPurchaseStatus.cancelled:
        return 'Dibatalkan';
    }
  }

  static PlannedPurchaseStatus fromCode(String value) {
    return PlannedPurchaseStatus.values.firstWhere(
      (e) => e.name == value,
      orElse: () => PlannedPurchaseStatus.saved,
    );
  }
}

/// A purchase simulation saved from "Coba Dulu" so the user can review it when
/// their next allowance/payday arrives, or continue straight into AI Scan Struk.
class PlannedPurchaseModel {
  const PlannedPurchaseModel({
    required this.id,
    required this.title,
    this.categoryId = 'shopping',
    required this.price,
    this.alternativePrice,
    required this.reviewDate,
    this.status = PlannedPurchaseStatus.saved,
    this.note,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String categoryId;
  final double price;
  final double? alternativePrice;
  final DateTime reviewDate;
  final PlannedPurchaseStatus status;
  final String? note;
  final DateTime createdAt;

  PlannedPurchaseModel copyWith({
    String? id,
    String? title,
    String? categoryId,
    double? price,
    double? alternativePrice,
    DateTime? reviewDate,
    PlannedPurchaseStatus? status,
    String? note,
    DateTime? createdAt,
  }) {
    return PlannedPurchaseModel(
      id: id ?? this.id,
      title: title ?? this.title,
      categoryId: categoryId ?? this.categoryId,
      price: price ?? this.price,
      alternativePrice: alternativePrice ?? this.alternativePrice,
      reviewDate: reviewDate ?? this.reviewDate,
      status: status ?? this.status,
      note: note ?? this.note,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'category_id': categoryId,
      'price': price,
      'alternative_price': alternativePrice,
      'review_date': reviewDate.toIso8601String(),
      'status': status.code,
      'note': note,
      'created_at': createdAt.toIso8601String(),
    };
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'title': title.clip(120),
      'categoryId': categoryId,
      'price': price,
      'alternativePrice': alternativePrice,
      'reviewDate': Timestamp.fromDate(reviewDate),
      'status': status.code,
      'note': note?.clip(400),
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  factory PlannedPurchaseModel.fromMap(Map<String, dynamic> map) {
    DateTime parseDate(dynamic raw) {
      if (raw is Timestamp) return raw.toDate();
      if (raw is String) return DateTime.tryParse(raw) ?? DateTime.now();
      return DateTime.now();
    }

    return PlannedPurchaseModel(
      id: map['id'] as String,
      title: map['title'] as String,
      categoryId:
          (map['categoryId'] ?? map['category_id']) as String? ?? 'shopping',
      price: (map['price'] as num?)?.toDouble() ?? 0,
      alternativePrice:
          ((map['alternativePrice'] ?? map['alternative_price']) as num?)
              ?.toDouble(),
      reviewDate: parseDate(map['reviewDate'] ?? map['review_date']),
      status: PlannedPurchaseStatusX.fromCode(
        map['status'] as String? ?? 'saved',
      ),
      note: map['note'] as String?,
      createdAt: parseDate(map['createdAt'] ?? map['created_at']),
    );
  }

  factory PlannedPurchaseModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return PlannedPurchaseModel.fromMap({...data, 'id': doc.id});
  }
}
