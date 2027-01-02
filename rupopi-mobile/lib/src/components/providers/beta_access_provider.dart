import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../lib/beta_api_client.dart';
import '../../lib/firebase_config.dart';
import '../../lib/product_analytics.dart';

enum BetaAccessStatus {
  notRequired,
  checking,
  active,
  unapproved,
  suspended,
  revoked,
  deviceMismatch,
  networkError,
}

/// Mengelola verifikasi status closed beta (`/beta_access/{uid}`), penukaran
/// kode undangan sekali pakai, dan pengikatan 1 perangkat aktif.
class BetaAccessProvider extends ChangeNotifier {
  BetaAccessProvider({
    String apiBaseUrl = 'https://www.rupopi.com',
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    bool? requireBetaGate,
  }) : _apiBaseUrl = apiBaseUrl,
       _firestoreOverride = firestore,
       _authOverride = auth,
       _requireBetaGate =
           requireBetaGate ??
           const bool.fromEnvironment(
             'RUPOPI_REQUIRE_BETA_GATE',
             defaultValue: false,
           );

  static const String _installIdKey = 'rupopi_installation_id_v1';
  static const String _offlineGraceKey = 'rupopi_beta_offline_grace_v1';
  static const Duration _offlineGraceTtl = Duration(days: 7);
  static const String _alphabet =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_-';

  final String _apiBaseUrl;
  final FirebaseFirestore? _firestoreOverride;
  final FirebaseAuth? _authOverride;
  final bool _requireBetaGate;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ??
      FirebaseBootstrap.firestoreOrNull ??
      FirebaseFirestore.instance;

  FirebaseAuth get _auth =>
      _authOverride ?? FirebaseBootstrap.authOrNull ?? FirebaseAuth.instance;

  BetaAccessStatus _status = BetaAccessStatus.notRequired;
  String? _checkedUid;
  String? _cohort;
  String? _installationId;
  bool _isBusy = false;
  bool _isOfflineGrace = false;
  String? _errorMessage;

  BetaAccessStatus get status => _status;
  String? get cohort => _cohort;
  String? get installationId => _installationId;
  bool get isBusy => _isBusy;

  /// Benar jika akses dibuka memakai verifikasi offline terakhir yang cocok
  /// dengan klaim sesi saat ini (perlu verifikasi ulang begitu online).
  bool get isOfflineGrace => _isOfflineGrace;
  String? get errorMessage => _errorMessage;
  bool get isAllowed =>
      _status == BetaAccessStatus.notRequired ||
      _status == BetaAccessStatus.active;

