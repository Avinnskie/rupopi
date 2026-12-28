import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'wallet_model.dart';
import 'wallet_preset.dart';

/// Satu dompet yang sedang disiapkan.
class WalletDraft {
  const WalletDraft({
    required this.id,
    required this.preset,
    required this.name,
    this.balance,
  });

  /// ID-nya sudah menjadi ID dompetnya nanti, jadi menyimpan dua kali tidak
  /// menghasilkan dua dompet.
  factory WalletDraft.create(WalletPreset preset, {required String name}) =>
      WalletDraft(id: const Uuid().v4(), preset: preset, name: name);

  final String id;
  final WalletPreset preset;
  final String name;

  /// Null berarti belum diisi. Nol berarti memang kosong.
  final double? balance;

  WalletDraft rename(String name) =>
      WalletDraft(id: id, preset: preset, name: name, balance: balance);

  WalletDraft withBalance(double? balance) =>
      WalletDraft(id: id, preset: preset, name: name, balance: balance);

  WalletModel toWallet() => WalletModel(
    id: id,
    name: name,
    type: preset.type,
    accountSuffix: WalletModel.noSuffix,
    balance: balance ?? 0,
    isBalanceKnown: balance != null,
    theme: preset.theme,
  );

  Map<String, Object?> _toJson() => {
    'id': id,
    'preset': preset.name,
    'name': name,
    'balance': balance,
  };

  static WalletDraft? _fromJson(Object? json) {
    if (json is! Map) return null;
    final preset = WalletPreset.byName(json['preset']);
    final id = json['id'];
    final name = json['name'];
    if (preset == null || id is! String || name is! String) return null;
    return WalletDraft(
      id: id,
      preset: preset,
      name: name,
      balance: (json['balance'] as num?)?.toDouble(),
    );
  }
}

/// Isi pengaturan awal yang belum selesai.
class WalletSetupDraft {
  const WalletSetupDraft({
    required this.startedAt,
    this.wallets = const [],
    this.step = 0,
    this.payday,
    this.goals = const {},
    this.areWalletsSaved = false,
  });

  static const maxWallets = 20;
  static const maxNameLength = 40;

  final DateTime startedAt;
  final List<WalletDraft> wallets;
  final int step;

  /// Tanggal gajian, kosong kalau belum dipilih.
  final int? payday;
  final Set<String> goals;

  /// Dompetnya sudah dibuat, tinggal menyelesaikan langkah terakhir.
  final bool areWalletsSaved;

  bool get isFull => wallets.length >= maxWallets;

  Iterable<WalletDraft> of(WalletPreset preset) =>
      wallets.where((w) => w.preset == preset);

  Iterable<WalletDraft> get filled => wallets.where((w) => w.balance != null);

  double get total => filled.fold(0, (sum, w) => sum + w.balance!);

  WalletSetupDraft copyWith({
    List<WalletDraft>? wallets,
    int? step,
    int? payday,
    Set<String>? goals,
    bool? areWalletsSaved,
  }) => WalletSetupDraft(
    startedAt: startedAt,
    wallets: wallets ?? this.wallets,
    step: step ?? this.step,
    payday: payday ?? this.payday,
    goals: goals ?? this.goals,
    areWalletsSaved: areWalletsSaved ?? this.areWalletsSaved,
  );

  /// Nama bawaan. Rekening kedua dari bank yang sama diberi nomor, supaya
  /// keduanya bisa dibedakan.
  String nameFor(WalletPreset preset, {Iterable<String> taken = const []}) {
    final used = {
      for (final name in [...taken, ...wallets.map((w) => w.name)])
        name.trim().toLowerCase(),
    };
    if (!used.contains(preset.label.toLowerCase())) return preset.label;
    var number = 2;
    while (used.contains('${preset.label} $number'.toLowerCase())) {
      number++;
    }
    return '${preset.label} $number';
  }

  WalletSetupDraft add(WalletDraft wallet) =>
      isFull ? this : copyWith(wallets: [...wallets, wallet]);

  WalletSetupDraft remove(String id) => copyWith(
    wallets: [
      for (final w in wallets)
        if (w.id != id) w,
    ],
  );

  WalletSetupDraft replace(WalletDraft wallet) => copyWith(
    wallets: [for (final w in wallets) w.id == wallet.id ? wallet : w],
  );
}

/// Menyimpan pengaturan yang belum selesai di HP, supaya bisa dilanjutkan
/// setelah aplikasinya ditutup, misalnya saat berpindah ke aplikasi bank.
class WalletSetupStore {
  const WalletSetupStore._(this._key);

  /// Pengaturan awal akun baru.
  WalletSetupStore.onboarding(String uid) : this._('$_prefix$uid');

  /// Menambah beberapa dompet sekaligus dari tab Dompet.
  WalletSetupStore.addMore(String? uid) : this._('${_prefix}tambah_$uid');

  static const _prefix = 'rupopi_wallet_setup_v1_';

  final String _key;

  Future<WalletSetupDraft?> load() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final json = jsonDecode(prefs.getString(_key) ?? 'null');
      if (json is! Map<String, dynamic>) return null;
      return WalletSetupDraft(
        startedAt: DateTime.parse(json['startedAt'] as String),
        wallets: [
          for (final item in json['wallets'] as List)
            ?WalletDraft._fromJson(item),
        ],
        step: json['step'] as int,
        payday: json['payday'] as int?,
        goals: {...(json['goals'] as List).cast<String>()},
        areWalletsSaved: json['saved'] as bool,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> save(WalletSetupDraft draft) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode({
        'startedAt': draft.startedAt.toIso8601String(),
        'wallets': [for (final w in draft.wallets) w._toJson()],
        'step': draft.step,
        'payday': draft.payday,
        'goals': [...draft.goals],
        'saved': draft.areWalletsSaved,
      }),
    );
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }

  /// Saldo yang sudah diketik ikut dihapus saat pemiliknya keluar.
  static Future<void> clearAll(String uid) async {
    await WalletSetupStore.onboarding(uid).clear();
    await WalletSetupStore.addMore(uid).clear();
  }
}
