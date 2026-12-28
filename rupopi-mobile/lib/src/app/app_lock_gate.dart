import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/device_data_guard.dart';

import '../components/atoms/index.dart';
import '../components/providers/index.dart';
import 'app_lock_screen.dart';

/// Navigator utama Rupopi. Dipakai layar kunci untuk menutup halaman yang masih
/// terbuka setelah pengguna keluar dari akun.
final GlobalKey<NavigatorState> rupopiNavigatorKey =
    GlobalKey<NavigatorState>();

/// Dipasang di atas [MaterialApp] supaya tombol kembali sampai di sini lebih
/// dulu dan tidak menutup halaman di balik layar kunci.
class AppLockLifecycle extends StatefulWidget {
  const AppLockLifecycle({super.key, required this.child});

  final Widget child;

  @override
  State<AppLockLifecycle> createState() => _AppLockLifecycleState();
}

class _AppLockLifecycleState extends State<AppLockLifecycle>
    with WidgetsBindingObserver {
  late final AppLockProvider _lock;
  late final AuthProvider _auth;

  @override
  void initState() {
    super.initState();
    _lock = context.read<AppLockProvider>();
    _auth = context.read<AuthProvider>();
    _auth.addListener(_followAccount);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _auth.removeListener(_followAccount);
    super.dispose();
  }

  void _followAccount() => unawaited(_lock.handleAccount(_auth.user?.uid));

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      _lock.handleLifecycle(state);

  @override
  Future<bool> didPopRoute() async {
    if (!_lock.isLocked || _auth.shouldShowAuthGate) return false;
    final closedPage = await _LockLayerState.active?.closeTopPage();
    if (closedPage != true) await SystemNavigator.pop();
    return true;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Lapisan paling atas aplikasi. Isi aplikasi tetap hidup di bawahnya, jadi
/// formulir yang sedang diisi tidak hilang setelah kunci dibuka.
class AppLockGate extends StatelessWidget {
  const AppLockGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final lock = context.watch<AppLockProvider>();
    // Halaman masuk tidak menampilkan catatan, jadi tidak perlu dikunci.
    final onAuthPage =
        context.select<AuthProvider, bool>((a) => a.shouldShowAuthGate);
    final isLocked = lock.isLocked && !onAuthPage;
    final hideChild = !lock.isReady || isLocked;

    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: hideChild,
          child: TickerMode(
            enabled: !hideChild,
            child: ExcludeFocus(excluding: hideChild, child: child),
          ),
        ),
        AnimatedSwitcher(
          duration: Duration.zero,
          reverseDuration: const Duration(milliseconds: 220),
          child: isLocked
              ? const _LockLayer(key: ValueKey('kunci'))
              : hideChild || lock.isCovered
                  ? const _PrivacyCover(key: ValueKey('tirai'))
                  : const SizedBox.shrink(key: ValueKey('terbuka')),
        ),
      ],
    );
  }
}

class _LockLayer extends StatefulWidget {
  const _LockLayer({super.key});

  @override
  State<_LockLayer> createState() => _LockLayerState();
}

class _LockLayerState extends State<_LockLayer> {
  static _LockLayerState? active;

  // Kunci per instance: lapisan lama bisa masih memudar saat Rupopi terkunci
  // lagi, dan dua Navigator tidak boleh memakai GlobalKey yang sama.
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    active = this;
  }

  @override
  void dispose() {
    if (active == this) active = null;
    super.dispose();
  }

  /// `true` kalau ada halaman yang ditutup.
  Future<bool> closeTopPage() async =>
      await _navigatorKey.currentState?.maybePop() ?? false;

  @override
  Widget build(BuildContext context) {
    // Navigator sendiri, supaya halaman "Lupa PIN" muncul di atas kunci dan
    // bukan di balik layar kunci.
    return HeroControllerScope.none(
      child: Navigator(
        key: _navigatorKey,
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (context, _, _) => AppLockScreen(
            onSignInAgain: () => _signInAgain(context),
            onEraseGuestData: () => _eraseGuestData(context),
          ),
        ),
      ),
    );
  }

  static Future<void> _signInAgain(BuildContext context) async {
    final lock = context.read<AppLockProvider>();
    final auth = context.read<AuthProvider>();
    final finance = context.read<FinanceProvider>();
    finance.clearSessionState();
    await auth.signOut();
    // Baru ditandai setelah benar-benar keluar. Kalau tidak, sesi yang masih
    // aktif bisa dipakai untuk melewati PIN.
    if (auth.isSignedInCloud) return;
    await lock.markAwaitingRelogin();
    rupopiNavigatorKey.currentState?.popUntil((route) => route.isFirst);
  }

  static Future<void> _eraseGuestData(BuildContext context) async {
    final lock = context.read<AppLockProvider>();
    final auth = context.read<AuthProvider>();
    final finance = context.read<FinanceProvider>();
    finance.clearSessionState();
    await DeviceDataGuard.eraseGuestData();
    await auth.signOut();
    if (auth.isSignedInCloud) return;
    rupopiNavigatorKey.currentState?.popUntil((route) => route.isFirst);
    if (!auth.shouldShowAuthGate) await finance.initialize();
    await lock.disable();
  }
}

class _PrivacyCover extends StatelessWidget {
  const _PrivacyCover({super.key});

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: SakuColors.canvas,
      child: Center(
        child: RupiInteractiveMascot(
          width: 148,
          height: 132,
          isShy: true,
          interactive: false,
          enableAutoBlink: false,
        ),
      ),
    );
  }
}