  Future<String> ensureInstallationId() async {
    if (_installationId != null && _installationId!.isNotEmpty) {
      return _installationId!;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_installIdKey);
      if (saved != null && saved.length >= 16) {
        _installationId = saved;
        return saved;
      }
      final rng = Random.secure();
      final generated = List<String>.generate(
        28,
        (_) => _alphabet[rng.nextInt(_alphabet.length)],
      ).join();
      await prefs.setString(_installIdKey, generated);
      _installationId = generated;
      return generated;
    } catch (_) {
      final rng = Random();
      _installationId = List<String>.generate(
        28,
        (_) => _alphabet[rng.nextInt(_alphabet.length)],
      ).join();
      return _installationId!;
    }
  }

  /// Menyelaraskan status akses beta dengan akun aktif. Dipanggil saat auth
  /// berubah atau tombol "Cek ulang" ditekan.
  Future<void> syncForUser(
    User? user, {
    required bool isFirebaseReady,
    bool force = false,
  }) async {
    if (!isFirebaseReady || user == null) {
      final changed =
          _status != BetaAccessStatus.notRequired ||
          _checkedUid != null ||
          _isOfflineGrace;
      _status = BetaAccessStatus.notRequired;
      _checkedUid = null;
      _cohort = null;
      _isOfflineGrace = false;
      _errorMessage = null;
      if (changed) notifyListeners();
      return;
    }

    if (!force &&
        _checkedUid == user.uid &&
        _status != BetaAccessStatus.checking &&
        _status != BetaAccessStatus.networkError) {
      return;
    }

    _checkedUid = user.uid;
    _status = BetaAccessStatus.checking;
    _errorMessage = null;
    notifyListeners();

    final deviceId = await ensureInstallationId();
    try {
      final db = _firestore;
      DocumentSnapshot<Map<String, dynamic>>? snap;
      var fromServer = false;
      try {
        snap = await db
            .collection('beta_access')
            .doc(user.uid)
            .get(const GetOptions(source: Source.server))
            .timeout(const Duration(seconds: 6));
        fromServer = true;
      } catch (e) {
        if (e is FirebaseException && e.code == 'permission-denied') {
          // Ketika Rules Closed Beta sudah aktif di server, setiap pengguna
          // login selalu diizinkan membaca /beta_access/{uid} miliknya sendiri
          // (tidak pernah permission-denied). Jika server menolak /beta_access
          // NAMUN mengizinkan baca /users/{uid} secara langsung, berarti server
          // masih menjalankan Rules pra-beta (belum mengaktifkan gerbang beta).
          if (!_requireBetaGate) {
            final serverAllowsLegacyOwner = await _serverAllowsLegacyUserAccess(
              db,
              user.uid,
            );
            if (_checkedUid != user.uid) return;
            if (serverAllowsLegacyOwner) {
              _status = BetaAccessStatus.notRequired;
              _cohort = null;
              _isOfflineGrace = false;
              _errorMessage = null;
              notifyListeners();
              return;
            }
          }
          if (_checkedUid != user.uid) return;
          _status = BetaAccessStatus.networkError;
          _isOfflineGrace = false;
          _errorMessage =
              'Server menolak pemeriksaan status beta. Pastikan sesi masuk masih aktif atau aturan server sudah sesuai.';
          notifyListeners();
          return;
        }
        try {
          snap = await db
              .collection('beta_access')
              .doc(user.uid)
              .get(const GetOptions(source: Source.cache));
        } catch (_) {
          snap = null;
        }
      }

      if (_checkedUid != user.uid) return;
      if (snap == null) {
        final restored = await _tryRestoreOfflineGrace(user, deviceId);
        if (_checkedUid != user.uid) return;
        if (restored) {
          _status = BetaAccessStatus.active;
          _isOfflineGrace = true;
          notifyListeners();
          return;
        }
        _status = BetaAccessStatus.networkError;
        _isOfflineGrace = false;
        _errorMessage =
            'Gagal memeriksa status beta. Pastikan internetmu terhubung lalu coba lagi.';
        notifyListeners();
        return;
      }

      if (!snap.exists || snap.data() == null) {
        _status = BetaAccessStatus.unapproved;
        _cohort = null;
        _isOfflineGrace = false;
        await _clearOfflineGrace();
        notifyListeners();
        return;
      }

      final data = snap.data()!;
      final rawStatus = data['status'] as String? ?? '';
      _cohort = data['cohort'] as String?;
      final boundDevice = data['activeDeviceId'] as String?;

      switch (rawStatus) {
        case 'active':
          final isInternal = data['internalDev'] == true;
          Map<String, dynamic>? claims;
          if (!isInternal) {
            claims = (await user.getIdTokenResult()).claims;
            if (_checkedUid != user.uid) return;
          }
          if (!isInternal &&
              (boundDevice != deviceId ||
                  data['sessionId'] == null ||
                  data['sessionId'] != claims?['sessionId'] ||
                  claims?['activeDeviceId'] != deviceId)) {
            _status = BetaAccessStatus.deviceMismatch;
            _isOfflineGrace = false;
            await _clearOfflineGrace();
          } else {
            _status = BetaAccessStatus.active;
            _isOfflineGrace = !fromServer;
            if (fromServer) {
              await _saveOfflineGrace(
                uid: user.uid,
                cohort: _cohort,
                deviceId: deviceId,
                sessionId: data['sessionId'] as String?,
                internalDev: isInternal,
              );
            }
          }
        case 'suspended':
          _status = BetaAccessStatus.suspended;
          _isOfflineGrace = false;
          await _clearOfflineGrace();
        case 'revoked':
          _status = BetaAccessStatus.revoked;
          _isOfflineGrace = false;
          await _clearOfflineGrace();
        default:
          _status = BetaAccessStatus.unapproved;
          _isOfflineGrace = false;
          await _clearOfflineGrace();
      }
      notifyListeners();
    } catch (_) {
      if (_checkedUid != user.uid) return;
      final restored = await _tryRestoreOfflineGrace(user, deviceId);
      if (_checkedUid != user.uid) return;
      if (restored) {
        _status = BetaAccessStatus.active;
        _isOfflineGrace = true;
      } else {
        _status = BetaAccessStatus.networkError;
        _isOfflineGrace = false;
        _errorMessage =
            'Gagal memeriksa status beta. Pastikan internetmu terhubung lalu coba lagi.';
      }
      notifyListeners();
    }
  }

  /// Mengembalikan `true` hanya jika server mengizinkan pemilik membaca
  /// `/users/{uid}` langsung dari server (menandakan server masih memakai Rules
  /// pra-beta yang belum mengaktifkan gerbang `/beta_access/{uid}`).
  Future<bool> _serverAllowsLegacyUserAccess(
    FirebaseFirestore db,
    String uid,
  ) async {
    try {
      await db
          .collection('users')
          .doc(uid)
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 6));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Memverifikasi ulang status beta di latar jika sesi dibuka dalam mode
  /// offline grace; segera mengunci aplikasi jika server mencabut akses.
  Future<void> revalidateIfOfflineGrace(
    User? user, {
    required bool isFirebaseReady,
  }) async {
    if (!_isOfflineGrace || !isFirebaseReady || user == null) return;
    await syncForUser(user, isFirebaseReady: true, force: true);
  }

  Future<void> _saveOfflineGrace({
    required String uid,
    required String? cohort,
    required String deviceId,
    required String? sessionId,
    required bool internalDev,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _offlineGraceKey,
        jsonEncode({
          'uid': uid,
          'cohort': cohort,
          'deviceId': deviceId,
          'sessionId': sessionId,
          'internalDev': internalDev,
          'verifiedAtMs': DateTime.now().millisecondsSinceEpoch,
        }),
      );
    } catch (_) {}
  }

  Future<void> _clearOfflineGrace() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_offlineGraceKey);
    } catch (_) {}
  }

  Future<bool> _tryRestoreOfflineGrace(User user, String deviceId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_offlineGraceKey);
      if (raw == null || raw.isEmpty) return false;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      if (map['uid'] != user.uid || map['deviceId'] != deviceId) return false;
      final verifiedAtMs = map['verifiedAtMs'] as int? ?? 0;
      final age = DateTime.now().millisecondsSinceEpoch - verifiedAtMs;
      if (age < 0 || age > _offlineGraceTtl.inMilliseconds) return false;
      final isInternal = map['internalDev'] == true;
      if (!isInternal) {
        final claims = (await user.getIdTokenResult()).claims;
        final savedSession = map['sessionId'] as String?;
        if (savedSession == null ||
            savedSession.isEmpty ||
            claims?['sessionId'] != savedSession ||
            claims?['activeDeviceId'] != deviceId) {
          return false;
        }
      }
      _cohort = map['cohort'] as String?;
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Menukarkan kode undangan sekali pakai dari admin melalui API server.
  Future<bool> redeemInviteCode(
    User user,
    String rawCode, {
    bool researchConsent = true,
  }) async {
    final code = rawCode.trim();
    if (code.isEmpty) {
      _errorMessage = 'Masukkan kode undangan terlebih dahulu.';
      notifyListeners();
      return false;
    }

    _isBusy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final idToken = await user.getIdToken(true);
      if (idToken == null || idToken.isEmpty) {
        _errorMessage = 'Sesi akun belum siap. Coba masuk ulang.';
        return false;
      }
      final deviceId = await ensureInstallationId();
      final res = await postBetaApi(
        Uri.parse('$_apiBaseUrl/api/early-access/redeem/'),
        <String, dynamic>{
          'inviteToken': code,
          'idToken': idToken,
          'deviceId': deviceId,
          'researchConsent': researchConsent,
        },
      );
      if (!res.isOk) {
        _errorMessage = res.message;
        return false;
      }
      // Jika server mengembalikan `customToken` segar (karena refresh token
      // lama dicabut atau klaim baru dipasang), tukar langsung menjadi sesi
      // baru agar token langsung membawa klaim `activeDeviceId` terbaru.
      final customToken = res.body['customToken'] as String?;
      if (customToken != null && customToken.isNotEmpty) {
        await _auth.signInWithCustomToken(customToken);
      } else {
        await user.getIdToken(true);
      }
      final refreshedUser = _auth.currentUser ?? user;
      ProductAnalytics.instance.setConsent(researchConsent);
      ProductAnalytics.instance.log(
        ProductEvent.invitationAccepted(
          cohort: (res.body['cohort'] as String?) ?? 'batch-1',
        ),
      );
      ProductAnalytics.instance.log(
        ProductEvent.accountActivated(
          cohort: (res.body['cohort'] as String?) ?? 'batch-1',
        ),
      );
      await syncForUser(refreshedUser, isFirebaseReady: true, force: true);
      return _status == BetaAccessStatus.active;
    } catch (_) {
      _errorMessage =
          'Tidak dapat menghubungi server undangan. Cek koneksimu lalu coba lagi.';
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  /// Memindahkan ikatan perangkat aktif ke perangkat ini secara sah.
  Future<bool> transferActiveDevice(User user) async {
    _isBusy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final idToken = await user.getIdToken(true);
      if (idToken == null || idToken.isEmpty) {
        _errorMessage =
            'Masuk ulang terlebih dahulu sebelum memindahkan perangkat.';
        return false;
      }
      final deviceId = await ensureInstallationId();
      final res = await postBetaApi(
        Uri.parse('$_apiBaseUrl/api/early-access/device/'),
        <String, dynamic>{'idToken': idToken, 'deviceId': deviceId},
      );
      if (!res.isOk) {
        _errorMessage = res.message;
        return false;
      }
      // Server mencabut refresh token lama via `revokeRefreshTokens(uid)` lalu
      // menerbitkan `customToken` khusus untuk perangkat baru ini agar perangkat
      // baru tidak ikut terputus saat menyegarkan sesi.
      final customToken = res.body['customToken'] as String?;
      if (customToken != null && customToken.isNotEmpty) {
        await _auth.signInWithCustomToken(customToken);
      } else {
        await user.getIdToken(true);
      }
      final refreshedUser = _auth.currentUser ?? user;
      await syncForUser(refreshedUser, isFirebaseReady: true, force: true);
      return _status == BetaAccessStatus.active;
    } catch (_) {
      _errorMessage =
          'Gagal memindahkan perangkat. Cek koneksimu lalu coba lagi.';
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  /// Server menghapus akun dan semua data sebelum klien menghapus cache.
  Future<void> deleteAccount(User user, {String? researchId}) async {
    final idToken = await user.getIdToken(true);
    if (idToken == null || idToken.isEmpty) {
      throw StateError('Masuk ulang sebelum menghapus akun.');
    }
    final result = await postBetaApi(
      Uri.parse('$_apiBaseUrl/api/account/delete-self/'),
      <String, dynamic>{
        'idToken': idToken,
        if (researchId != null && researchId.isNotEmpty)
          'researchId': researchId,
      },
    );
    final finance = result.body['finance'];
    if (!result.isOk ||
        finance is! Map ||
        finance['synced'] != true ||
        finance['deletedAuthUser'] != true) {
      throw StateError('Penghapusan akun belum dikonfirmasi server.');
    }
  }

  /// Menghapus ID instalasi perangkat lokal saat akun dihapus permanen.
  Future<void> clearLocalInstallation() async {
    _installationId = null;
    _checkedUid = null;
    _cohort = null;
    _isOfflineGrace = false;
    _status = BetaAccessStatus.notRequired;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_installIdKey);
      await prefs.remove(_offlineGraceKey);
    } catch (_) {}
    notifyListeners();
  }
}
