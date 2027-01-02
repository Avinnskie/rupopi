import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_platform.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/browser_page.dart';
import 'package:sakuflow/src/lib/device_data_guard.dart';
import 'package:sakuflow/src/lib/firebase_config.dart';
import 'package:sakuflow/src/lib/product_analytics.dart';
import 'package:sakuflow/src/lib/quick_voice_host.dart';
import 'package:sakuflow/src/lib/rive_runtime_service.dart';
import 'package:sakuflow/src/lib/voice_speech_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'src/app/app_entry_gate.dart';
import 'src/app/app_lock_gate.dart';
import 'src/app/connection_needed_app.dart';
import 'src/app/quick_voice_app.dart';
import 'src/components/molecules/desktop_browser_banner.dart';
import 'src/components/providers/index.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Pasang penangkap error global anonim sejak awal (tanpa PII / data keuangan).
  ProductAnalytics.instance.installGlobalErrorHandlers();

  final appearance = AppearanceProvider();
  final appLock = AppLockProvider();
  final featureFlags = FeatureFlagProvider();

  // Muat tema, kunci aplikasi, feature flag, preferensi analitik, dan Firebase secara paralel
  // agar startup (terutama PWA iPhone) tidak tertahan proses berurutan.
  // Rive sengaja tidak memblokir runApp() — jika .riv tidak ada, fallback
  // vektor langsung aktif tanpa mengunduh WASM.
  await Future.wait<void>([
    appearance.load(),
    appLock.load(),
    featureFlags.load(),
    ProductAnalytics.instance.initialize(
      endpointUrl: 'https://www.rupopi.com/api/telemetry/events/',
    ),
    FirebaseBootstrap.tryInitialize(),
  ]);
  SystemChrome.setSystemUIOverlayStyle(SakuTheme.overlayStyle);
  unawaited(RiveRuntimeService.warmUp());
  unawaited(featureFlags.refreshFromServer());
  ProductAnalytics.instance.log(ProductEvent.appOpened());

  if (AppPlatform.isWeb && !FirebaseBootstrap.isInitialized) {
    runApp(const ConnectionNeededApp(onRetry: reloadPage));
    return;
  }

  try {
    await DeviceDataGuard.signOutAfterReinstall(
      isIos: !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS,
      signOut: () async => FirebaseBootstrap.authOrNull?.signOut(),
    );
  } catch (_) {
    // Jangan sampai aplikasi gagal terbuka hanya karena pemeriksaan ini.
  }

  runApp(
    RupopiApp(
      appLock: appLock,
      appearance: appearance,
      featureFlags: featureFlags,
    ),
  );
}

/// Catat Suara dari widget Android, dipanggil `QuickVoiceActivity.kt`.
///
/// Sengaja tanpa Firebase dan tanpa data keuangan: yang ditunggu orang di sini
/// adalah mikrofonnya menyala.
@pragma('vm:entry-point')
Future<void> quickVoiceMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppearanceProvider().load();

  const localeKey = 'rupopi_voice_locale_v1';
  SharedPreferences? prefs;
  try {
    prefs = await SharedPreferences.getInstance();
  } catch (_) {
    // Bahasanya dicari ulang, jadi mikrofon hanya sedikit lebih lama menyala.
  }
  runApp(
    QuickVoiceApp(
      host: const WidgetQuickVoiceHost(),
      speech: DeviceVoiceSpeechClient(
        knownLocale: prefs?.getString(localeKey),
        onLocaleFound: (id) => unawaited(prefs?.setString(localeKey, id)),
      ),
    ),
  );
}

typedef SakuFlowApp = RupopiApp;

class RupopiApp extends StatelessWidget {
  const RupopiApp({
    super.key,
    this.appLock,
    this.appearance,
    this.featureFlags,
  });

  /// Kunci yang sudah dimuat di [main]. Kalau kosong, dimuat di sini.
  final AppLockProvider? appLock;

  /// Pilihan tampilan yang sudah dimuat di [main], sama seperti [appLock].
  final AppearanceProvider? appearance;

  /// Feature flag runtime yang sudah dimuat di [main].
  final FeatureFlagProvider? featureFlags;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AppearanceProvider>(
          create: (_) {
            final loaded = appearance;
            if (loaded != null) return loaded;
            final fresh = AppearanceProvider();
            unawaited(fresh.load());
            return fresh;
          },
        ),
        ChangeNotifierProvider<FeatureFlagProvider>(
          create: (_) {
            final loaded = featureFlags;
            if (loaded != null) return loaded;
            final fresh = FeatureFlagProvider();
            unawaited(fresh.load());
            return fresh;
          },
        ),
        ChangeNotifierProvider<AuthProvider>(create: (_) => AuthProvider()),
        ChangeNotifierProvider<BetaAccessProvider>(
          create: (_) => BetaAccessProvider(),
        ),
        ChangeNotifierProvider<SharedWalletProvider>(
          create: (_) => SharedWalletProvider(),
        ),
        ChangeNotifierProvider<SplitBillProvider>(
          create: (_) => SplitBillProvider(),
        ),
        ChangeNotifierProvider<FinanceProvider>(
          create: (context) =>
              FinanceProvider(shared: context.read<SharedWalletProvider>()),
        ),
        ChangeNotifierProvider<NotificationProvider>(
          create: (_) => NotificationProvider(),
        ),
        ChangeNotifierProvider<AppLockProvider>(
          create: (_) {
            final loaded = appLock;
            if (loaded != null) return loaded;
            final lock = AppLockProvider();
            unawaited(lock.load());
            return lock;
          },
        ),
      ],
      child: AppLockLifecycle(
        child: MaterialApp(
          title: 'Rupopi',
          debugShowCheckedModeBanner: false,
          theme: SakuTheme.buildTheme(),
          navigatorKey: rupopiNavigatorKey,
          builder: (_, child) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: SakuTheme.overlayStyle,
            child: DesktopBrowserNotice(
              child: AppLockGate(child: child ?? const SizedBox.shrink()),
            ),
          ),
          home: const AppEntryGate(),
        ),
      ),
    );
  }
}
