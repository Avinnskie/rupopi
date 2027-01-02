import 'package:cloud_firestore/cloud_firestore.dart';

import 'transaction_model.dart';

/// Metode pembagian tagihan pada fitur Split Bill.
enum SplitBillMethod { equal, byItem, customAmount, percentage }

extension SplitBillMethodX on SplitBillMethod {
  String get code => switch (this) {
    SplitBillMethod.equal => 'equal',
    SplitBillMethod.byItem => 'byItem',
    SplitBillMethod.customAmount => 'customAmount',
    SplitBillMethod.percentage => 'percentage',
  };

  String get label => switch (this) {
    SplitBillMethod.equal => 'Bagi Rata',
    SplitBillMethod.byItem => 'Per Menu / Item',
    SplitBillMethod.customAmount => 'Nominal Bebas',
    SplitBillMethod.percentage => 'Persentase',
  };

  static SplitBillMethod fromCode(String? code) => switch (code) {
    'byItem' => SplitBillMethod.byItem,
    'customAmount' => SplitBillMethod.customAmount,
    'percentage' => SplitBillMethod.percentage,
    _ => SplitBillMethod.equal,
  };
}

/// Siklus hidup tagihan patungan.
enum SplitBillStatus { draft, open, settled, cancelled }

extension SplitBillStatusX on SplitBillStatus {
  String get code => switch (this) {
    SplitBillStatus.draft => 'draft',
    SplitBillStatus.open => 'open',
    SplitBillStatus.settled => 'settled',
    SplitBillStatus.cancelled => 'cancelled',
  };

  String get label => switch (this) {
    SplitBillStatus.draft => 'Draf',
    SplitBillStatus.open => 'Menunggu Lunas',
    SplitBillStatus.settled => 'Lunas',
    SplitBillStatus.cancelled => 'Dibatalkan',
  };

  static SplitBillStatus fromCode(String? code) => switch (code) {
    'draft' => SplitBillStatus.draft,
    'settled' => SplitBillStatus.settled,
    'cancelled' => SplitBillStatus.cancelled,
    _ => SplitBillStatus.open,
  };
}

/// Satu orang yang ikut menanggung tagihan patungan.
class SplitBillParticipant {
  const SplitBillParticipant({
    required this.id,
    required this.name,
    this.linkedUid,
    this.isPayer = false,
    this.paidAmount = 0,
    this.isSettled = false,
    this.settledAt,
    this.customShareAmount,
    this.percentage,
  });

  final String id;
  final String name;
  final String? linkedUid;
  final bool isPayer;
  final double paidAmount;
  final bool isSettled;
  final DateTime? settledAt;
  final double? customShareAmount;
  final double? percentage;

  SplitBillParticipant copyWith({
    String? name,
    String? linkedUid,
    bool? isPayer,
    double? paidAmount,
    bool? isSettled,
    DateTime? settledAt,
    bool clearSettledAt = false,
    double? customShareAmount,
    double? percentage,
  }) => SplitBillParticipant(
    id: id,
    name: name ?? this.name,
    linkedUid: linkedUid ?? this.linkedUid,
    isPayer: isPayer ?? this.isPayer,
    paidAmount: paidAmount ?? this.paidAmount,
    isSettled: isSettled ?? this.isSettled,
    settledAt: clearSettledAt ? null : (settledAt ?? this.settledAt),
    customShareAmount: customShareAmount ?? this.customShareAmount,
    percentage: percentage ?? this.percentage,
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'linkedUid': linkedUid,
    'isPayer': isPayer,
    'paidAmount': paidAmount,
    'isSettled': isSettled,
    'settledAt': settledAt?.toIso8601String(),
    'customShareAmount': customShareAmount,
    'percentage': percentage,
  };

  factory SplitBillParticipant.fromMap(Map<String, dynamic> map) =>
      SplitBillParticipant(
        id: map['id'] as String? ?? '',
        name: map['name'] as String? ?? 'Teman',
        linkedUid: map['linkedUid'] as String?,
        isPayer: map['isPayer'] as bool? ?? false,
        paidAmount: (map['paidAmount'] as num?)?.toDouble() ?? 0,
        isSettled: map['isSettled'] as bool? ?? false,
        settledAt: _parseDate(map['settledAt']),
        customShareAmount: (map['customShareAmount'] as num?)?.toDouble(),
        percentage: (map['percentage'] as num?)?.toDouble(),
      );
}

