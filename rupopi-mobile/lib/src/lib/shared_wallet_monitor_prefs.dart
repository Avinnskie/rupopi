import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Mode kolaborasi pada dompet bersama untuk fitur `sharedWalletsExpanded`
/// (Pantau Partner opt-in & Pantau Uang Saku Anak untuk orang tua).
enum SharedWalletCollabMode {
  general,
  partner,
  parentChild,
}

extension SharedWalletCollabModeX on SharedWalletCollabMode {
  String get label => switch (this) {
    SharedWalletCollabMode.general => 'Dompet Bersama',
    SharedWalletCollabMode.partner => 'Mode Partner',
    SharedWalletCollabMode.parentChild => 'Uang Saku Anak',
  };

  String get shortDesc => switch (this) {
    SharedWalletCollabMode.general => 'Catat bareng teman, keluarga, atau tim.',
    SharedWalletCollabMode.partner =>
      'Transparansi pengeluaran pasangan (opt-in) dengan batas bulanan.',
    SharedWalletCollabMode.parentChild =>
      'Pantau uang saku anak mingguan dengan peringatan batas otomatis.',
  };

  static SharedWalletCollabMode fromCode(String? code) => switch (code) {
    'partner' => SharedWalletCollabMode.partner,
    'parentChild' => SharedWalletCollabMode.parentChild,
    _ => SharedWalletCollabMode.general,
  };
}

/// Preferensi lokal per dompet bersama untuk mode Partner / Uang Saku Anak.
/// Disimpan lokal di perangkat agar kompatibel 100% tanpa mengubah skema
/// `firestore.rules` `/shared_wallets/{walletId}`.
class SharedWalletMonitorConfig {
  const SharedWalletMonitorConfig({
    this.mode = SharedWalletCollabMode.general,
    this.weeklyAllowanceLimit = 0,
    this.monthlyPartnerLimit = 0,
    this.monitoredMemberName = '',
  });

  final SharedWalletCollabMode mode;
  final double weeklyAllowanceLimit;
  final double monthlyPartnerLimit;
  final String monitoredMemberName;

  SharedWalletMonitorConfig copyWith({
    SharedWalletCollabMode? mode,
    double? weeklyAllowanceLimit,
    double? monthlyPartnerLimit,
    String? monitoredMemberName,
  }) => SharedWalletMonitorConfig(
    mode: mode ?? this.mode,
    weeklyAllowanceLimit: weeklyAllowanceLimit ?? this.weeklyAllowanceLimit,
    monthlyPartnerLimit: monthlyPartnerLimit ?? this.monthlyPartnerLimit,
    monitoredMemberName: monitoredMemberName ?? this.monitoredMemberName,
  );

  Map<String, dynamic> toMap() => {
    'mode': mode.name,
    'weeklyAllowanceLimit': weeklyAllowanceLimit,
    'monthlyPartnerLimit': monthlyPartnerLimit,
    'monitoredMemberName': monitoredMemberName,
  };

  factory SharedWalletMonitorConfig.fromMap(Map<String, dynamic> map) =>
      SharedWalletMonitorConfig(
        mode: SharedWalletCollabModeX.fromCode(map['mode'] as String?),
        weeklyAllowanceLimit:
            (map['weeklyAllowanceLimit'] as num?)?.toDouble() ?? 0,
        monthlyPartnerLimit:
            (map['monthlyPartnerLimit'] as num?)?.toDouble() ?? 0,
        monitoredMemberName: map['monitoredMemberName'] as String? ?? '',
      );
}

class SharedWalletMonitorPrefs {
  SharedWalletMonitorPrefs._();

  static String _key(String walletId) => 'rupopi_shared_monitor_v1_$walletId';

  static Future<SharedWalletMonitorConfig> load(String walletId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key(walletId));
      if (raw == null || raw.isEmpty) return const SharedWalletMonitorConfig();
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return SharedWalletMonitorConfig.fromMap(decoded);
      }
    } catch (_) {}
    return const SharedWalletMonitorConfig();
  }

  static Future<void> save(
    String walletId,
    SharedWalletMonitorConfig config,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key(walletId), jsonEncode(config.toMap()));
    } catch (_) {}
  }
}
