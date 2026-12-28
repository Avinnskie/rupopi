// ignore_for_file: depend_on_referenced_packages
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakuflow/src/lib/voice_speech_service.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:speech_to_text_platform_interface/speech_to_text_platform_interface.dart';

/// Meniru pengenal suara Android: menolak sesi baru selama sesi lama belum
/// ditutup, dan mengirim "notListening" saat berhenti.
class _FakePhone extends SpeechToTextPlatform {
  final List<SpeechListenOptions> sessions = [];
  int cancelled = 0;
  int stopped = 0;
  bool isListening = false;

  @override
  Future<bool> initialize({
    debugLogging = false,
    List<SpeechConfigOption>? options,
  }) async => true;

  @override
  Future<List<dynamic>> locales() async => ['en_US:English', 'in_ID:Indonesia'];

  @override
  Future<bool> listen({
    String? localeId,
    partialResults = true,
    onDevice = false,
    int listenMode = 0,
    sampleRate = 0,
    SpeechListenOptions? options,
  }) async {
    if (isListening) return false;
    isListening = true;
    sessions.add(options!);
    onStatus?.call('listening');
    return true;
  }

  @override
  Future<void> stop() async {
    stopped++;
    _close();
  }

  @override
  Future<void> cancel() async {
    cancelled++;
    _close();
  }

  void _close() {
    if (!isListening) return;
    isListening = false;
    onStatus?.call('notListening');
  }

  void say(List<String> heard, {bool isFinal = false}) {
    onTextRecognition?.call(
      jsonEncode({
        'alternates': [
          for (final words in heard)
            {'recognizedWords': words, 'confidence': 0.9},
        ],
        'resultType': isFinal ? 2 : 0,
      }),
    );
  }

  void fail(String code) {
    onError?.call(jsonEncode({'errorMsg': code, 'permanent': true}));
    _close();
  }
}

class _Listener {
  final List<String> partials = [];
  final List<String> finals = [];
  List<String>? alternates;
  final List<String> errors = [];

  Future<bool> open(DeviceVoiceSpeechClient client) =>
      client.initialize(onStatus: (_) {}, onError: errors.add);

  Future<bool> listen(DeviceVoiceSpeechClient client) => client.startListening(
    onResult: (words, {required isFinal, alternates}) {
      (isFinal ? finals : partials).add(words);
      if (isFinal) this.alternates = alternates;
    },
    onSoundLevel: (_) {},
    phrases: const ['GoPay', 'Kopi Kenangan'],
    pauseAfter: (words) => Duration(seconds: words.contains('ribu') ? 2 : 4),
  );
}

