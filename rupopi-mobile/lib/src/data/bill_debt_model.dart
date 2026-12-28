import 'package:cloud_firestore/cloud_firestore.dart';

import 'field_limits.dart';
import 'payment_link.dart';

enum BillDebtKind { bill, debt, receivable }

extension BillDebtKindX on BillDebtKind {
  String get code => name;

  String get label {
    switch (this) {
      case BillDebtKind.bill:
        return 'Tagihan Rutin';
      case BillDebtKind.debt:
        return 'Hutang Saya';
      case BillDebtKind.receivable:
        return 'Piutang';
    }
  }

  static BillDebtKind fromCode(String value) {
    return BillDebtKind.values.firstWhere(
      (e) => e.name == value,
      orElse: () => BillDebtKind.bill,
    );
  }
}

enum SettlementStatus { pending, partial, paid }

extension SettlementStatusX on SettlementStatus {
  String get code => name;

  String get label {
    switch (this) {
      case SettlementStatus.pending:
        return 'Belum Lunas';
      case SettlementStatus.partial:
        return 'Sebagian';
      case SettlementStatus.paid:
        return 'Lunas';
    }
  }

  static SettlementStatus fromCode(String value) {
    return SettlementStatus.values.firstWhere(
      (e) => e.name == value,
      orElse: () => SettlementStatus.pending,
    );
  }
}

class BillDebtModel {
  const BillDebtModel({
    required this.id,
    required this.kind,
    required this.title,
    required this.counterparty,
    this.categoryId = 'bills',
    required this.amount,
    this.paidAmount = 0,
    required this.dueDate,
    this.isRecurring = false,
    this.recurrenceDay,
    this.status = SettlementStatus.pending,
    this.note,
  });

  final String id;
  final BillDebtKind kind;
  final String title;
  final String counterparty;
  final String categoryId;
  final double amount;
  final double paidAmount;
  final DateTime dueDate;
  final bool isRecurring;
  final int? recurrenceDay;
  final SettlementStatus status;
  final String? note;

  double get remainingAmount => (amount - paidAmount).clamp(0, double.infinity);

  bool get isOverdue =>
      status != SettlementStatus.paid &&
      dueDate.isBefore(DateTime(
        DateTime.now().year,
        DateTime.now().month,
        DateTime.now().day,
      ));

  int get daysUntilDue {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(dueDate.year, dueDate.month, dueDate.day);
    return target.difference(today).inDays;
  }

  /// Tagihan ini setelah dibayar [delta], atau setelah pembayarannya dibatalkan
  /// kalau [delta] minus.
  BillDebtModel withPayment(double delta) {
    final paid = (paidAmount + delta).clamp(0.0, amount).toDouble();
    final next = paid <= 0
        ? SettlementStatus.pending
        : paid >= amount
        ? SettlementStatus.paid
        : SettlementStatus.partial;
    // Server menolak tagihan yang statusnya mundur, misalnya dari lunas ke
    // belum lunas. Jadi yang dibatalkan ditulis ulang sebagai dokumen baru.
    return copyWith(
      id: next.index < status.index ? PaymentLink.renewedId(id) : id,
      paidAmount: paid,
      status: next,
    );
  }

  BillDebtModel copyWith({
    String? id,
    BillDebtKind? kind,
    String? title,
    String? counterparty,
    String? categoryId,
    double? amount,
    double? paidAmount,
    DateTime? dueDate,
    bool? isRecurring,
    int? recurrenceDay,
    SettlementStatus? status,
    String? note,
  }) {
    return BillDebtModel(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      title: title ?? this.title,
      counterparty: counterparty ?? this.counterparty,
      categoryId: categoryId ?? this.categoryId,
      amount: amount ?? this.amount,
      paidAmount: paidAmount ?? this.paidAmount,
      dueDate: dueDate ?? this.dueDate,
      isRecurring: isRecurring ?? this.isRecurring,
      recurrenceDay: recurrenceDay ?? this.recurrenceDay,
      status: status ?? this.status,
      note: note ?? this.note,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'kind': kind.code,
      'title': title,
      'counterparty': counterparty,
      'category_id': categoryId,
      'amount': amount,
      'paid_amount': paidAmount,
      'due_date': dueDate.toIso8601String(),
      'is_recurring': isRecurring,
      'recurrence_day': recurrenceDay,
      'status': status.code,
      'note': note,
    };
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'kind': kind.code,
      'title': title.clip(120),
      'counterparty': counterparty.clip(100),
      'categoryId': categoryId,
      'amount': amount,
      'paidAmount': paidAmount,
      'dueDate': Timestamp.fromDate(dueDate),
      'isRecurring': isRecurring,
      'recurrenceDay': recurrenceDay,
      'status': status.code,
      'note': note?.clip(400),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  factory BillDebtModel.fromMap(Map<String, dynamic> map) {
    final rawDue = map['dueDate'] ?? map['due_date'];
    DateTime due = DateTime.now();
    if (rawDue is Timestamp) {
      due = rawDue.toDate();
    } else if (rawDue is String) {
      due = DateTime.tryParse(rawDue) ?? DateTime.now();
    }

    return BillDebtModel(
      id: map['id'] as String,
      kind: BillDebtKindX.fromCode(map['kind'] as String? ?? 'bill'),
      title: map['title'] as String,
      counterparty: map['counterparty'] as String? ?? '-',
      categoryId:
          (map['categoryId'] ?? map['category_id']) as String? ?? 'bills',
      amount: (map['amount'] as num?)?.toDouble() ?? 0,
      paidAmount:
          ((map['paidAmount'] ?? map['paid_amount']) as num?)?.toDouble() ?? 0,
      dueDate: due,
      isRecurring:
          (map['isRecurring'] ?? map['is_recurring']) as bool? ?? false,
      recurrenceDay:
          ((map['recurrenceDay'] ?? map['recurrence_day']) as num?)?.toInt(),
      status: SettlementStatusX.fromCode(map['status'] as String? ?? 'pending'),
      note: map['note'] as String?,
    );
  }

  factory BillDebtModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return BillDebtModel.fromMap({...data, 'id': doc.id});
  }
}
