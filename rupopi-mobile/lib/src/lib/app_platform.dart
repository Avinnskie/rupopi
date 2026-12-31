import 'package:flutter/foundation.dart';

import 'browser_page.dart';

/// Jenis perangkat yang sedang membuka versi web Rupopi.
enum WebDeviceKind {
  ios,
  android,
  mobileOther,
  desktop,
  unknown,
}

/// Ringkasan perangkat browser yang terdeteksi dari `navigator`.
@immutable
class WebDeviceInfo {
  const WebDeviceInfo({
    required this.kind,
    required this.label,
  });

  const WebDeviceInfo.unknown()
    : kind = WebDeviceKind.unknown,
      label = 'Perangkat ini';

  final WebDeviceKind kind;
  final String label;

  bool get isDesktop => kind == WebDeviceKind.desktop;
  bool get isMobile =>
      kind == WebDeviceKind.ios ||
      kind == WebDeviceKind.android ||
      kind == WebDeviceKind.mobileOther;

  /// Mengenali apakah browser dijalankan di iPhone/iPad, Android, HP lain, atau
  /// komputer desktop (macOS, Windows, Linux, Chromebook).
  factory WebDeviceInfo.detect({
    required String userAgent,
    String platform = '',
    int maxTouchPoints = 0,
  }) {
    final ua = userAgent.trim();
    final plat = platform.trim();
    if (ua.isEmpty && plat.isEmpty) {
      return const WebDeviceInfo.unknown();
    }

    // iPadOS modern menyamar sebagai MacIntel, bedanya punya layar sentuh.
    final isIpadDesktopUa =
        plat.toLowerCase() == 'macintel' && maxTouchPoints > 1;
    if (isIpadDesktopUa || RegExp(r'iPad', caseSensitive: false).hasMatch(ua)) {
      return const WebDeviceInfo(kind: WebDeviceKind.ios, label: 'iPad');
    }
    if (RegExp(r'iPhone|iPod', caseSensitive: false).hasMatch(ua)) {
      return const WebDeviceInfo(kind: WebDeviceKind.ios, label: 'iPhone');
    }
    if (RegExp(r'Android', caseSensitive: false).hasMatch(ua)) {
      return const WebDeviceInfo(kind: WebDeviceKind.android, label: 'Android');
    }
    if (RegExp(
      r'Mobile|Mobi|Phone|webOS|BlackBerry|IEMobile|Opera Mini',
      caseSensitive: false,
    ).hasMatch(ua)) {
      return const WebDeviceInfo(kind: WebDeviceKind.mobileOther, label: 'HP');
    }

    if (RegExp(r'Windows|Win32|Win64', caseSensitive: false).hasMatch(ua) ||
        RegExp(r'^Win', caseSensitive: false).hasMatch(plat)) {
      return const WebDeviceInfo(kind: WebDeviceKind.desktop, label: 'Windows');
    }
    if (RegExp(r'CrOS', caseSensitive: false).hasMatch(ua)) {
      return const WebDeviceInfo(
        kind: WebDeviceKind.desktop,
        label: 'Chromebook',
      );
    }
    if (RegExp(r'Macintosh|Mac OS X', caseSensitive: false).hasMatch(ua) ||
        RegExp(r'^Mac', caseSensitive: false).hasMatch(plat)) {
      return const WebDeviceInfo(kind: WebDeviceKind.desktop, label: 'macOS');
    }
    if (RegExp(r'Linux|X11', caseSensitive: false).hasMatch(ua) ||
        RegExp(r'Linux', caseSensitive: false).hasMatch(plat)) {
      return const WebDeviceInfo(kind: WebDeviceKind.desktop, label: 'Linux');
    }

    return const WebDeviceInfo.unknown();
  }
}

/// Tempat Rupopi sedang dibuka.
///
/// Versi web dipakai lewat browser, misalnya dipasang ke Layar Utama iPhone.
/// Widget, pengingat, dan foto profil dari HP tidak ada di sana, jadi pintu
/// masuknya disembunyikan daripada gagal saat disentuh.
class AppPlatform {
  AppPlatform._();

  /// Meniru versi web. Hanya untuk tes.
  @visibleForTesting
  static bool? debugIsWeb;

  /// Meniru hasil deteksi perangkat web. Hanya untuk tes.
  @visibleForTesting
  static WebDeviceInfo? debugWebDevice;

  /// Meniru versi web yang belum dipasang. Hanya untuk tes.
  @visibleForTesting
  static bool? debugCanInstall;

  static bool get isWeb => debugIsWeb ?? kIsWeb;

  /// Versi web yang masih dibuka dari browser HP, jadi bisa dipasang ke layar
  /// utama.
  static bool get canInstall => debugCanInstall ?? canInstallWebApp;

  static WebDeviceInfo get webDevice {
    final override = debugWebDevice;
    if (override != null) return override;
    if (!isWeb) return const WebDeviceInfo.unknown();
    return WebDeviceInfo.detect(
      userAgent: browserUserAgent,
      platform: browserPlatform,
      maxTouchPoints: browserMaxTouchPoints,
    );
  }

  /// Benar kalau Rupopi web dibuka dari browser komputer (bukan HP/tablet).
  static bool get isDesktopBrowser => isWeb && webDevice.isDesktop;
}
