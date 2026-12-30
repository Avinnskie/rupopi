import 'package:flutter/foundation.dart';

/// Tempat Rupopi sedang dibuka.
///
/// Versi web dipakai lewat browser, misalnya dipasang ke Layar Utama iPhone.
/// Pemindai struk, widget, pengingat, dan foto dari HP tidak ada di sana, jadi
/// pintu masuknya disembunyikan daripada gagal saat disentuh.
class AppPlatform {
  AppPlatform._();

  /// Meniru versi web. Hanya untuk tes.
  @visibleForTesting
  static bool? debugIsWeb;

  static bool get isWeb => debugIsWeb ?? kIsWeb;
}
