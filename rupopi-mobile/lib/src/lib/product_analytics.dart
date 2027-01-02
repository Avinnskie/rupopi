import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_platform.dart';
import 'beta_api_client.dart';

/// Tempat pengaturan dompet dimulai.
enum WalletSetupSource { onboarding, addMore }

/// Langkah yang sedang dibuka saat seseorang berhenti atau melewati.
enum WalletSetupStep { selection, balances, preferences }

/// Hasil membaca satu kumpulan screenshot saldo.
enum BalanceScanOutcome { confirmed, corrected, cancelled, unreadable }

/// Metode pencatatan transaksi (hanya enum aman, tanpa isi transaksi).
enum RecordingMethod { manual, receipt, voice, quickWidget, autoNotif }

/// Kategori hasil operasi untuk analitik produk.
enum AnalyticsOutcome { success, failed, cancelled, partial }

/// Kejadian yang boleh dicatat untuk riset produk.
///
/// Konstruktornya tertutup dan hanya menerima jumlah kecil, pilihan enum tetap,
/// serta rentang waktu. Nominal, saldo, nama dompet, deskripsi, email, UID,
/// isi struk, audio/transkripsi, dan PIN tidak memiliki jalan masuk ke sini.
class ProductEvent {
  const ProductEvent._(this.name, this.params);

  // --- Existing wallet setup & balance scan events ---
  ProductEvent.walletSetupStarted(WalletSetupSource source)
    : this._('wallet_setup_started', {'source': source.name});

  ProductEvent.walletSelectionCompleted({required int walletCount})
    : this._('wallet_selection_completed', {'wallet_count': walletCount});

  ProductEvent.walletBalanceSetupCompleted({
    required int walletCount,
    required int filledCount,
  }) : this._('wallet_balance_setup_completed', {
         'wallet_count': walletCount,
         'filled_count': filledCount,
       });

  ProductEvent.walletSetupSkipped(WalletSetupStep step)
    : this._('wallet_setup_skipped', {'step': step.name});

  ProductEvent.walletSetupCompleted({
    required WalletSetupSource source,
    required int walletCount,
    required int filledCount,
    required Duration elapsed,
  }) : this._('wallet_setup_completed', {
         'source': source.name,
         'wallet_count': walletCount,
         'filled_count': filledCount,
         'duration_bucket': bucketOf(elapsed),
       });

  ProductEvent.balanceScanCompleted({
    required BalanceScanOutcome outcome,
    required int imageCount,
    required int readCount,
  }) : this._('balance_scan_completed', {
         'outcome': outcome.name,
         'image_count': imageCount,
         'read_count': readCount,
       });

  // --- Phase 5: Acquisition ---
  ProductEvent.earlyAccessRegistered({required String platform})
    : this._('early_access_registered', {'source': platform});

  ProductEvent.invitationAccepted({required String cohort})
    : this._('invitation_accepted', {'cohort': cohort});

  ProductEvent.accountActivated({required String cohort})
    : this._('account_activated', {'cohort': cohort});

  // --- Phase 5: Activation ---
  ProductEvent.onboardingStarted() : this._('onboarding_started', const {});

  ProductEvent.onboardingCompleted({required Duration elapsed})
    : this._('onboarding_completed', {'duration_bucket': bucketOf(elapsed)});

  ProductEvent.initialWalletSetupCompleted({
    required int walletCount,
    required int filledCount,
  }) : this._('initial_wallet_setup_completed', {
         'wallet_count': walletCount,
         'filled_count': filledCount,
       });

  ProductEvent.firstTransactionCreated({required RecordingMethod method})
    : this._('first_transaction_created', {'method': method.name});

  // --- Phase 5: Core Engagement ---
  ProductEvent.sessionStarted() : this._('session_started', const {});

  ProductEvent.transactionCreated({
    required RecordingMethod method,
    bool isOffline = false,
  }) : this._('transaction_created', {
         'method': method.name,
         'mode': isOffline ? 'offline' : 'online',
       });

  ProductEvent.receiptScanCompleted({
    required AnalyticsOutcome outcome,
    required Duration elapsed,
    bool corrected = false,
  }) : this._('receipt_scan_completed', {
         'outcome': outcome.name,
         'duration_bucket': bucketOf(elapsed),
         'corrected': corrected,
       });

  ProductEvent.voiceRecordingCompleted({
    required AnalyticsOutcome outcome,
    required Duration elapsed,
  }) : this._('voice_recording_completed', {
         'outcome': outcome.name,
         'duration_bucket': bucketOf(elapsed),
       });

  ProductEvent.transactionCreationFailed({
    required RecordingMethod method,
    required String errorCode,
  }) : this._('transaction_creation_failed', {
         'method': method.name,
         'error_code': errorCode,
       });

  // --- Phase 5: Feature Adoption ---
  ProductEvent.budgetCreated() : this._('budget_created', const {});

  ProductEvent.savingGoalCreated() : this._('saving_goal_created', const {});

