import 'package:flutter/widgets.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/repaint_everything.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppearanceMode {
  system('Ikut HP'),
  light('Terang'),
  dark('Gelap');

  const AppearanceMode(this.label);

  final String label;
}

/// Pilihan tampilan terang atau gelap. Tersimpan di HP ini saja, karena layar
/// dan kebiasaan memakainya bisa berbeda di tiap HP.
class AppearanceProvider extends ChangeNotifier with WidgetsBindingObserver {
  AppearanceProvider() {
    WidgetsBinding.instance.addObserver(this);
  }

  static const _prefsKey = 'rupopi_appearance_v1';

  AppearanceMode _mode = AppearanceMode.system;

  AppearanceMode get mode => _mode;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _mode =
          AppearanceMode.values.asNameMap()[prefs.getString(_prefsKey)] ??
          AppearanceMode.system;
    } catch (_) {
      // Tanpa pilihan yang tersimpan, ikuti pengaturan HP.
    }
    _apply();
  }

  Future<void> select(AppearanceMode mode) async {
    if (mode == _mode) return;
    _mode = mode;
    _apply();
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, mode.name);
    } catch (_) {
      // Tetap berlaku sampai aplikasinya ditutup.
    }
  }

  void _apply() {
    final isDark = switch (_mode) {
      AppearanceMode.light => false,
      AppearanceMode.dark => true,
      AppearanceMode.system =>
        WidgetsBinding.instance.platformDispatcher.platformBrightness ==
            Brightness.dark,
    };
    if (isDark == AdaptiveColor.isDark) return;
    AdaptiveColor.isDark = isDark;
    repaintEverything();
  }

  @override
  void didChangePlatformBrightness() => _apply();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
