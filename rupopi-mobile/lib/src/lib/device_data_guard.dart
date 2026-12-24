import 'package:shared_preferences/shared_preferences.dart';

/// Aturan data di perangkat yang berhubungan dengan kunci aplikasi.
class DeviceDataGuard {
  DeviceDataGuard._();

  static const _installedKey = 'rupopi_installed_v1';

  /// iPhone menyimpan sesi masuk di Keychain, dan sesi itu tetap ada walau
  /// aplikasinya dihapus. Tanpa ini, memasang ulang Rupopi akan melewati PIN.
  static Future<bool> signOutAfterReinstall({
    required bool isIos,
    required Future<void> Function() signOut,
  }) async {
    if (!isIos) return false;
    final prefs = await SharedPreferences.getInstance();
    final isFreshInstall = prefs.getKeys().isEmpty;
    if (isFreshInstall) await signOut();
    await prefs.setBool(_installedKey, true);
    return isFreshInstall;
  }

  /// Menghapus semua catatan mode tamu. Data akun lain tidak disentuh.
  static Future<void> eraseGuestData() async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in prefs.getKeys().toList()) {
      final isGuest = key == 'sakuflow_local_snapshot_v2' ||
          key == 'rupopi_local_snapshot_guest_v3' ||
          key.endsWith('_guest') ||
          key.endsWith('_guest_demo');
      if (isGuest) await prefs.remove(key);
    }
  }
}
