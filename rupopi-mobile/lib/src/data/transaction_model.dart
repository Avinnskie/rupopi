import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'field_limits.dart';

enum TransactionType { expense, income, transfer, savings }

extension TransactionTypeX on TransactionType {
  String get code => name;

  String get label {
    switch (this) {
      case TransactionType.expense:
        return 'Pengeluaran';
      case TransactionType.income:
        return 'Pemasukan';
      case TransactionType.transfer:
        return 'Transfer';
      case TransactionType.savings:
        return 'Tabungan';
    }
  }

  static TransactionType fromCode(String value) {
    return TransactionType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => TransactionType.expense,
    );
  }
}

class ReceiptLineItem {
  const ReceiptLineItem({
    required this.name,
    required this.quantity,
    required this.price,
  });

  final String name;
  final int quantity;
  final double price;

  double get subtotal => price;

  Map<String, dynamic> toMap() => {
    'name': name,
    'quantity': quantity,
    'price': price,
  };

  Map<String, dynamic> toFirestore() => {
    'name': name.trim().isEmpty ? 'Item' : name.clip(160),
    'quantity': quantity.clamp(0, 100000),
    'price': price < 0 ? 0 : price,
  };

  /// Aturan server hanya memeriksa sebagian barang, jadi isinya bisa saja
  /// aneh. Satu struk aneh tidak boleh menggagalkan seluruh catatan.
  factory ReceiptLineItem.fromMap(Map<String, dynamic> map) {
    final name = map['name'];
    final quantity = map['quantity'];
    final price = map['price'];
    return ReceiptLineItem(
      name: name is String ? name : 'Item',
      quantity: quantity is num ? quantity.toInt() : 1,
      price: price is num ? price.toDouble() : 0,
    );
  }
}

class TransactionModel {
  const TransactionModel({
    required this.id,
    required this.walletId,
    this.destinationWalletId,
    required this.title,
    this.merchant,
    required this.categoryId,
    required this.type,
    required this.amount,
    this.discountAmount = 0,
    this.isEntrusted = false,
    this.note,
    required this.occurredAt,
    this.isFromReceipt = false,
    this.receiptItems = const [],
  });

  final String id;
  final String walletId;
  final String? destinationWalletId;
  final String title;
  final String? merchant;
  final String categoryId;
  final TransactionType type;
  final double amount;
  final double discountAmount;
  final bool isEntrusted;
  final String? note;
  final DateTime occurredAt;
  final bool isFromReceipt;
  final List<ReceiptLineItem> receiptItems;

  bool get isPositiveDisplay => type == TransactionType.income;
  double get originalAmount => amount + discountAmount;

  /// True when this transfer sends money to an external recipient (not one of
  /// the user's own wallets).
  bool get isExternalTransfer =>
      type == TransactionType.transfer && destinationWalletId == null;

  /// True when money actually leaves the user's combined balance (regular
  /// expense or transfer to another person, excluding entrusted funds).
  bool get isNetOutflow =>
      !isEntrusted && (type == TransactionType.expense || isExternalTransfer);

