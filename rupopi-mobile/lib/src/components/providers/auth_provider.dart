import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sakuflow/firebase_options.dart';
import 'package:sakuflow/src/data/account_cleaner.dart';
import 'package:sakuflow/src/data/user_profile_model.dart';
import 'package:sakuflow/src/lib/auth_validators.dart';
import 'package:sakuflow/src/lib/browser_page.dart';
import 'package:sakuflow/src/lib/firebase_config.dart';
import 'package:sakuflow/src/lib/product_analytics.dart';
import 'package:sakuflow/src/lib/rupopi_avatar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

/// Production SaaS authentication & account provider for Rupopi.
/// Handles Google Sign-In, Email/Password Auth, Password Reset, Email
/// Verification, Profile Management, Password Change, Google Account Linking,
/// First-Time Onboarding, Guest Demo Mode, and Permanent Account Deletion.
class AuthProvider extends ChangeNotifier {
  AuthProvider() {
    _bindFirebaseAuth();
    _loadLocalUsageGoals();
    _loadLocalAvatar();
    _loadGuestProfile();
  }

  static const guestName = 'Tamu Rupopi';

  static const _localGoalsPrefKey = 'rupopi_local_usage_goals_v1';
  static const _localGoalNotePrefKey = 'rupopi_local_custom_goal_note_v1';
  static const _localAvatarPrefPrefix = 'rupopi_local_avatar_path_v1_';

  /// Berakhiran `_guest` supaya ikut terhapus bersama data mode tamu.
  static const _guestProfilePrefKey = 'rupopi_profile_v1_guest';

  StreamSubscription<User?>? _authSub;
  User? _user;
  UserProfileModel? _profile;
  UserProfileModel? _guestProfile;
  bool _guestHasPayday = false;
  List<String> _localUsageGoals = const [];
  String? _localCustomGoalNote;
  String? _localAvatarPath;
  bool _hasChosenGuestMode = false;
  bool _isInitializing = true;
  bool _isLoading = false;
  bool _googleInitialized = false;
  String? _errorMessage;
  String? _infoMessage;

  bool get isFirebaseReady => FirebaseBootstrap.isInitialized;
  User? get user => _user;
  UserProfileModel? get profile => _user == null ? _guestProfile : _profile;

  /// Tanggal gajian dari profil, kosong kalau tamu belum mengaturnya.
  int? get allowanceCycleDay {
    if (_user == null && !_guestHasPayday) return null;
    return profile?.allowanceCycleDay;
  }

  bool get isSignedInCloud => _user != null;
  bool get isGuestDemo => _user == null;
  bool get hasChosenGuestMode => _hasChosenGuestMode;
  bool get isInitializing => _isInitializing;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String? get infoMessage => _infoMessage;

  /// When Firebase is live, show the branded Auth screen until the user either
  /// signs in or explicitly taps "Coba Mode Tamu". In test/offline environments
  /// where Firebase is not initialized, drop straight into demo mode.
  bool get shouldShowAuthGate =>
      isFirebaseReady && !isSignedInCloud && !_hasChosenGuestMode;

  /// Show lightweight 1-step SaaS onboarding only for newly signed-up cloud
  /// accounts that haven't completed onboarding yet.
  bool get needsOnboarding =>
      isSignedInCloud && _profile != null && !_profile!.onboardingCompleted;

  bool get isEmailVerified => _user?.emailVerified ?? false;

  bool get hasPasswordProvider =>
      _user?.providerData.any((p) => p.providerId == 'password') ?? false;

  bool get hasGoogleProvider =>
      _user?.providerData.any((p) => p.providerId == 'google.com') ?? false;

  bool get hasAppleProvider =>
      _user?.providerData.any((p) => p.providerId == 'apple.com') ?? false;

  SubscriptionTier get planTier => _profile?.planTier ?? SubscriptionTier.free;

  /// Foto dari HP, atau karakter Rupopi yang berawalan `asset:`.
  String? get localAvatarPath => _localAvatarPath;

  String? get remotePhotoUrl => _profile?.photoUrl ?? _user?.photoURL;

  bool get hasCustomProfilePhoto =>
      (_localAvatarPath != null && _localAvatarPath!.isNotEmpty);

  String get _avatarScopeKey =>
      '$_localAvatarPrefPrefix${_user?.uid ?? 'guest'}';

