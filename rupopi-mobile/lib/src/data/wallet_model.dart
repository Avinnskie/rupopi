import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../lib/formatters.dart';
import 'field_limits.dart';

enum WalletType { cash, bank, ewallet }

extension WalletTypeX on WalletType {
  String get code => name;

  String get label {
    switch (this) {
      case WalletType.cash:
        return 'Tunai';
      case WalletType.bank:
        return 'Rekening Bank';
      case WalletType.ewallet:
        return 'E-Wallet';
    }
  }

  IconData get icon {
    switch (this) {
      case WalletType.cash:
        return Icons.payments_rounded;
      case WalletType.bank:
        return Icons.account_balance_rounded;
      case WalletType.ewallet:
        return Icons.smartphone_rounded;
    }
  }

  static WalletType fromCode(String value) {
    return WalletType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => WalletType.bank,
    );
  }
}

enum WalletCardTheme { yellow, mint, blue, violet, coral }

extension WalletCardThemeX on WalletCardTheme {
  String get code => name;

  List<Color> get gradient {
    switch (this) {
      case WalletCardTheme.yellow:
        return const [Color(0xFFFFC546), Color(0xFFF0A91E)];
      case WalletCardTheme.mint:
        return const [Color(0xFF3DBE8B), Color(0xFF1D9258)];
      case WalletCardTheme.blue:
        return const [Color(0xFF41CAFA), Color(0xFF2D86C9)];
      case WalletCardTheme.violet:
        return const [Color(0xFF8B6FDB), Color(0xFF6B4CC4)];
      case WalletCardTheme.coral:
        return const [Color(0xFFF08A5D), Color(0xFFDC5E48)];
    }
  }

  Color get accentColor => gradient.first;

  Color get glowColor => gradient.last.withValues(alpha: 0.42);

  Color get foregroundColor {
    switch (this) {
      case WalletCardTheme.yellow:
      case WalletCardTheme.mint:
        return const Color(0xFF29222E);
      case WalletCardTheme.blue:
      case WalletCardTheme.violet:
      case WalletCardTheme.coral:
        return Colors.white;
    }
  }

  static WalletCardTheme fromCode(String value) {
    return WalletCardTheme.values.firstWhere(
      (e) => e.name == value,
      orElse: () => WalletCardTheme.yellow,
    );
  }
}

class WalletModel {
  const WalletModel({
    required this.id,
    required this.name,
    required this.type,
    required this.accountSuffix,
    required this.balance,
    required this.theme,
    this.isFrozen = false,
    this.isActive = true,
    this.sortOrder = 0,
    this.isShared = false,
    this.isBalanceKnown = true,
  });

  /// Dompet tanpa nomor akhir. Rules server mewajibkan isinya minimal satu
  /// huruf.
  static const noSuffix = '-';

  static const unfilledLabel = 'Belum diisi';

  /// Penanda "saldo belum diisi" di kolom nomor akhir. Rules yang terpasang di
  /// server menolak kolom baru, sedangkan kolom ini memang belum terpakai
  /// selama saldonya belum diisi.
  static const _unknownBalanceMark = 'saldo-belum-isi';

  final String id;
  final String name;
  final WalletType type;
  final String accountSuffix;
  final double balance;
  final WalletCardTheme theme;
  final bool isFrozen;
  final bool isActive;
  final int sortOrder;

  /// Dompet bersama yang ditampilkan di pilihan dompet. Tidak pernah disimpan
  /// sebagai dompet pribadi.
  final bool isShared;

  /// False kalau pemiliknya belum mengisi saldonya. Ini berbeda dengan saldo
  /// nol yang memang diisi sendiri.
  ///
  /// Selama false, [balance] hanya memuat perubahan dari catatan sejak dompet
  /// dibuat, jadi tidak boleh ditampilkan atau dijumlahkan sebagai saldo.
  final bool isBalanceKnown;

  bool get hasSuffix => accountSuffix != noSuffix;

  /// Saldo siap tampil, termasuk kalau belum diisi.
  String get balanceLabel =>
      isBalanceKnown ? SakuFormatters.rupiah(balance) : unfilledLabel;

  WalletModel copyWith({
    String? id,
    String? name,
    WalletType? type,
    String? accountSuffix,
    double? balance,
    WalletCardTheme? theme,
    bool? isFrozen,
    bool? isActive,
    int? sortOrder,
    bool? isBalanceKnown,
  }) {
    return WalletModel(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      accountSuffix: accountSuffix ?? this.accountSuffix,
      balance: balance ?? this.balance,
      theme: theme ?? this.theme,
      isFrozen: isFrozen ?? this.isFrozen,
      isActive: isActive ?? this.isActive,
      sortOrder: sortOrder ?? this.sortOrder,
      isShared: isShared,
      isBalanceKnown: isBalanceKnown ?? this.isBalanceKnown,
    );
  }

  /// Isi kolom nomor akhir seperti yang disimpan.
  String get storedSuffix =>
      isBalanceKnown ? accountSuffix : _unknownBalanceMark;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'type': type.code,
      'account_suffix': storedSuffix,
      'balance': balance,
      'theme_key': theme.code,
      'is_frozen': isFrozen,
      'is_active': isActive,
      'sort_order': sortOrder,
    };
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'name': name.clip(80),
      'type': type.code,
      'accountSuffix': storedSuffix.clip(16),
      'balance': balance,
      'themeKey': theme.code,
      'isFrozen': isFrozen,
      'isActive': isActive,
      'sortOrder': sortOrder,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  factory WalletModel.fromMap(Map<String, dynamic> map) {
    final suffix =
        (map['accountSuffix'] ?? map['account_suffix']) as String? ?? '0000';
    final isBalanceKnown = suffix != _unknownBalanceMark;
    return WalletModel(
      id: map['id'] as String,
      name: map['name'] as String,
      type: WalletTypeX.fromCode(map['type'] as String? ?? 'bank'),
      accountSuffix: isBalanceKnown ? suffix : noSuffix,
      isBalanceKnown: isBalanceKnown,
      balance: (map['balance'] as num?)?.toDouble() ?? 0,
      theme: WalletCardThemeX.fromCode(
        (map['themeKey'] ?? map['theme_key']) as String? ?? 'yellow',
      ),
      isFrozen: (map['isFrozen'] ?? map['is_frozen']) as bool? ?? false,
      isActive: (map['isActive'] ?? map['is_active']) as bool? ?? true,
      sortOrder: ((map['sortOrder'] ?? map['sort_order']) as num?)?.toInt() ?? 0,
    );
  }

  factory WalletModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return WalletModel.fromMap({...data, 'id': doc.id});
  }
}