  ProductEvent.safeToSpendViewed() : this._('safe_to_spend_viewed', const {});

  ProductEvent.purchaseSimulationCompleted({required AnalyticsOutcome outcome})
    : this._('purchase_simulation_completed', {'outcome': outcome.name});

  ProductEvent.sharedWalletCreated() : this._('shared_wallet_created', const {});

  ProductEvent.financialInsightViewed({required String module})
    : this._('financial_insight_viewed', {'module': module});

  ProductEvent.splitBillCreated() : this._('split_bill_created', const {});

  ProductEvent.shareCardShared({required String channel})
    : this._('share_card_shared', {'channel': channel});

  ProductEvent.notificationAutoCaptureSaved()
    : this._('notification_auto_capture_saved', const {});

  ProductEvent.wishlistCreated() : this._('wishlist_created', const {});

  ProductEvent.homeWidgetUsed() : this._('home_widget_used', const {});

  ProductEvent.offlineModeToggled({required bool enabled})
    : this._('offline_mode_toggled', {'mode': enabled ? 'offline' : 'online'});

  // --- Phase 5: Retention & Reliability ---
  ProductEvent.appOpened() : this._('app_opened', const {});

  ProductEvent.syncFailed({required String errorCode})
    : this._('sync_failed', {'error_code': errorCode});

  ProductEvent.featureError({
    required String feature,
    required String errorCode,
  }) : this._('feature_error', {'feature': feature, 'error_code': errorCode});

  ProductEvent.fatalError({required String errorCode})
    : this._('fatal_error', {'error_code': errorCode});

  final String name;
  final Map<String, Object> params;

  /// Rentang, bukan detik yang tepat.
  static String bucketOf(Duration elapsed) => switch (elapsed.inSeconds) {
    < 30 => 'under_30s',
    < 60 => '30s_1m',
    < 120 => '1m_2m',
    < 300 => '2m_5m',
    < 900 => '5m_15m',
    _ => 'over_15m',
  };

  @override
  String toString() => '$name $params';
}

/// Satu-satunya pintu keluar data riset produk Rupopi.
///
/// Menegakkan allowlist properti ketat (menolak nominal, saldo, teks bebas,
/// email, UID, foto/OCR, transkripsi suara, dan rahasia), memakai ID riset
/// pseudonim terpisah dari Firebase UID, dan non-blocking.
class ProductAnalytics {
  ProductAnalytics._();

  static final instance = ProductAnalytics._();

  static const int schemaVersion = 1;
  static const String appVersion = '1.0.0+1';
  static const String _consentKey = 'rupopi_analytics_consent_v1';
  static const String _researchIdKey = 'rupopi_research_id_v1';
  static const String _firstTxLoggedKey = 'rupopi_first_tx_logged_v1';

  static const Set<String> _allowedKeys = {
    'source',
    'wallet_count',
    'filled_count',
    'step',
    'duration_bucket',
    'outcome',
    'image_count',
    'read_count',
    'cohort',
    'method',
    'error_code',
    'feature',
    'mode',
    'corrected',
    'module',
    'channel',
  };

  static final RegExp _safeTokenRe = RegExp(r'^[a-zA-Z0-9_.-]{1,40}$');

  void Function(ProductEvent event)? sink;
  final ValueNotifier<bool> consentListenable = ValueNotifier<bool>(false);
  bool get hasConsent => consentListenable.value;
  set hasConsent(bool value) => consentListenable.value = value;
  String? _researchId;
  bool _firstTxLogged = false;
  Uri? _endpoint;
  final List<Map<String, Object>> _queue = [];
  Timer? _flushTimer;

  String? get researchId => _researchId;

