import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/rupopi_assets.dart';

import 'field_limits.dart';

class SavingsContribution {
  const SavingsContribution({
    required this.id,
    required this.goalId,
    this.walletId,
    required this.amount,
    this.note,
    required this.contributedAt,
  });

  final String id;
  final String goalId;
  final String? walletId;
  final double amount;
  final String? note;
  final DateTime contributedAt;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'goal_id': goalId,
      'wallet_id': walletId,
      'amount': amount,
      'note': note,
      'contributed_at': contributedAt.toIso8601String(),
    };
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'goalId': goalId,
      'walletId': walletId,
      'amount': amount,
      'note': note?.clip(300),
      'contributedAt': Timestamp.fromDate(contributedAt),
    };
  }

  factory SavingsContribution.fromMap(Map<String, dynamic> map) {
    final rawDate = map['contributedAt'] ?? map['contributed_at'];
    DateTime contributed = DateTime.now();
    if (rawDate is Timestamp) {
      contributed = rawDate.toDate();
    } else if (rawDate is String) {
      contributed = DateTime.tryParse(rawDate) ?? DateTime.now();
    }

    return SavingsContribution(
      id: map['id'] as String,
      goalId: (map['goalId'] ?? map['goal_id']) as String,
      walletId: (map['walletId'] ?? map['wallet_id']) as String?,
      amount: (map['amount'] as num?)?.toDouble() ?? 0,
      note: map['note'] as String?,
      contributedAt: contributed,
    );
  }

  factory SavingsContribution.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return SavingsContribution.fromMap({...data, 'id': doc.id});
  }
}

class SavingsGoalModel {
  const SavingsGoalModel({
    required this.id,
    required this.title,
    required this.targetAmount,
    required this.currentAmount,
    this.deadline,
    required this.colorHex,
    required this.iconKey,
    this.note,
    this.contributions = const [],
  });

  final String id;
  final String title;
  final double targetAmount;
  final double currentAmount;
  final DateTime? deadline;
  final String colorHex;
  final String iconKey;
  final String? note;
  final List<SavingsContribution> contributions;

  double get progress =>
      targetAmount <= 0 ? 0 : (currentAmount / targetAmount).clamp(0.0, 1.0);

  double get remainingAmount =>
      (targetAmount - currentAmount).clamp(0, double.infinity);

  bool get isCompleted => currentAmount >= targetAmount && targetAmount > 0;

  double? get suggestedMonthlyDeposit {
    if (deadline == null || isCompleted) return null;
    final daysLeft = deadline!.difference(DateTime.now()).inDays;
    if (daysLeft <= 0) return remainingAmount;
    final monthsLeft = (daysLeft / 30).ceil().clamp(1, 240);
    return remainingAmount / monthsLeft;
  }

  Color get color {
    final cleaned = colorHex.replaceAll('#', '');
    final value = int.tryParse('FF$cleaned', radix: 16);
    return value != null ? Color(value) : const Color(0xFFFFC546);
  }

  IconData get icon {
    switch (iconKey) {
      case 'shield':
        return Icons.shield_rounded;
      case 'flight':
        return Icons.flight_takeoff_rounded;
      case 'laptop':
        return Icons.laptop_mac_rounded;
      case 'home':
        return Icons.home_rounded;
      case 'car':
        return Icons.directions_car_rounded;
      case 'education':
        return Icons.school_rounded;
      case 'ring':
        return Icons.favorite_rounded;
      default:
        return Icons.savings_rounded;
    }
  }

  /// Resolves the custom Rupopi IP icon asset for a savings goal [iconKey].
  static String assetPathForIconKey(String iconKey) {
    switch (iconKey) {
      case 'shield':
        return RupopiAssets.featSisaAman;
      case 'flight':
        return RupopiAssets.catTravel;
      case 'laptop':
        return RupopiAssets.goalLaptop;
      case 'home':
        return RupopiAssets.goalHome;
      case 'car':
        return RupopiAssets.goalCar;
      case 'education':
        return RupopiAssets.goalEducation;
      case 'ring':
        return RupopiAssets.goalRing;
      case 'savings':
      default:
        return RupopiAssets.featNabung;
    }
  }

  String get assetPath => assetPathForIconKey(iconKey);

  SavingsGoalModel copyWith({
    String? id,
    String? title,
    double? targetAmount,
    double? currentAmount,
    DateTime? deadline,
    bool clearDeadline = false,
    String? colorHex,
    String? iconKey,
    String? note,
    List<SavingsContribution>? contributions,
  }) {
    return SavingsGoalModel(
      id: id ?? this.id,
      title: title ?? this.title,
      targetAmount: targetAmount ?? this.targetAmount,
      currentAmount: currentAmount ?? this.currentAmount,
      deadline: clearDeadline ? null : (deadline ?? this.deadline),
      colorHex: colorHex ?? this.colorHex,
      iconKey: iconKey ?? this.iconKey,
      note: note ?? this.note,
      contributions: contributions ?? this.contributions,
    );
  }

  Map<String, dynamic> toMap({bool includeContributions = false}) {
    return {
      'id': id,
      'title': title,
      'target_amount': targetAmount,
      'current_amount': currentAmount,
      'deadline': deadline?.toIso8601String(),
      'color_hex': colorHex,
      'icon_key': iconKey,
      'note': note,
      if (includeContributions)
        'contributions': contributions.map((c) => c.toMap()).toList(),
    };
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'title': title.clip(100),
      'targetAmount': targetAmount,
      'currentAmount': currentAmount,
      'deadline': deadline != null ? Timestamp.fromDate(deadline!) : null,
      'colorHex': colorHex,
      'iconKey': iconKey,
      'note': note?.clip(400),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  factory SavingsGoalModel.fromMap(Map<String, dynamic> map) {
    final rawContribs = map['contributions'];
    final contribs = rawContribs is List
        ? rawContribs
            .whereType<Map>()
            .map((m) => SavingsContribution.fromMap(Map<String, dynamic>.from(m)))
            .toList()
        : <SavingsContribution>[];

    final rawDeadline = map['deadline'];
    DateTime? parsedDeadline;
    if (rawDeadline is Timestamp) {
      parsedDeadline = rawDeadline.toDate();
    } else if (rawDeadline is String) {
      parsedDeadline = DateTime.tryParse(rawDeadline);
    }

    return SavingsGoalModel(
      id: map['id'] as String,
      title: map['title'] as String,
      targetAmount:
          ((map['targetAmount'] ?? map['target_amount']) as num?)?.toDouble() ??
              0,
      currentAmount:
          ((map['currentAmount'] ?? map['current_amount']) as num?)?.toDouble() ??
              0,
      deadline: parsedDeadline,
      colorHex:
          (map['colorHex'] ?? map['color_hex']) as String? ?? '#FFC546',
      iconKey: (map['iconKey'] ?? map['icon_key']) as String? ?? 'savings',
      note: map['note'] as String?,
      contributions: contribs,
    );
  }

  factory SavingsGoalModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc, {
    List<SavingsContribution> contributions = const [],
  }) {
    final data = doc.data() ?? <String, dynamic>{};
    return SavingsGoalModel.fromMap({...data, 'id': doc.id})
        .copyWith(contributions: contributions);
  }
}