void main() {
  late _FakePhone phone;
  late SpeechToText speech;

  setUp(() {
    phone = _FakePhone();
    SpeechToTextPlatform.instance = phone;
    speech = SpeechToText.withMethodChannel();
  });

  testWidgets('memberi waktu berpikir sebelum kata pertama', (tester) async {
    final client = DeviceVoiceSpeechClient(speech: speech);
    final listener = _Listener();
    expect(await listener.open(client), isTrue);
    expect(await listener.listen(client), isTrue);

    await tester.pump(const Duration(seconds: 7));
    expect(phone.isListening, isTrue);
    expect(listener.errors, isEmpty);

    phone.say(['kopi']);
    await tester.pump(const Duration(seconds: 3));
    phone.say(['kopi 20 ribu']);
    await tester.pump(const Duration(milliseconds: 1500));
    expect(phone.isListening, isTrue);

    // Setelah nominal terdengar, diam sebentar saja sudah cukup.
    await tester.pump(const Duration(milliseconds: 700));
    expect(phone.stopped, 1);
    phone.say(['kopi 20 ribu', 'kopi 12 ribu'], isFinal: true);
    await tester.pump();
    expect(listener.finals, ['kopi 20 ribu']);
    expect(listener.alternates, ['kopi 20 ribu', 'kopi 12 ribu']);
    await tester.pump(const Duration(seconds: 5));
    expect(listener.finals, hasLength(1));
  });

  testWidgets('kalimat panjang dengan jeda tidak terpotong', (tester) async {
    final client = DeviceVoiceSpeechClient(speech: speech);
    final listener = _Listener();
    await listener.open(client);
    await listener.listen(client);
    var sentence = 'tadi';
    for (final word in ['pagi', 'aku', 'beli', 'nasi', 'uduk', 'pakai']) {
      sentence += ' $word';
      phone.say([sentence]);
      await tester.pump(const Duration(milliseconds: 3600));
      expect(phone.isListening, isTrue, reason: sentence);
    }
    await client.cancelListening();
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('halaman yang dibuka kedua kali tetap mendapat kabar', (
    tester,
  ) async {
    final first = DeviceVoiceSpeechClient(speech: speech);
    final firstPage = _Listener();
    await firstPage.open(first);
    await firstPage.listen(first);
    await first.cancelListening();

    final second = DeviceVoiceSpeechClient(speech: speech);
    final secondPage = _Listener();
    await secondPage.open(second);
    await secondPage.listen(second);
    phone.fail('error_no_match');
    await tester.pump(const Duration(seconds: 3));

    expect(secondPage.errors, ['error_no_match']);
    expect(firstPage.errors, isEmpty);
  });

  testWidgets('langsung bisa mendengar lagi sesudah hasil akhir', (
    tester,
  ) async {
    final client = DeviceVoiceSpeechClient(speech: speech);
    final listener = _Listener();
    await listener.open(client);
    await listener.listen(client);
    phone.say(['kopi'], isFinal: true);
    await tester.pump(const Duration(milliseconds: 100));
    expect(phone.isListening, isFalse);

    expect(await listener.listen(client), isTrue);
    expect(phone.sessions, hasLength(2));
    phone.say(['20 ribu'], isFinal: true);
    await tester.pump(const Duration(seconds: 2));
    expect(listener.finals, ['kopi', '20 ribu']);
  });

  testWidgets('kata yang sudah terdengar tidak hilang saat error', (
    tester,
  ) async {
    final client = DeviceVoiceSpeechClient(speech: speech);
    final listener = _Listener();
    await listener.open(client);
    await listener.listen(client);
    phone.say(['bensin 50 ribu']);
    phone.fail('error_no_match');
    await tester.pump(const Duration(seconds: 3));
    expect(listener.finals, ['bensin 50 ribu']);
    expect(listener.errors, isEmpty);
  });

  testWidgets('berhenti tanpa hasil akhir memakai yang terakhir terdengar', (
    tester,
  ) async {
    final client = DeviceVoiceSpeechClient(speech: speech);
    final listener = _Listener();
    await listener.open(client);
    await listener.listen(client);
    phone.say(['parkir 2 ribu']);
    await client.stopListening();
    await tester.pump(const Duration(seconds: 3));
    expect(listener.finals, ['parkir 2 ribu']);
  });

  testWidgets('gangguan sesaat dicoba lagi sekali', (tester) async {
    final client = DeviceVoiceSpeechClient(speech: speech);
    final listener = _Listener();
    await listener.open(client);
    await listener.listen(client);
    phone.fail('error_busy');
    await tester.pump(const Duration(milliseconds: 600));
    expect(phone.sessions, hasLength(2));
    expect(listener.errors, isEmpty);

    phone.fail('error_busy');
    await tester.pump(const Duration(seconds: 2));
    expect(phone.sessions, hasLength(2));
    expect(listener.errors, ['error_busy']);
  });

  testWidgets('tanpa sinyal pindah ke pengenal suara di ponsel', (
    tester,
  ) async {
    final client = DeviceVoiceSpeechClient(speech: speech);
    final listener = _Listener();
    await listener.open(client);
    await listener.listen(client);
    expect(phone.sessions.single.onDevice, isFalse);
    phone.fail('error_network');
    await tester.pump(const Duration(milliseconds: 600));
    expect(phone.sessions.last.onDevice, isTrue);
    await client.cancelListening();
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('memakai bahasa Indonesia dan menitipkan nama-nama', (
    tester,
  ) async {
    final client = DeviceVoiceSpeechClient(speech: speech);
    final listener = _Listener();
    await listener.open(client);
    await listener.listen(client);
    expect(phone.sessions.single.localeId, 'in_ID');
    expect(phone.sessions.single.contextualPhrases, ['GoPay', 'Kopi Kenangan']);
    await client.cancelListening();
    await tester.pump(const Duration(seconds: 2));
  });

  test('alasan berhenti dikelompokkan', () {
    VoiceIssue of(String code) => VoiceIssue.fromCode(code);
    expect(of('error_speech_timeout'), VoiceIssue.notHeard);
    expect(of('error_permission'), VoiceIssue.noPermission);
    expect(of('error_network_timeout'), VoiceIssue.offline);
    expect(of('error_language_unavailable'), VoiceIssue.noLanguage);
    expect(of('error_client'), VoiceIssue.unavailable);
  });
}
