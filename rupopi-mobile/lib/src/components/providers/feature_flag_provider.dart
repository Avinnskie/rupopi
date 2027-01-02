import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/user_profile_model.dart';
import '../../lib/beta_api_client.dart';
import '../../lib/feature_environment.dart';

typedef FeatureFlagsFetcher = Future<BetaApiResponse> Function(Uri url);

/// Pengelola Feature Flag read-only di aplikasi klien (Android/iOS/PWA).
///
/// Seluruh pengaturan flag dikendalikan **khusus oleh Admin di Control Center
/// Web (`www.rupopi.com/admin` → tab Feature Flag)**, lalu dibaca dari
/// endpoint publik read-only `/api/feature-flags/` dan disimpan cache-nya di
/// perangkat agar tetap bekerja saat offline. Tidak ada menu lab/override yang
/// ditampilkan kepada pengguna biasa.
class FeatureFlagProvider extends ChangeNotifier {
  FeatureFlagProvider({
    RupopiFeatureEnvironment? environment,
    Uri? endpointUrl,
    FeatureFlagsFetcher? fetcher,
  }) : _environment = environment ?? RupopiFeatureEnvironment.current,
       _endpointUrl = endpointUrl ?? defaultEndpoint,
       _fetcher = fetcher ?? getBetaApi;

  static final Uri defaultEndpoint = Uri.parse(
    const String.fromEnvironment(
      'RUPOPI_FEATURE_FLAGS_URL',
      defaultValue: 'https://www.rupopi.com/api/feature-flags/',
    ),
  );

  static const _prefsRemoteFlagsKey = 'rupopi_remote_feature_flags_v1';
  static const _prefsRemoteBetaUnlockKey = 'rupopi_remote_beta_unlock_v1';
  static const _prefsRemoteUpdatedAtKey = 'rupopi_remote_flags_updated_at_v1';

  final RupopiFeatureEnvironment _environment;
  final Uri _endpointUrl;
  final FeatureFlagsFetcher _fetcher;

  final Map<RupopiFeature, FeatureFlagMode> _remoteFlags = {};
  bool? _remoteClosedBetaUnlockAll;
  String? _lastUpdatedAt;
  bool _loaded = false;
  bool _refreshing = false;

  bool get isLoaded => _loaded;
  bool get isRefreshing => _refreshing;
  String? get lastUpdatedAt => _lastUpdatedAt;
  RupopiFeatureEnvironment get environment => _environment;

  bool get closedBetaUnlockAll =>
      _remoteClosedBetaUnlockAll ?? _environment.closedBetaUnlockAll;

  Map<RupopiFeature, FeatureFlagMode> get remoteFlags =>
      Map.unmodifiable(_remoteFlags);

  /// Memuat cache konfigurasi terakhir dari perangkat (instan, aman offline).
  Future<void> load() async {
    if (_loaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawMap = prefs.getString(_prefsRemoteFlagsKey);
      if (rawMap != null && rawMap.isNotEmpty) {
        final decoded = jsonDecode(rawMap);
        if (decoded is Map<String, dynamic>) {
          _applyFlagMap(decoded);
        }
      }
      if (prefs.containsKey(_prefsRemoteBetaUnlockKey)) {
        _remoteClosedBetaUnlockAll = prefs.getBool(_prefsRemoteBetaUnlockKey);
      }
      _lastUpdatedAt = prefs.getString(_prefsRemoteUpdatedAtKey);
    } catch (_) {
      // Gunakan konfigurasi bawaan build jika cache belum tersedia.
    }
    _loaded = true;
    notifyListeners();
  }

  /// Menyinkronkan konfigurasi terbaru dari Admin Control Center
  /// (`/api/feature-flags/`) tanpa memblokir startup aplikasi.
  Future<bool> refreshFromServer() async {
    if (_refreshing) return false;
    _refreshing = true;
    try {
      final res = await _fetcher(_endpointUrl);
      if (!res.isOk) return false;
      return await applyRemotePayload(res.body);
    } catch (_) {
      return false;
    } finally {
      _refreshing = false;
    }
  }

  /// Menerapkan payload JSON dari `/api/feature-flags/` dan menyimpannya
  /// sebagai cache offline lokal.
  Future<bool> applyRemotePayload(Map<String, dynamic> payload) async {
    final unlock = payload['closedBetaUnlockAll'];
    final rawFlags = payload['flags'];
    if (unlock is! bool || rawFlags is! Map) return false;

    _remoteClosedBetaUnlockAll = unlock;
    _remoteFlags.clear();
    _applyFlagMap(rawFlags.map((k, v) => MapEntry('$k', v)));
    _lastUpdatedAt = payload['updatedAt'] as String?;
    _loaded = true;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefsRemoteBetaUnlockKey, unlock);
      await prefs.setString(
        _prefsRemoteFlagsKey,
        jsonEncode({
          for (final entry in _remoteFlags.entries)
            entry.key.name: entry.value.code,
        }),
      );
      if (_lastUpdatedAt != null) {
        await prefs.setString(_prefsRemoteUpdatedAtKey, _lastUpdatedAt!);
      } else {
        await prefs.remove(_prefsRemoteUpdatedAtKey);
      }
    } catch (_) {}
    return true;
  }

  RupopiFeatureAccess access(
    RupopiFeature feature, {
    required SubscriptionTier accountTier,
  }) => _environment.evaluate(
    feature,
    tier: accountTier,
    overrides: _remoteFlags,
    closedBetaUnlockAllOverride: _remoteClosedBetaUnlockAll,
  );

  bool isAllowed(
    RupopiFeature feature, {
    required SubscriptionTier accountTier,
  }) => access(feature, accountTier: accountTier).isAllowed;

  bool isVisible(
    RupopiFeature feature, {
    required SubscriptionTier accountTier,
  }) => access(feature, accountTier: accountTier).isEnvironmentEnabled;

  void _applyFlagMap(Map<String, dynamic> decoded) {
    for (final entry in decoded.entries) {
      final feature = _featureFromName(entry.key);
      final mode = FeatureFlagModeX.fromCode(entry.value as String?);
      if (feature != null && mode != null) {
        _remoteFlags[feature] = mode;
      }
    }
  }

  static RupopiFeature? _featureFromName(String name) {
    for (final feature in RupopiFeature.values) {
      if (feature.name == name) return feature;
    }
    return null;
  }
}
