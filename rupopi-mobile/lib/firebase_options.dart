import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Firebase configuration options for SakuFlow (`sakuflow-42219`).
/// Generated from Firebase CLI `apps:sdkconfig`.
class DefaultFirebaseOptions {
  static const String projectId = 'sakuflow-42219';
  static const String firestoreDatabaseId = '(default)';
  static const String googleServerClientId =
      '73257602309-ekp2nngceu2himv3rl0cdt6ml1f03vgj.apps.googleusercontent.com';
  static const String iosGoogleClientId =
      '73257602309-n9bo5ij205kj33c1m49p5d3sbsca6n6d.apps.googleusercontent.com';

  /// Returns true once real Firebase App credentials are populated.
  static bool get isConfigured {
    final opts = currentPlatformOrNull;
    if (opts == null) return false;
    return opts.apiKey.isNotEmpty &&
        !opts.apiKey.startsWith('REPLACE_') &&
        opts.appId.isNotEmpty &&
        !opts.appId.startsWith('REPLACE_');
  }

  static FirebaseOptions? get currentPlatformOrNull {
    if (kIsWeb) return webAt(Uri.base.host);
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        return null;
    }
  }

  static FirebaseOptions get currentPlatform {
    final opts = currentPlatformOrNull;
    if (opts == null) {
      throw UnsupportedError(
        'DefaultFirebaseOptions belum dikonfigurasi untuk platform ini.',
      );
    }
    return opts;
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDjekaJuxc97HDIUVwRlrCtq4SHcNHRT9U',
    appId: '1:73257602309:android:60e3df97cafa8131ffbb6c',
    messagingSenderId: '73257602309',
    projectId: projectId,
    storageBucket: '$projectId.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyDg-mDOnPxA8HUGgrhzDvbCOfOftD-4PR4',
    appId: '1:73257602309:ios:e54ace55226de093ffbb6c',
    messagingSenderId: '73257602309',
    projectId: projectId,
    storageBucket: '$projectId.firebasestorage.app',
    iosClientId: iosGoogleClientId,
    iosBundleId: 'com.sakuflow.sakuflow',
  );

  /// Alamat resmi versi web.
  static const String webDomain = 'app.rupopi.com';

  /// Pengaturan versi web yang dibuka dari [host].
  ///
  /// Di alamat resmi, login Google memakai alamat itu juga. Safari dan Chrome
  /// memisahkan simpanan tiap alamat, jadi jawaban Google yang mendarat di
  /// alamat lain tidak pernah sampai ke aplikasi. Selain di sana, termasuk
  /// `localhost`, yang dipakai tetap alamat bawaan Firebase.
  static FirebaseOptions webAt(String host) =>
      host == webDomain ? web.copyWith(authDomain: webDomain) : web;

  /// Benar kalau [host] juga alamat login Google-nya.
  static bool isAuthHost(String host) => webAt(host).authDomain == host;

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyCoO2mcMyQiUiSu22hLNLmAJ1ebINWYJKI',
    appId: '1:73257602309:web:cb6ebd6a38fcf58fffbb6c',
    messagingSenderId: '73257602309',
    projectId: projectId,
    authDomain: '$projectId.firebaseapp.com',
    storageBucket: '$projectId.firebasestorage.app',
  );
}
