import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/rupopi_assets.dart';

import 'field_limits.dart';

enum EntrustedPurpose {
  sharedBill,
  groupCash,
  eventFund,
  familyErrand,
  other,
}

extension EntrustedPurposeX on EntrustedPurpose {
  String get code => name;

  String get label {
    switch (this) {
      case EntrustedPurpose.sharedBill:
        return 'Patungan Kos / Tagihan';
      case EntrustedPurpose.groupCash:
        return 'Uang Kas';
      case EntrustedPurpose.eventFund:
        return 'Dana Acara';
      case EntrustedPurpose.familyErrand:
        return 'Titipan Keluarga';
      case EntrustedPurpose.other:
        return 'Titipan Lainnya';
    }
  }

  IconData get icon {
    switch (this) {
      case EntrustedPurpose.sharedBill:
        return Icons.home_work_outlined;
      case EntrustedPurpose.groupCash:
        return Icons.groups_2_outlined;
      case EntrustedPurpose.eventFund:
        return Icons.celebration_outlined;
      case EntrustedPurpose.familyErrand:
        return Icons.shopping_bag_outlined;
      case EntrustedPurpose.other:
        return Icons.handshake_outlined;
    }
  }

  String get assetPath {
    switch (this) {
      case EntrustedPurpose.sharedBill:
        return RupopiAssets.goalHome;
      case EntrustedPurpose.groupCash:
        return RupopiAssets.featTitipan;
      case EntrustedPurpose.eventFund:
        return RupopiAssets.catHiburan;
      case EntrustedPurpose.familyErrand:
        return RupopiAssets.catBelanja;
      case EntrustedPurpose.other:
        return RupopiAssets.featTitipan;
    }
  }

  static EntrustedPurpose fromCode(String value) {
    return EntrustedPurpose.values.firstWhere(
      (e) => e.name == value,
      orElse: () => EntrustedPurpose.other,
    );
  }
}

/// Represents earmarked money held inside one of the user's wallets that belongs
/// to someone else or a group (e.g. roommate rent split, class cash, family
/// grocery money). Included in the actual wallet balance so it matches m-banking,
/// but excluded from personal safe-to-spend & cashflow analytics.
class EntrustedFundModel {
  const EntrustedFundModel({
    required this.id,
    required this.walletId,
    required this.title,
    required this.ownerName,
    this.purpose = EntrustedPurpose.sharedBill,
    required this.amount,
    this.releasedAmount = 0,
    this.isSettled = false,
    this.note,
    required this.createdAt,
  });

  final String id;
  final String walletId;
  final String title;
  final String ownerName;
  final EntrustedPurpose purpose;
  final double amount;
  final double releasedAmount;
  final bool isSettled;
  final String? note;
  final DateTime createdAt;

  double get remainingAmount =>
      isSettled ? 0 : (amount - releasedAmount).clamp(0, double.infinity);

  double get releaseProgress =>
      amount <= 0 ? 1.0 : (releasedAmount / amount).clamp(0.0, 1.0);

  EntrustedFundModel copyWith({
    String? id,
    String? walletId,
    String? title,
    String? ownerName,
    EntrustedPurpose? purpose,
    double? amount,
    double? releasedAmount,
    bool? isSettled,
    String? note,
    DateTime? createdAt,
  }) {
    return EntrustedFundModel(
      id: id ?? this.id,
      walletId: walletId ?? this.walletId,
      title: title ?? this.title,
      ownerName: ownerName ?? this.ownerName,
      purpose: purpose ?? this.purpose,
      amount: amount ?? this.amount,
      releasedAmount: releasedAmount ?? this.releasedAmount,
      isSettled: isSettled ?? this.isSettled,
      note: note ?? this.note,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'wallet_id': walletId,
      'title': title,
      'owner_name': ownerName,
      'purpose': purpose.code,
      'amount': amount,
      'released_amount': releasedAmount,
      'is_settled': isSettled,
      'note': note,
      'created_at': createdAt.toIso8601String(),
    };
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'walletId': walletId,
      'title': title.clip(120),
      'ownerName': ownerName.clip(100),
      'purpose': purpose.code,
      'amount': amount,
      'releasedAmount': releasedAmount,
      'isSettled': isSettled,
      'note': note?.clip(400),
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  factory EntrustedFundModel.fromMap(Map<String, dynamic> map) {
    final rawCreated = map['createdAt'] ?? map['created_at'];
    DateTime created = DateTime.now();
    if (rawCreated is Timestamp) {
      created = rawCreated.toDate();
    } else if (rawCreated is String) {
      created = DateTime.tryParse(rawCreated) ?? DateTime.now();
    }

    final amt = (map['amount'] as num?)?.toDouble() ?? 0;
    final rel =
        ((map['releasedAmount'] ?? map['released_amount']) as num?)?.toDouble() ??
            0;
    final settled =
        (map['isSettled'] ?? map['is_settled']) as bool? ?? (rel >= amt && amt > 0);

    return EntrustedFundModel(
      id: map['id'] as String,
      walletId: (map['walletId'] ?? map['wallet_id']) as String,
      title: map['title'] as String,
      ownerName: (map['ownerName'] ?? map['owner_name']) as String? ?? '-',
      purpose: EntrustedPurposeX.fromCode(map['purpose'] as String? ?? 'other'),
      amount: amt,
      releasedAmount: rel,
      isSettled: settled,
      note: map['note'] as String?,
      createdAt: created,
    );
  }

  factory EntrustedFundModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return EntrustedFundModel.fromMap({...data, 'id': doc.id});
  }
}