  Future<void> _loadLocalAvatar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedPath = prefs.getString(_avatarScopeKey);
      if (savedPath != null && savedPath.isNotEmpty) {
        final path = await _locateAvatar(savedPath);
        _localAvatarPath = path;
        if (path == null) {
          await prefs.remove(_avatarScopeKey);
        } else if (path != savedPath) {
          await prefs.setString(_avatarScopeKey, path);
        }
      } else {
        _localAvatarPath = null;
      }
      notifyListeners();
    } catch (_) {
      // Non-fatal if local preferences are unavailable
    }
  }

  /// iPhone memindahkan folder aplikasi setiap kali aplikasinya diperbarui,
  /// jadi alamat lama tidak berlaku walau fotonya masih ada.
  Future<String?> _locateAvatar(String savedPath) async {
    if (kIsWeb || RupopiAvatar.isCharacter(savedPath)) return savedPath;
    if (File(savedPath).existsSync()) return savedPath;
    final documents = await getApplicationDocumentsDirectory();
    final moved = RupopiAvatar.photoIn(documents.path, savedPath);
    return File(moved).existsSync() ? moved : null;
  }

  /// Memakai salah satu karakter Rupopi sebagai foto profil.
  Future<bool> useCharacterAvatar(String path) async {
    if (!RupopiAvatar.isCharacter(path)) return false;
    await _deleteAvatarFile();
    _localAvatarPath = path;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_avatarScopeKey, path);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _deleteAvatarFile() async {
    final path = _localAvatarPath;
    if (kIsWeb || path == null || path.isEmpty) return;
    if (RupopiAvatar.isCharacter(path)) return;
    try {
      final file = File(path);
      if (file.existsSync()) await file.delete();
    } catch (_) {
      // Berkas lama yang tertinggal tidak mengganggu.
    }
  }

  /// Copies the chosen profile image into app-owned documents storage keyed to
  /// the current user so it persists reliably across app restarts and isolates
  /// photos across accounts.
  Future<bool> updateProfilePhoto(String sourcePath) async {
    final trimmed = sourcePath.trim();
    if (trimmed.isEmpty) return false;
    try {
      var persistedPath = trimmed;
      if (!kIsWeb) {
        final sourceFile = File(trimmed);
        if (!sourceFile.existsSync()) return false;
        final docsDir = await getApplicationDocumentsDirectory();
        final avatarDir = Directory('${docsDir.path}/rupopi_avatars');
        if (!avatarDir.existsSync()) {
          await avatarDir.create(recursive: true);
        }
        final scope = _user?.uid ?? 'guest';
        final stamp = DateTime.now().millisecondsSinceEpoch;
        final destFile = File('${avatarDir.path}/avatar_${scope}_$stamp.jpg');
        await sourceFile.copy(destFile.path);
        persistedPath = destFile.path;

        await _deleteAvatarFile();
      }

      _localAvatarPath = persistedPath;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_avatarScopeKey, persistedPath);
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> removeProfilePhoto() async {
    await _deleteAvatarFile();
    _localAvatarPath = null;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_avatarScopeKey);
    } catch (_) {
      // Non-fatal if local preferences are unavailable
    }
  }

  List<String> get usageGoals {
    final cloudGoals = _profile?.usageGoals;
    if (cloudGoals != null && cloudGoals.isNotEmpty) {
      return List.unmodifiable(cloudGoals);
    }
    return List.unmodifiable(_localUsageGoals);
  }

  String? get customGoalNote {
    final cloudNote = _profile?.customGoalNote;
    if (cloudNote != null && cloudNote.trim().isNotEmpty) {
      return cloudNote;
    }
    return _localCustomGoalNote;
  }

  Future<void> _loadLocalUsageGoals() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedGoals = prefs.getStringList(_localGoalsPrefKey) ?? const [];
      final savedNote = prefs.getString(_localGoalNotePrefKey);
      _localUsageGoals = List.unmodifiable(savedGoals);
      _localCustomGoalNote = savedNote != null && savedNote.trim().isNotEmpty
          ? savedNote
          : null;
      notifyListeners();
    } catch (_) {
      // Non-fatal if SharedPreferences unavailable
    }
  }

  Future<void> _saveLocalUsageGoals(
    List<String> goals,
    String? customNote,
  ) async {
    _localUsageGoals = List.unmodifiable(goals);
    _localCustomGoalNote = customNote != null && customNote.trim().isNotEmpty
        ? customNote.trim()
        : null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_localGoalsPrefKey, _localUsageGoals);
      if (_localCustomGoalNote != null) {
        await prefs.setString(_localGoalNotePrefKey, _localCustomGoalNote!);
      } else {
        await prefs.remove(_localGoalNotePrefKey);
      }
    } catch (_) {
      // Non-fatal
    }
  }

  Future<void> _loadGuestProfile() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_guestProfilePrefKey);
      if (raw == null) return;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      _guestHasPayday = map['cycleDay'] != null;
      _guestProfile = UserProfileModel(
        uid: 'guest',
        fullName: map['name'] as String? ?? '',
        monthlyIncomeTarget: (map['target'] as num?)?.toDouble() ?? 0,
        allowanceCycleDay: ((map['cycleDay'] as num?)?.toInt() ?? 1).clamp(
          1,
          31,
        ),
      );
      notifyListeners();
    } catch (_) {
      // Non-fatal if local preferences are unavailable
    }
  }

  /// Mode tamu tetap punya nama, target, dan tanggal gajian di HP ini.
  Future<void> _saveGuestProfile({
    String? fullName,
    double? monthlyIncomeTarget,
    int? allowanceCycleDay,
  }) async {
    final name = fullName?.trim();
    if (allowanceCycleDay != null) _guestHasPayday = true;
    _guestProfile =
        (_guestProfile ?? const UserProfileModel(uid: 'guest', fullName: ''))
            .copyWith(
              fullName: name == guestName ? null : name,
              monthlyIncomeTarget: monthlyIncomeTarget,
              allowanceCycleDay: allowanceCycleDay?.clamp(1, 31),
            );
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _guestProfilePrefKey,
        jsonEncode({
          'name': _guestProfile!.fullName,
          'target': _guestProfile!.monthlyIncomeTarget,
          if (_guestHasPayday) 'cycleDay': _guestProfile!.allowanceCycleDay,
        }),
      );
    } catch (_) {
      // Tetap berlaku selama aplikasi terbuka.
    }
  }

  /// Nama yang benar-benar diisi, kosong kalau tamu belum memperkenalkan diri.
  String get chosenName {
    final name = displayName;
    return name == guestName ? '' : name;
  }

  String get displayName {
    if (_profile != null && _profile!.fullName.trim().isNotEmpty) {
      return _profile!.fullName.trim();
    }
    if (_user != null) {
      final name = _user!.displayName;
      if (name != null && name.trim().isNotEmpty) return name.trim();
      final email = _user!.email;
      if (email != null && email.contains('@')) return email.split('@').first;
    }
    final guest = _guestProfile?.fullName.trim() ?? '';
    return guest.isEmpty ? guestName : guest;
  }

  /// False kalau yang tampil hanya potongan alamat email, misalnya akun yang
  /// masuk tanpa membagikan namanya.
  bool get hasOwnName =>
      AuthValidators.validateName(displayName) == null &&
      displayName != _user?.email?.split('@').first;

  String get emailLabel =>
      _user?.email ?? _profile?.email ?? 'Belum masuk akun';

  String get syncStatusLabel {
    if (isSignedInCloud) return 'Data tersimpan otomatis';
    return 'Tersimpan di perangkat ini';
  }

  void _bindFirebaseAuth() {
    final auth = FirebaseBootstrap.authOrNull;
    if (auth == null) {
      _isInitializing = false;
      return;
    }

    _user = auth.currentUser;
    if (_user != null) {
      _hasChosenGuestMode = false;
      _loadOrCreateUserProfile(_user!, isLoginEvent: false).whenComplete(() {
        _isInitializing = false;
        notifyListeners();
      });
    } else {
      _isInitializing = false;
      if (kIsWeb) unawaited(_reportFailedRedirect(auth));
    }

    _authSub = auth.authStateChanges().listen((user) async {
      // Saat masuk atau daftar, profilnya disiapkan oleh fungsi itu sendiri.
      // Hanya di sana nama yang diketik, atau yang diberikan Apple, diketahui.
      if (user != null && _isLoading) return;
      final prevUid = _user?.uid;
      _user = user;
      if (user == null) {
        _profile = null;
        await _loadLocalAvatar();
        notifyListeners();
        return;
      }
      _hasChosenGuestMode = false;
      if (prevUid != user.uid || _profile == null) {
        await _loadOrCreateUserProfile(user, isLoginEvent: false);
        await _loadLocalAvatar();
      }
      notifyListeners();
    });
  }

  Future<void> _ensureGoogleInitialized() async {
    if (_googleInitialized || kIsWeb) return;
    await GoogleSignIn.instance.initialize(
      clientId: defaultTargetPlatform == TargetPlatform.iOS
          ? DefaultFirebaseOptions.iosGoogleClientId
          : null,
      serverClientId: DefaultFirebaseOptions.googleServerClientId,
    );
    _googleInitialized = true;
  }

  /// Tanpa sinyal, Firestore menyimpan profilnya di HP dan mengirimnya sendiri
  /// nanti, jadi layar cukup menunggu sebentar.
  static Future<void> _saveProfile(
    DocumentReference<Map<String, dynamic>> doc,
    Map<String, dynamic> data,
  ) => doc
      .set(data, SetOptions(merge: true))
      .timeout(const Duration(seconds: 4), onTimeout: () {});

  /// Pembersihan akun sebelumnya. Firestore berhenti sebentar selama itu, jadi
  /// akun berikutnya menunggu sampai selesai.
  Future<void>? _cleaning;

  Future<void> _loadOrCreateUserProfile(
    User user, {
    String? fallbackName,
    String? authProviderOverride,
    bool isLoginEvent = true,
  }) async {
    final db = FirebaseBootstrap.firestoreOrNull;
    if (db == null) return;
    await _cleaning;

    final docRef = db.collection('users').doc(user.uid);
    final resolvedProvider =
        authProviderOverride ??
        (user.providerData.any((p) => p.providerId == 'apple.com')
            ? 'apple'
            : user.providerData.any((p) => p.providerId == 'google.com')
            ? 'google'
            : 'password');
    final resolvedName = (user.displayName?.trim().isNotEmpty == true)
        ? user.displayName!.trim()
        : (fallbackName?.trim().isNotEmpty == true)
        ? fallbackName!.trim()
        : (_guestProfile?.fullName.trim().isNotEmpty == true)
        ? _guestProfile!.fullName.trim()
        : (user.email?.split('@').first ?? 'Pengguna Rupopi');

    try {
      final snap = await docRef.get();
      if (snap.exists) {
        final existing = UserProfileModel.fromFirestore(snap);
        // Existing legacy users who already used the app before onboarding was
        // introduced won't be interrupted if they already have wallets/data.
        var onboardingDone = existing.onboardingCompleted;
        if (!onboardingDone &&
            !(snap.data()?.containsKey('onboardingCompleted') ?? false)) {
          final existingWallets = await docRef
              .collection('wallets')
              .limit(1)
              .get();
          if (existingWallets.docs.isNotEmpty) {
            onboardingDone = true;
          }
        }

        final refreshed = existing.copyWith(
          email: user.email ?? existing.email,
          photoUrl: user.photoURL ?? existing.photoUrl,
          authProvider: resolvedProvider,
          onboardingCompleted: onboardingDone,
        );
        _profile = refreshed;
        if (isLoginEvent || onboardingDone != existing.onboardingCompleted) {
          await _saveProfile(
            docRef,
            refreshed.toFirestoreUpdate(includeLastLogin: isLoginEvent),
          );
        }
      } else {
        final created = UserProfileModel(
          uid: user.uid,
          fullName: resolvedName,
          email: user.email,
          photoUrl: user.photoURL,
          currency: 'IDR',
          // Yang sudah diisi di mode tamu tidak perlu diketik ulang.
          monthlyIncomeTarget: _guestProfile?.monthlyIncomeTarget ?? 0,
          allowanceCycleDay: _guestProfile?.allowanceCycleDay ?? 1,
          authProvider: resolvedProvider,
          planTier: SubscriptionTier.free,
          onboardingCompleted: false,
          createdAt: DateTime.now(),
          lastLoginAt: DateTime.now(),
        );
        _profile = created;
        await _saveProfile(docRef, created.toFirestoreCreate());
      }
    } catch (_) {
      // Fallback in-memory profile if offline during startup
      _profile ??= UserProfileModel(
        uid: user.uid,
        fullName: resolvedName,
        email: user.email,
        photoUrl: user.photoURL,
        authProvider: resolvedProvider,
        onboardingCompleted: true,
      );
    }
    if (isLoginEvent) await _loadLocalAvatar();
    notifyListeners();
  }

  /// Aplikasi yang dipasang di layar utama iPhone tidak bisa diandalkan
  /// menerima jawaban dari jendela Google, jadi Google dibuka di halaman yang
  /// sama. Itu hanya berhasil kalau Rupopi dibuka dari alamat login Google-nya,
  /// karena Safari memisahkan simpanan tiap alamat.
  bool get _googleOpensInPlace =>
      isInstalledWebApp && DefaultFirebaseOptions.isAuthHost(Uri.base.host);

  /// Masuk lewat halaman Google yang gagal baru diketahui setelah kembali.
  Future<void> _reportFailedRedirect(FirebaseAuth auth) async {
    try {
      await auth.getRedirectResult();
    } on FirebaseAuthException catch (e) {
      _errorMessage = AuthValidators.mapFirebaseAuthError(
        e.code,
        fallback: e.message,
      );
      notifyListeners();
    } catch (_) {
      // Tidak ada yang sedang ditunggu.
    }
  }

  Future<bool> signInWithGoogle() async {
    final auth = FirebaseBootstrap.authOrNull;
    if (auth == null) {
      _errorMessage =
          'Firebase belum aktif di lingkungan ini. Gunakan Mode Tamu terlebih dahulu.';
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    try {
      UserCredential credential;
      if (kIsWeb) {
        final google = GoogleAuthProvider()
          ..setCustomParameters({'prompt': 'select_account'});
        if (_googleOpensInPlace) {
          // Halamannya berpindah ke Google. Setelah kembali, akunnya sudah
          // masuk sejak aplikasi dibuka lagi.
          await auth.signInWithRedirect(google);
          return false;
        }
        credential = await auth.signInWithPopup(google);
      } else {
        await _ensureGoogleInitialized();
        final googleUser = await GoogleSignIn.instance.authenticate();
        final googleAuth = googleUser.authentication;
        final oauthCredential = GoogleAuthProvider.credential(
          idToken: googleAuth.idToken,
        );
        credential = await auth.signInWithCredential(oauthCredential);
      }

      _user = credential.user;
      if (_user != null) {
        await _loadOrCreateUserProfile(
          _user!,
          authProviderOverride: 'google',
          isLoginEvent: true,
        );
      }
      _hasChosenGuestMode = false;
      return _user != null;
    } on FirebaseAuthException catch (e) {
      _errorMessage = AuthValidators.mapFirebaseAuthError(
        e.code,
        fallback: e.message,
      );
      return false;
    } catch (e) {
      final msg = e.toString().toLowerCase();
      if (msg.contains('cancel')) {
        _errorMessage = null;
      } else {
        _errorMessage =
            'Login Google gagal. Pastikan koneksi stabil lalu coba lagi.';
      }
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  String _generateNonce([int length = 32]) {
    const charset =
        '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final random = Random.secure();
    return List.generate(
      length,
      (_) => charset[random.nextInt(charset.length)],
    ).join();
  }

  /// Native Sign in with Apple backed by Firebase Auth (required on iOS
  /// alongside Google Sign-In per App Store Review Guideline 4.8).
  Future<(OAuthCredential, AuthorizationCredentialAppleID)> _askApple() async {
    final rawNonce = _generateNonce();
    final answer = await SignInWithApple.getAppleIDCredential(
      scopes: [
        AppleIDAuthorizationScopes.email,
        AppleIDAuthorizationScopes.fullName,
      ],
      nonce: sha256.convert(utf8.encode(rawNonce)).toString(),
    );
    final credential = OAuthProvider('apple.com').credential(
      idToken: answer.identityToken,
      accessToken: answer.authorizationCode,
      rawNonce: rawNonce,
    );
    return (credential, answer);
  }

  Future<bool> signInWithApple() async {
    final auth = FirebaseBootstrap.authOrNull;
    if (auth == null) {
      _errorMessage =
          'Firebase belum aktif di lingkungan ini. Gunakan Mode Tamu terlebih dahulu.';
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    try {
      final (oauthCredential, appleCredential) = await _askApple();
      final credential = await auth.signInWithCredential(oauthCredential);
      _user = credential.user;

      final given = appleCredential.givenName?.trim() ?? '';
      final family = appleCredential.familyName?.trim() ?? '';
      final appleFullName = [
        given,
        family,
      ].where((p) => p.isNotEmpty).join(' ').trim();

      if (_user != null) {
        if (appleFullName.isNotEmpty &&
            (_user!.displayName?.trim().isEmpty ?? true)) {
          try {
            await _user!.updateDisplayName(appleFullName);
          } catch (_) {}
        }
        await _loadOrCreateUserProfile(
          _user!,
          fallbackName: appleFullName.isEmpty ? null : appleFullName,
          authProviderOverride: 'apple',
          isLoginEvent: true,
        );
      }
      _hasChosenGuestMode = false;
      return _user != null;
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) {
        _errorMessage = null;
      } else {
        _errorMessage =
            'Login Apple belum tersedia. Pastikan Sign in with Apple sudah aktif di Xcode & Firebase.';
      }
      return false;
    } on FirebaseAuthException catch (e) {
      _errorMessage = AuthValidators.mapFirebaseAuthError(
        e.code,
        fallback: e.message,
      );
      return false;
    } catch (_) {
      _errorMessage =
          'Login Apple gagal. Pastikan koneksi stabil lalu coba lagi.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final emailErr = AuthValidators.validateEmail(email);
    final passErr = AuthValidators.validateLoginPassword(password);
    if (emailErr != null || passErr != null) {
      _errorMessage = emailErr ?? passErr;
      notifyListeners();
      return false;
    }

    final auth = FirebaseBootstrap.authOrNull;
    if (auth == null) {
      _errorMessage =
          'Firebase belum aktif di lingkungan ini. Gunakan Mode Tamu terlebih dahulu.';
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    try {
      final res = await auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      _user = res.user;
      if (_user != null) {
        await _loadOrCreateUserProfile(
          _user!,
          authProviderOverride: 'password',
          isLoginEvent: true,
        );
      }
      _hasChosenGuestMode = false;
      return true;
    } on FirebaseAuthException catch (e) {
      _errorMessage = AuthValidators.mapFirebaseAuthError(
        e.code,
        fallback: e.message,
      );
      return false;
    } catch (_) {
      _errorMessage = 'Gagal masuk. Periksa koneksi internetmu lalu coba lagi.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> signUpWithEmail({
    required String fullName,
    required String email,
    required String password,
    String? confirmPassword,
  }) async {
    final nameErr = AuthValidators.validateName(fullName);
    final emailErr = AuthValidators.validateEmail(email);
    final passErr = AuthValidators.validateSignUpPassword(password);
    final confirmErr = confirmPassword != null
        ? AuthValidators.validateConfirmPassword(password, confirmPassword)
        : null;
    if (nameErr != null ||
        emailErr != null ||
        passErr != null ||
        confirmErr != null) {
      _errorMessage = nameErr ?? emailErr ?? passErr ?? confirmErr;
      notifyListeners();
      return false;
    }

    final auth = FirebaseBootstrap.authOrNull;
    if (auth == null) {
      _errorMessage =
          'Firebase belum aktif di lingkungan ini. Gunakan Mode Tamu terlebih dahulu.';
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    try {
      final res = await auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      _user = res.user;
      if (_user != null) {
        try {
          await _user!.updateDisplayName(fullName.trim());
        } catch (_) {
          // Akunnya sudah jadi, dan namanya tetap masuk ke profil di bawah.
        }
        await _loadOrCreateUserProfile(
          _user!,
          fallbackName: fullName.trim(),
          authProviderOverride: 'password',
          isLoginEvent: true,
        );
        // Send verification email right after sign-up (non-blocking)
        try {
          await _user!.sendEmailVerification();
        } catch (_) {}
      }
      _hasChosenGuestMode = false;
      return true;
    } on FirebaseAuthException catch (e) {
      _errorMessage = AuthValidators.mapFirebaseAuthError(
        e.code,
        fallback: e.message,
      );
      return false;
    } catch (_) {
      _errorMessage =
          'Gagal mendaftar. Periksa koneksi internetmu lalu coba lagi.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> sendPasswordResetEmail(String email) async {
    final emailErr = AuthValidators.validateEmail(email);
    if (emailErr != null) {
      _errorMessage = emailErr;
      notifyListeners();
      return false;
    }

    final auth = FirebaseBootstrap.authOrNull;
    if (auth == null) {
      _errorMessage = 'Firebase belum aktif di lingkungan ini.';
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    try {
      await auth.sendPasswordResetEmail(email: email.trim());
      _infoMessage =
          'Tautan reset kata sandi telah dikirim ke ${email.trim()}. Periksa kotak masuk atau folder spam Anda.';
      return true;
    } on FirebaseAuthException catch (e) {
      _errorMessage = AuthValidators.mapFirebaseAuthError(
        e.code,
        fallback: e.message,
      );
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> sendEmailVerification() async {
    final current = _user;
    if (current == null) return false;
    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    try {
      await current.sendEmailVerification();
      _infoMessage =
          'Email verifikasi dikirim ke ${current.email ?? 'emailmu'}.';
      return true;
    } on FirebaseAuthException catch (e) {
      _errorMessage = AuthValidators.mapFirebaseAuthError(
        e.code,
        fallback: e.message,
      );
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> refreshEmailVerificationStatus() async {
    final auth = FirebaseBootstrap.authOrNull;
    if (auth?.currentUser == null) return false;
    _isLoading = true;
    notifyListeners();
    try {
      await auth!.currentUser!.reload();
      _user = auth.currentUser;
      return _user?.emailVerified ?? false;
    } catch (_) {
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> updateProfile({
    String? fullName,
    double? monthlyIncomeTarget,
    int? allowanceCycleDay,
    bool? onboardingCompleted,
    List<String>? usageGoals,
    String? customGoalNote,
    bool clearCustomGoalNote = false,
  }) async {
    final user = _user;
    final db = FirebaseBootstrap.firestoreOrNull;

    if (usageGoals != null || customGoalNote != null || clearCustomGoalNote) {
      final resolvedGoals = usageGoals ?? this.usageGoals;
      final resolvedNote = clearCustomGoalNote
          ? null
          : (customGoalNote ?? this.customGoalNote);
      await _saveLocalUsageGoals(resolvedGoals, resolvedNote);
    }

    if (fullName != null) {
      final err = AuthValidators.validateName(fullName);
      if (err != null) {
        _errorMessage = err;
        notifyListeners();
        return false;
      }
    }

    if (user == null) {
      await _saveGuestProfile(
        fullName: fullName,
        monthlyIncomeTarget: monthlyIncomeTarget,
        allowanceCycleDay: allowanceCycleDay,
      );
      return true;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final cleanName = fullName?.trim();
      if (cleanName != null && cleanName.isNotEmpty) {
        try {
          await user.updateDisplayName(cleanName);
        } catch (_) {
          // Non-fatal: keep proceeding so Firestore profile & onboarding save.
        }
      }

      final base =
          _profile ??
          UserProfileModel(
            uid: user.uid,
            fullName: displayName,
            email: user.email,
            photoUrl: user.photoURL,
          );

      final updated = base.copyWith(
        fullName: cleanName ?? base.fullName,
        monthlyIncomeTarget: monthlyIncomeTarget ?? base.monthlyIncomeTarget,
        allowanceCycleDay: allowanceCycleDay ?? base.allowanceCycleDay,
        onboardingCompleted: onboardingCompleted ?? base.onboardingCompleted,
        usageGoals: usageGoals ?? base.usageGoals,
        customGoalNote: customGoalNote,
        clearCustomGoalNote: clearCustomGoalNote,
      );

      if (db != null) {
        final docRef = db.collection('users').doc(user.uid);
        try {
          await _saveProfile(docRef, updated.toFirestoreUpdate());
        } on FirebaseException catch (e) {
          if (e.code == 'permission-denied') {
            // Backward-compatible retry without optional goal fields if rules
            // on server are temporarily behind the client schema.
            await _saveProfile(
              docRef,
              updated.toFirestoreUpdate(includeGoalFields: false),
            );
          } else {
            rethrow;
          }
        }
      }
      _profile = updated;
      return true;
    } on FirebaseException catch (e) {
      _errorMessage = AuthValidators.mapFirebaseAuthError(
        e.code,
        fallback: e.message,
      );
      return false;
    } catch (_) {
      _errorMessage = 'Gagal menyimpan profil. Coba lagi sebentar.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    final user = _user;
    if (user == null || user.email == null) return false;

    final passErr = AuthValidators.validateSignUpPassword(newPassword);
    final confirmErr = AuthValidators.validateConfirmPassword(
      newPassword,
      confirmPassword,
    );
    if (currentPassword.isEmpty || passErr != null || confirmErr != null) {
      _errorMessage = currentPassword.isEmpty
          ? 'Masukkan kata sandi saat ini terlebih dahulu.'
          : (passErr ?? confirmErr);
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    try {
      final cred = EmailAuthProvider.credential(
        email: user.email!,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(cred);
      await user.updatePassword(newPassword);
      _infoMessage = 'Kata sandi akun berhasil diperbarui.';
      return true;
    } on FirebaseAuthException catch (e) {
      _errorMessage = AuthValidators.mapFirebaseAuthError(
        e.code,
        fallback: e.message,
      );
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> linkGoogleAccount() async {
    final user = _user;
    if (user == null) return false;

    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    try {
      if (kIsWeb) {
        await user.linkWithPopup(GoogleAuthProvider());
      } else {
        await _ensureGoogleInitialized();
        final googleUser = await GoogleSignIn.instance.authenticate();
        final oauthCred = GoogleAuthProvider.credential(
          idToken: googleUser.authentication.idToken,
        );
        await user.linkWithCredential(oauthCred);
      }
      await user.reload();
      _user = FirebaseBootstrap.authOrNull?.currentUser;
      _infoMessage = 'Akun Google berhasil ditautkan ke Rupopi.';
      return true;
    } on FirebaseAuthException catch (e) {
      _errorMessage = AuthValidators.mapFirebaseAuthError(
        e.code,
        fallback: e.message,
      );
      return false;
    } catch (_) {
      _errorMessage = 'Penautan akun Google dibatalkan atau gagal.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// App Store & Play Store compliant permanent account deletion:
  /// re-authenticates the user, invokes [onDeleteCloudData] to purge Firestore
  /// records & local cache, and deletes the Firebase Auth account.
  /// Firebase menolak menghapus akun yang masuknya sudah lama. Karena itu
  /// orangnya dipastikan dulu, sebelum satu catatan pun dihapus. Hasilnya kode
  /// dari Apple kalau akunnya memakai Apple.
  Future<String?> _confirmIdentity(User user, String? password) async {
    if (hasPasswordProvider &&
        user.email != null &&
        (password?.isNotEmpty ?? false)) {
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: user.email!, password: password!),
      );
      return null;
    }
    if (hasAppleProvider) {
      final (credential, answer) = await _askApple();
      await user.reauthenticateWithCredential(credential);
      return answer.authorizationCode;
    }
    if (hasGoogleProvider && kIsWeb) {
      // Di web cukup yang baru saja masuk (<4 menit), atau konfirmasi ulang via popup Google.
      final signedInAt = user.metadata.lastSignInTime;
      if (signedInAt != null &&
          DateTime.now().difference(signedInAt).inMinutes.abs() < 4) {
        return null;
      }
      await user.reauthenticateWithPopup(GoogleAuthProvider());
      return null;
    } else if (hasGoogleProvider) {
      await _ensureGoogleInitialized();
      final googleUser = await GoogleSignIn.instance.authenticate();
      await user.reauthenticateWithCredential(
        GoogleAuthProvider.credential(
          idToken: googleUser.authentication.idToken,
        ),
      );
      return null;
    }
    throw FirebaseAuthException(code: 'requires-recent-login');
  }

  Future<bool> deleteAccount({
    String? currentPassword,
    required Future<void> Function() onDeleteCloudData,
    bool deletedByServer = false,
  }) async {
    final user = _user;
    if (user == null) return false;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final appleCode = await _confirmIdentity(user, currentPassword);
      final cleaner = AccountCleaner(FirebaseBootstrap.firestoreOrNull);

      // Delete all Firestore subcollections + /users/{uid} + local cache
      await removeProfilePhoto();
      await onDeleteCloudData();
      if (appleCode != null) {
        try {
          // Apple meminta izinnya dicabut saat akun dihapus. Kalau gagal,
          // penghapusannya tetap diteruskan.
          await FirebaseBootstrap.authOrNull?.revokeTokenWithAuthorizationCode(
            appleCode,
          );
        } catch (_) {}
      }
      await cleaner.prepare(user.uid);
      if (deletedByServer) {
        await FirebaseBootstrap.authOrNull?.signOut();
      } else {
        await user.delete();
      }
      await (_cleaning = cleaner.clean(user.uid));
      await ProductAnalytics.instance.resetSession();

      if (!kIsWeb && _googleInitialized) {
        try {
          await GoogleSignIn.instance.signOut();
        } catch (_) {}
      }
      _user = null;
      _profile = null;
      _hasChosenGuestMode = false;
      return true;
    } on FirebaseAuthException catch (e) {
      _errorMessage = AuthValidators.mapFirebaseAuthError(
        e.code,
        fallback: e.message,
      );
      return false;
    } on SignInWithAppleAuthorizationException {
      _errorMessage = 'Penghapusan dibatalkan. Akunmu tetap ada.';
      return false;
    } catch (_) {
      _errorMessage = 'Akunmu belum terhapus. Cek internet lalu coba lagi.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    final auth = FirebaseBootstrap.authOrNull;
    final uid = _user?.uid;
    final cleaner = AccountCleaner(FirebaseBootstrap.firestoreOrNull);
    if (uid != null) await cleaner.prepare(uid);
    if (!kIsWeb && _googleInitialized) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
    }
    if (auth != null) {
      await auth.signOut();
    }
    if (uid != null) await (_cleaning = cleaner.clean(uid));
    await ProductAnalytics.instance.resetSession();
    _user = null;
    _profile = null;
    _guestProfile = null;
    _guestHasPayday = false;
    _hasChosenGuestMode = false;
    _errorMessage = null;
    _infoMessage = null;
    await _loadLocalAvatar();
    await _loadGuestProfile();
    notifyListeners();
  }

  void continueAsGuest() {
    _hasChosenGuestMode = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();
  }

  void exitGuestToAuth() {
    _hasChosenGuestMode = false;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();
  }

  void continueOfflineDemo() => continueAsGuest();

  void clearMessages() {
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();
  }

  void clearError() => clearMessages();

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }
}
