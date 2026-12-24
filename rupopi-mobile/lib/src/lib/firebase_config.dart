import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../firebase_options.dart';

class FirebaseBootstrap {
  FirebaseBootstrap._();

  static bool _initialized = false;

  static bool get isConfigured => DefaultFirebaseOptions.isConfigured;

  static bool get isInitialized => _initialized;

  static FirebaseAuth? get authOrNull =>
      _initialized ? FirebaseAuth.instance : null;

  static FirebaseFirestore? get firestoreOrNull {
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
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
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
