import 'package:cloud_firestore/cloud_firestore.dart';

import 'transaction_model.dart';
import 'wallet_model.dart';

/// Seseorang di dalam dompet bersama. Yang sudah keluar tetap disimpan
/// namanya, supaya catatan lamanya masih jelas punya siapa.
class SharedMember {
  const SharedMember({
    required this.id,
    required this.name,
    this.photoUrl,
    this.hasLeft = false,
  });

  final String id;
  final String name;
  final String? photoUrl;
  final bool hasLeft;
}

/// Dompet yang dicatat bareng beberapa orang, masing-masing dari HP-nya.
/// Saldo dan catatannya terpisah dari dompet pribadi.
class SharedWalletModel {
  const SharedWalletModel({
    required this.id,
    required this.name,
    required this.theme,
    required this.balance,
    required this.ownerId,
    required this.memberIds,
    required this.members,
  });

  /// Paling banyak orang dalam satu dompet, sama dengan batas di server.
  static const int maxMembers = 8;

  final String id;
  final String name;
  final WalletCardTheme theme;
  final double balance;
  final String ownerId;

  /// Yang sekarang punya akses, urut dari yang paling dulu masuk.
  final List<String> memberIds;

  /// Semua yang pernah ikut, termasuk yang sudah keluar.
  final Map<String, SharedMember> members;

  bool get isFull => memberIds.length >= maxMembers;

  SharedMember member(String uid) =>
      members[uid] ??
      SharedMember(id: uid, name: 'Mantan anggota', hasLeft: true);

  List<SharedMember> get activeMembers => [
    for (final id in memberIds) member(id),
  ];

  /// Bentuk dompet biasa, untuk pilihan dompet saat mencatat.
  WalletModel toWallet() => WalletModel(
    id: id,
    name: name,
    type: WalletType.cash,
    accountSuffix: 'BERSAMA',
    balance: balance,
    theme: theme,
    isShared: true,
  );

  SharedWalletModel copyWith({
    String? name,
    WalletCardTheme? theme,
    double? balance,
    String? ownerId,
    List<String>? memberIds,
    Map<String, SharedMember>? members,
  }) => SharedWalletModel(
    id: id,
    name: name ?? this.name,
    theme: theme ?? this.theme,
    balance: balance ?? this.balance,
    ownerId: ownerId ?? this.ownerId,
    memberIds: memberIds ?? this.memberIds,
    members: members ?? this.members,
  );

  factory SharedWalletModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final rawMembers = data['members'];
    return SharedWalletModel(
      id: doc.id,
      name: data['name'] as String? ?? 'Dompet Bersama',
      theme: WalletCardThemeX.fromCode(data['themeKey'] as String? ?? 'yellow'),
      balance: (data['balance'] as num?)?.toDouble() ?? 0,
      ownerId: data['ownerId'] as String? ?? '',
      memberIds: [...(data['memberIds'] as List? ?? []).whereType<String>()],
      members: {
        if (rawMembers is Map)
          for (final MapEntry(:key, :value) in rawMembers.entries)
            if (value is Map)
              '$key': SharedMember(
                id: '$key',
                name: value['name'] as String? ?? 'Anggota',
                photoUrl: value['photoUrl'] as String?,
                hasLeft: value['leftAt'] != null,
              ),
      },
    );
  }
}

/// Satu catatan di dompet bersama, beserta siapa yang mencatatnya.
class SharedEntry {
  const SharedEntry({required this.createdBy, required this.transaction});

  /// Penanda tujuan saat uangnya ditarik ke dompet pribadi anggotanya.
  static const String personalWalletId = 'personal';

  final String createdBy;
  final TransactionModel transaction;

  /// Perubahan saldo dompet bersama akibat catatan ini.
  double get balanceDelta => transaction.type == TransactionType.income
      ? transaction.amount
      : -transaction.amount;

  Map<String, dynamic> toFirestore() => {
    ...transaction.toFirestore(),
    'createdBy': createdBy,
    // Teks mentah struk bisa memuat nomor kartu atau telepon, jadi tidak
    // ikut dibagikan ke anggota lain.
    'receiptRawText': null,
  };

  factory SharedEntry.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) => SharedEntry(
    createdBy: doc.data()?['createdBy'] as String? ?? '',
    transaction: TransactionModel.fromFirestore(doc),
  );
}

/// Undangan sekali pakai untuk satu orang.
class SharedInvite {
  const SharedInvite({
    required this.code,
    required this.walletId,
    required this.walletName,
    required this.ownerName,
    required this.expiresAt,
  });

  static const Duration lifetime = Duration(hours: 24);

  final String code;
  final String walletId;
  final String walletName;
  final String ownerName;
  final DateTime expiresAt;

  bool get isExpired => !expiresAt.isAfter(DateTime.now());

  /// "K7QM2XHD" lebih gampang didikte sebagai "K7QM-2XHD".
  String get spaced => '${code.substring(0, 4)}-${code.substring(4)}';
}