  /// Memisahkan platform native Android/iOS dengan PWA browser/standalone.
  static String detectPlatformTag() {
    if (AppPlatform.isWeb) {
      return switch (AppPlatform.webDevice.kind) {
        WebDeviceKind.ios => 'pwa_ios',
        WebDeviceKind.android => 'pwa_android',
        WebDeviceKind.desktop => 'pwa_desktop',
        _ => 'pwa_other',
      };
    }
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'android_native',
      TargetPlatform.iOS => 'ios_native',
      _ => 'other_native',
    };
  }

  /// Menyaring parameter sehingga hanya kunci allowlist dengan nilai aman
  /// (enum pendek, bool, atau bilangan cacah kecil) yang boleh keluar.
  static Map<String, Object> sanitizeParams(Map<String, Object> raw) {
    final clean = <String, Object>{};
    for (final entry in raw.entries) {
      if (!_allowedKeys.contains(entry.key)) continue;
      final value = entry.value;
      if (value is bool) {
        clean[entry.key] = value;
      } else if (value is int && value >= 0 && value <= 10000) {
        clean[entry.key] = value;
      } else if (value is String && _safeTokenRe.hasMatch(value)) {
        clean[entry.key] = value.toLowerCase();
      }
    }
    return clean;
  }

  /// Memuat preferensi persetujuan & ID pseudonim lokal.
  Future<void> initialize({String? endpointUrl}) async {
    if (endpointUrl != null && endpointUrl.isNotEmpty) {
      _endpoint = Uri.tryParse(endpointUrl);
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      hasConsent = prefs.getBool(_consentKey) ?? false;
      _firstTxLogged = prefs.getBool(_firstTxLoggedKey) ?? false;
      _researchId = prefs.getString(_researchIdKey);
      if (hasConsent && (_researchId == null || _researchId!.isEmpty)) {
        _researchId = _generateResearchId();
        await prefs.setString(_researchIdKey, _researchId!);
      }
    } catch (_) {
      // Tetap aman tanpa crash di lingkungan tanpa prefs.
    }
  }

  Future<void> setConsent(bool enabled) async {
    hasConsent = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_consentKey, enabled);
      if (enabled) {
        _researchId ??= _generateResearchId();
        await prefs.setString(_researchIdKey, _researchId!);
      } else {
        _researchId = null;
        _queue.clear();
        await prefs.remove(_researchIdKey);
      }
    } catch (_) {}
  }

  /// Mencatat `first_transaction_created` tepat sekali per akun/perangkat.
  Future<void> logFirstTransactionIfNeeded(RecordingMethod method) async {
    if (_firstTxLogged) return;
    _firstTxLogged = true;
    log(ProductEvent.firstTransactionCreated(method: method));
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_firstTxLoggedKey, true);
    } catch (_) {}
  }

  /// Membersihkan antrean & ID riset saat keluar akun / hapus akun.
  Future<void> resetSession() async {
    _flushTimer?.cancel();
    _flushTimer = null;
    _queue.clear();
    _researchId = null;
    _firstTxLogged = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_researchIdKey);
      await prefs.remove(_firstTxLoggedKey);
    } catch (_) {}
  }

  /// Membersihkan seluruh jejak analitik lokal termasuk preferensi persetujuan
  /// saat akun dihapus permanen.
  Future<void> clearAllLocalData() async {
    hasConsent = false;
    await resetSession();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_consentKey);
    } catch (_) {}
  }

  /// Memasang handler error global Flutter agar kegagalan fatal tercatat
  /// menggunakan kode tipe error saja (tanpa stack trace atau teks user).
  void installGlobalErrorHandlers() {
    final previousFlutterError = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      log(
        ProductEvent.fatalError(
          errorCode: _safeErrorCode(details.exception),
        ),
      );
      if (previousFlutterError != null) {
        previousFlutterError(details);
      } else if (kDebugMode) {
        FlutterError.presentError(details);
      }
    };

    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      log(ProductEvent.fatalError(errorCode: _safeErrorCode(error)));
      return false;
    };
  }

  static String _safeErrorCode(Object error) {
    final raw = error.runtimeType.toString().replaceAll(
      RegExp(r'[^a-zA-Z0-9_]'),
      '',
    );
    if (raw.isEmpty) return 'unknown_error';
    return raw.length > 36 ? raw.substring(0, 36).toLowerCase() : raw.toLowerCase();
  }

  static String _generateResearchId() {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final rng = Random.secure();
    return 'r_${List<String>.generate(22, (_) => chars[rng.nextInt(chars.length)]).join()}';
  }

  /// Membuat payload bersih siap kirim.
  Map<String, Object> buildEnvelope(ProductEvent event) {
    final cleanParams = sanitizeParams(event.params);
    return <String, Object>{
      'schema_version': schemaVersion,
      'event': event.name,
      'platform': detectPlatformTag(),
      'app_version': appVersion,
      'research_id': _researchId ?? 'anonymous_session',
      'occurred_at': DateTime.now().toUtc().millisecondsSinceEpoch,
      'params': cleanParams,
    };
  }

  void log(ProductEvent event) {
    if (!hasConsent) return;
    final cleanEvent = ProductEvent._(event.name, sanitizeParams(event.params));

    final customSink = sink;
    if (customSink != null) {
      try {
        customSink(cleanEvent);
      } catch (error) {
        if (kDebugMode) {
          debugPrint('${cleanEvent.name} dilewati: ${error.runtimeType}');
        }
      }
      return;
    }

    if (_endpoint == null) return;
    _queue.add(buildEnvelope(cleanEvent));
    if (_queue.length >= 10) {
      unawaited(flush());
    } else {
      _flushTimer ??= Timer(const Duration(seconds: 8), () {
        _flushTimer = null;
        unawaited(flush());
      });
    }
  }

  Future<void> flush() async {
    final target = _endpoint;
    if (!hasConsent || target == null || _queue.isEmpty) return;
    final batch = List<Map<String, Object>>.from(_queue.take(25));
    _queue.removeRange(0, batch.length);
    try {
      await postBetaApi(target, <String, dynamic>{'events': batch});
    } catch (_) {
      // Kegagalan telemetri tidak pernah menghambat operasi keuangan.
    }
  }
}