  TransactionModel copyWith({
    String? id,
    String? walletId,
    String? destinationWalletId,
    String? title,
    String? merchant,
    String? categoryId,
    TransactionType? type,
    double? amount,
    double? discountAmount,
    bool? isEntrusted,
    String? note,
    DateTime? occurredAt,
    bool? isFromReceipt,
    List<ReceiptLineItem>? receiptItems,
  }) {
    return TransactionModel(
      id: id ?? this.id,
      walletId: walletId ?? this.walletId,
      destinationWalletId: destinationWalletId ?? this.destinationWalletId,
      title: title ?? this.title,
      merchant: merchant ?? this.merchant,
      categoryId: categoryId ?? this.categoryId,
      type: type ?? this.type,
      amount: amount ?? this.amount,
      discountAmount: discountAmount ?? this.discountAmount,
      isEntrusted: isEntrusted ?? this.isEntrusted,
      note: note ?? this.note,
      occurredAt: occurredAt ?? this.occurredAt,
      isFromReceipt: isFromReceipt ?? this.isFromReceipt,
      receiptItems: receiptItems ?? this.receiptItems,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'wallet_id': walletId,
      'destination_wallet_id': destinationWalletId,
      'title': title,
      'merchant': merchant,
      'category_id': categoryId,
      'type': type.code,
      'amount': amount,
      'discount_amount': discountAmount,
      'is_entrusted': isEntrusted,
      'note': note,
      'occurred_at': occurredAt.toIso8601String(),
      'is_from_receipt': isFromReceipt,
      'receipt_items': receiptItems.map((e) => e.toMap()).toList(),
    };
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'walletId': walletId,
      'destinationWalletId': destinationWalletId,
      'title': title.clip(120),
      'merchant': merchant?.clip(120),
      'categoryId': categoryId,
      'type': type.code,
      'amount': amount,
      if (discountAmount > 0) 'discountAmount': discountAmount,
      if (isEntrusted) 'isEntrusted': isEntrusted,
      'note': note?.clip(500),
      'occurredAt': Timestamp.fromDate(occurredAt),
      'isFromReceipt': isFromReceipt,
      'receiptItems': receiptItems
          .take(100)
          .map((e) => e.toFirestore())
          .toList(),
      'createdAt': FieldValue.serverTimestamp(),
    };
  }

  factory TransactionModel.fromMap(Map<String, dynamic> map) {
    final rawItems = map['receiptItems'] ?? map['receipt_items'];
    List<ReceiptLineItem> parsedItems = const [];
    if (rawItems is List) {
      parsedItems = rawItems
          .whereType<Map>()
          .map((m) => ReceiptLineItem.fromMap(Map<String, dynamic>.from(m)))
          .toList();
    } else if (rawItems is String && rawItems.isNotEmpty) {
      final decoded = jsonDecode(rawItems);
      if (decoded is List) {
        parsedItems = decoded
            .whereType<Map<String, dynamic>>()
            .map(ReceiptLineItem.fromMap)
            .toList();
      }
    }

    final rawDate = map['occurredAt'] ?? map['occurred_at'];
    DateTime occurred = DateTime.now();
    if (rawDate is Timestamp) {
      occurred = rawDate.toDate();
    } else if (rawDate is String) {
      occurred = DateTime.tryParse(rawDate) ?? DateTime.now();
    }

    return TransactionModel(
      id: map['id'] as String,
      walletId: (map['walletId'] ?? map['wallet_id']) as String,
      destinationWalletId:
          (map['destinationWalletId'] ?? map['destination_wallet_id'])
              as String?,
      title: map['title'] as String,
      merchant: map['merchant'] as String?,
      categoryId:
          (map['categoryId'] ?? map['category_id']) as String? ??
          'other_expense',
      type: TransactionTypeX.fromCode(map['type'] as String? ?? 'expense'),
      amount: (map['amount'] as num?)?.toDouble() ?? 0,
      discountAmount:
          ((map['discountAmount'] ?? map['discount_amount']) as num?)
              ?.toDouble() ??
          0,
      isEntrusted:
          (map['isEntrusted'] ?? map['is_entrusted']) as bool? ?? false,
      note: map['note'] as String?,
      occurredAt: occurred,
      isFromReceipt:
          (map['isFromReceipt'] ?? map['is_from_receipt']) as bool? ?? false,
      receiptItems: parsedItems,
    );
  }

  factory TransactionModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    final date = data['occurredAt'] ?? data['occurred_at'];
    if (data['amount'] is! num ||
        !(data['amount'] as num).isFinite ||
        !(date is Timestamp ||
            date is String && DateTime.tryParse(date) != null) ||
        !TransactionType.values.any((type) => type.code == data['type'])) {
      throw const FormatException('Data transaksi tidak lengkap.');
    }
    return TransactionModel.fromMap({...data, 'id': doc.id});
  }
}
