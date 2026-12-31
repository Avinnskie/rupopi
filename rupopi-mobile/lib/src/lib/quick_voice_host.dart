import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:home_widget/home_widget.dart';

import '../data/quick_log.dart';

/// Penghubung kartu Catat Suara dengan widget di HP. Dipisah supaya kartunya
/// bisa diuji tanpa HP.
abstract class QuickVoiceHost {
  Future<QuickVoiceContext> load();

  /// True kalau catatannya sudah aman tersimpan di antrean widget.
  Future<bool> save(List<QuickLogEntry> entries);

  Future<void> undo(List<String> ids);

  Future<void> openApp();

  Future<void> close();
}

/// Sisi Android-nya ada di `QuickVoiceActivity.kt`. Antreannya hanya ditulis di
/// sana, supaya tidak berebut dengan tombol di widget.
class WidgetQuickVoiceHost implements QuickVoiceHost {
  const WidgetQuickVoiceHost();

  static const _channel = MethodChannel('rupopi/quick_voice');

  @override
  Future<QuickVoiceContext> load() async => QuickVoiceContext.decode(
    await HomeWidget.getWidgetData<String>(QuickLogState.stateKey),
  );

  @override
  Future<bool> save(List<QuickLogEntry> entries) async {
    final now = DateTime.now();
    final saved = await _channel.invokeMethod<bool>(
      'save',
      jsonEncode([for (final entry in entries) entry.toJson(now: now)]),
    );
    return saved ?? false;
  }

  @override
  Future<void> undo(List<String> ids) =>
      _channel.invokeMethod<bool>('undo', jsonEncode(ids));

  @override
  Future<void> openApp() => _channel.invokeMethod<void>('openApp');

  @override
  Future<void> close() => _channel.invokeMethod<void>('close');
}
