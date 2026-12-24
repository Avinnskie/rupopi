import 'package:flutter/services.dart';

/// Menyembunyikan isi aplikasi di layar aplikasi terbaru (Android 13 ke atas).
/// Pengguna tetap bisa mengambil screenshot sendiri.
class RecentsPrivacyService {
  const RecentsPrivacyService();

  static const _channel = MethodChannel('rupopi/privacy');

  /// `true` kalau sistem yang menyembunyikannya. Kalau `false` (iPhone dan
  /// Android lama), aplikasi menutup layarnya sendiri saat ditinggal.
  Future<bool> setHidden(bool hidden) async {
    try {
      return await _channel.invokeMethod<bool>('hideInRecents', hidden) ??
          false;
    } catch (_) {
      return false;
    }
  }
}
