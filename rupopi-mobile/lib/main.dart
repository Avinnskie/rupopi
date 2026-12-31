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
import 'package:sakuflow/src/lib/rive_runtime_service.dart';

import 'src/app/app_entry_gate.dart';
import 'src/app/app_lock_gate.dart';
import 'src/app/connection_needed_app.dart';
import 'src/components/molecules/desktop_browser_banner.dart';
import 'src/components/providers/index.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Dimuat sebelum layar pertama, supaya mode gelap tidak diawali kilatan putih.
  final appearance = AppearanceProvider();
  await appearance.load();
  SystemChrome.setSystemUIOverlayStyle(SakuTheme.overlayStyle);

  await Future.wait<void>([
    FirebaseBootstrap.tryInitialize(),
    RiveRuntimeService.warmUp().then((_) {}),
  ]);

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

  // Dimuat sebelum layar pertama, supaya saldo tidak sempat terlihat.
  final appLock = AppLockProvider();
  await appLock.load();

  runApp(RupopiApp(appLock: appLock, appearance: appearance));
}

typedef SakuFlowApp = RupopiApp;

class RupopiApp extends StatelessWidget {
  const RupopiApp({super.key, this.appLock, this.appearance});

  /// Kunci yang sudah dimuat di [main]. Kalau kosong, dimuat di sini.
  final AppLockProvider? appLock;

  /// Pilihan tampilan yang sudah dimuat di [main], sama seperti [appLock].
  final AppearanceProvider? appearance;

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
        ChangeNotifierProvider<AuthProvider>(create: (_) => AuthProvider()),
        ChangeNotifierProvider<SharedWalletProvider>(
          create: (_) => SharedWalletProvider(),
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