/// Satu baris menu/barang dalam Split Bill per item (terhubung langsung
/// dengan hasil AI Scan Struk [ReceiptLineItem]).
class SplitBillItem {
  const SplitBillItem({
    required this.id,
    required this.name,
    required this.unitPrice,
    this.quantity = 1,
    this.assignedParticipantIds = const [],
  });

  final String id;
  final String name;
  final double unitPrice;
  final int quantity;
  final List<String> assignedParticipantIds;

  double get lineTotal => unitPrice * quantity;

  SplitBillItem copyWith({
    String? name,
    double? unitPrice,
    int? quantity,
    List<String>? assignedParticipantIds,
  }) => SplitBillItem(
    id: id,
    name: name ?? this.name,
    unitPrice: unitPrice ?? this.unitPrice,
    quantity: quantity ?? this.quantity,
    assignedParticipantIds:
        assignedParticipantIds ?? this.assignedParticipantIds,
  );

  factory SplitBillItem.fromReceiptLineItem(
    ReceiptLineItem item, {
    required String id,
    List<String> assignedParticipantIds = const [],
  }) {
    final qty = item.quantity <= 0 ? 1 : item.quantity;
    return SplitBillItem(
      id: id,
      name: item.name,
      unitPrice: item.price / qty,
      quantity: qty,
      assignedParticipantIds: assignedParticipantIds,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'unitPrice': unitPrice,
    'quantity': quantity,
    'assignedParticipantIds': assignedParticipantIds,
  };

  factory SplitBillItem.fromMap(Map<String, dynamic> map) => SplitBillItem(
    id: map['id'] as String? ?? '',
    name: map['name'] as String? ?? 'Item',
    unitPrice: (map['unitPrice'] as num?)?.toDouble() ?? 0,
    quantity: (map['quantity'] as num?)?.toInt() ?? 1,
    assignedParticipantIds: [
      ...(map['assignedParticipantIds'] as List? ?? const [])
          .whereType<String>(),
    ],
  );
}

/// Dokumen utama Split Bill yang disimpan secara offline-first di perangkat
/// dan siap disinkronkan ke `/users/{uid}/split_bills/{billId}`.
class SplitBillModel {
  const SplitBillModel({
    required this.id,
    required this.title,
    this.merchant,
    this.walletId,
    this.sharedWalletId,
    this.sourceTransactionId,
    required this.payerId,
    this.method = SplitBillMethod.equal,
    this.status = SplitBillStatus.open,
    required this.subtotal,
    this.taxAmount = 0,
    this.serviceChargeAmount = 0,
    this.discountAmount = 0,
    required this.totalAmount,
    required this.participants,
    this.items = const [],
    this.note,
    required this.occurredAt,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String? merchant;
  final String? walletId;
  final String? sharedWalletId;
  final String? sourceTransactionId;
  final String payerId;
  final SplitBillMethod method;
  final SplitBillStatus status;
  final double subtotal;
  final double taxAmount;
  final double serviceChargeAmount;
  final double discountAmount;
  final double totalAmount;
  final List<SplitBillParticipant> participants;
  final List<SplitBillItem> items;
  final String? note;
  final DateTime occurredAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isFullySettled =>
      status == SplitBillStatus.settled ||
      (participants.isNotEmpty &&
          participants.every((p) => p.isPayer || p.isSettled));

  SplitBillModel copyWith({
    String? title,
    String? merchant,
    String? walletId,
    String? sharedWalletId,
    String? sourceTransactionId,
    String? payerId,
    SplitBillMethod? method,
    SplitBillStatus? status,
    double? subtotal,
    double? taxAmount,
    double? serviceChargeAmount,
    double? discountAmount,
    double? totalAmount,
    List<SplitBillParticipant>? participants,
    List<SplitBillItem>? items,
    String? note,
    DateTime? occurredAt,
    DateTime? updatedAt,
  }) => SplitBillModel(
    id: id,
    title: title ?? this.title,
    merchant: merchant ?? this.merchant,
    walletId: walletId ?? this.walletId,
    sharedWalletId: sharedWalletId ?? this.sharedWalletId,
    sourceTransactionId: sourceTransactionId ?? this.sourceTransactionId,
    payerId: payerId ?? this.payerId,
    method: method ?? this.method,
    status: status ?? this.status,
    subtotal: subtotal ?? this.subtotal,
    taxAmount: taxAmount ?? this.taxAmount,
    serviceChargeAmount: serviceChargeAmount ?? this.serviceChargeAmount,
    discountAmount: discountAmount ?? this.discountAmount,
    totalAmount: totalAmount ?? this.totalAmount,
    participants: participants ?? this.participants,
    items: items ?? this.items,
    note: note ?? this.note,
    occurredAt: occurredAt ?? this.occurredAt,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'title': title,
    'merchant': merchant,
    'walletId': walletId,
    'sharedWalletId': sharedWalletId,
    'sourceTransactionId': sourceTransactionId,
    'payerId': payerId,
    'method': method.code,
    'status': status.code,
    'subtotal': subtotal,
    'taxAmount': taxAmount,
    'serviceChargeAmount': serviceChargeAmount,
    'discountAmount': discountAmount,
    'totalAmount': totalAmount,
    'participants': participants.map((p) => p.toMap()).toList(),
    'items': items.map((i) => i.toMap()).toList(),
    'note': note,
    'occurredAt': occurredAt.toIso8601String(),
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  Map<String, dynamic> toFirestore() => {
    'id': id,
    'title': _clip(title, 120),
    'merchant': merchant == null ? null : _clip(merchant!, 120),
    'walletId': walletId == null ? null : _clip(walletId!, 64),
    'sharedWalletId': sharedWalletId == null
        ? null
        : _clip(sharedWalletId!, 64),
    'sourceTransactionId': sourceTransactionId == null
        ? null
        : _clip(sourceTransactionId!, 128),
    'payerId': _clip(payerId, 64),
    'method': method.code,
    'status': status.code,
    'subtotal': subtotal,
    'taxAmount': taxAmount,
    'serviceChargeAmount': serviceChargeAmount,
    'discountAmount': discountAmount,
    'totalAmount': totalAmount,
    'participants': participants.take(30).map((p) => p.toMap()).toList(),
    'items': items.take(100).map((i) => i.toMap()).toList(),
    'note': note == null ? null : _clip(note!, 500),
    'occurredAt': Timestamp.fromDate(occurredAt),
    'createdAt': Timestamp.fromDate(createdAt),
    'updatedAt': Timestamp.fromDate(updatedAt),
  };

  factory SplitBillModel.fromMap(Map<String, dynamic> map) {
    final now = DateTime.now();
    return SplitBillModel(
      id: map['id'] as String? ?? '',
      title: map['title'] as String? ?? 'Patungan',
      merchant: map['merchant'] as String?,
      walletId: map['walletId'] as String?,
      sharedWalletId: map['sharedWalletId'] as String?,
      sourceTransactionId: map['sourceTransactionId'] as String?,
      payerId: map['payerId'] as String? ?? '',
      method: SplitBillMethodX.fromCode(map['method'] as String?),
      status: SplitBillStatusX.fromCode(map['status'] as String?),
      subtotal: (map['subtotal'] as num?)?.toDouble() ?? 0,
      taxAmount: (map['taxAmount'] as num?)?.toDouble() ?? 0,
      serviceChargeAmount:
          (map['serviceChargeAmount'] as num?)?.toDouble() ?? 0,
      discountAmount: (map['discountAmount'] as num?)?.toDouble() ?? 0,
      totalAmount: (map['totalAmount'] as num?)?.toDouble() ?? 0,
      participants: (map['participants'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => SplitBillParticipant.fromMap(Map<String, dynamic>.from(e)))
          .toList(),
      items: (map['items'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => SplitBillItem.fromMap(Map<String, dynamic>.from(e)))
          .toList(),
      note: map['note'] as String?,
      occurredAt: _parseDate(map['occurredAt']) ?? now,
      createdAt: _parseDate(map['createdAt']) ?? now,
      updatedAt: _parseDate(map['updatedAt']) ?? now,
    );
  }

  factory SplitBillModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return SplitBillModel.fromMap({...data, 'id': data['id'] ?? doc.id});
  }
}

DateTime? _parseDate(Object? raw) {
  if (raw == null) return null;
  if (raw is Timestamp) return raw.toDate();
  if (raw is DateTime) return raw;
  if (raw is String && raw.isNotEmpty) return DateTime.tryParse(raw);
  return null;
}

String _clip(String text, int maxLen) =>
    text.length <= maxLen ? text : text.substring(0, maxLen);
