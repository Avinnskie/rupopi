import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../firebase_options.dart';
import 'app_platform.dart';

class FirebaseBootstrap {
  FirebaseBootstrap._();

  static bool _initialized = false;

  static bool get isConfigured => DefaultFirebaseOptions.isConfigured;

  static bool get isInitialized => _initialized;

  static (FirebaseAuth, FirebaseFirestore)? _replacement;

  /// Mengganti Firebase dengan tiruan di memori. Hanya untuk tes.
  @visibleForTesting
  static void replaceForTesting(FirebaseAuth? auth, FirebaseFirestore? db) =>
      _replacement = auth == null || db == null ? null : (auth, db);

  static FirebaseAuth? get authOrNull =>
      _replacement?.$1 ?? (_initialized ? FirebaseAuth.instance : null);

  static FirebaseFirestore? get firestoreOrNull {
    if (_replacement != null) return _replacement!.$2;
    if (!_initialized) return null;
    const dbId = DefaultFirebaseOptions.firestoreDatabaseId;
    if (dbId == '(default)' || dbId.isEmpty) {
      return FirebaseFirestore.instance;
    }
    return FirebaseFirestore.instanceFor(
      app: Firebase.app(),
      databaseId: dbId,
    );
  }

  static Future<void> tryInitialize() async {
    if (_initialized || !DefaultFirebaseOptions.isConfigured) return;
    try {
      final starting = Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      // Di web, Firebase diunduh dulu. Tanpa sinyal, unduhannya bisa menggantung
      // tanpa pernah gagal.
      await (AppPlatform.isWeb
          ? starting.timeout(const Duration(seconds: 20))
          : starting);
      _initialized = true;

      // Enable offline persistence for resilient mobile personal finance usage
      firestoreOrNull?.settings = const Settings(
        persistenceEnabled: true,
        cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
      );
    } catch (_) {
      _initialized = false;
    }
  }
}
