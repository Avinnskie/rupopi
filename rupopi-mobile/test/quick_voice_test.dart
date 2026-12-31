import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuflow/src/app/quick_voice_app.dart';
import 'package:sakuflow/src/data/index.dart';
import 'package:sakuflow/src/lib/quick_voice_host.dart';
import 'package:sakuflow/src/lib/voice_speech_service.dart';

/// Catat Suara dari widget: kartunya saja, tanpa HP dan tanpa mikrofon.
void main() {
  late _FakeHost host;
  late _FakeEar ear;

  setUp(() {
    host = _FakeHost();
    ear = _FakeEar();
  });

  /// Maskotnya bergerak terus, jadi `pumpAndSettle` tidak pernah selesai.
  Future<void> settle(WidgetTester tester, [int ms = 400]) async {
    await tester.pump();
    await tester.pump(Duration(milliseconds: ms));
  }

  Future<void> open(WidgetTester tester, {Size size = const Size(360, 640)}) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(QuickVoiceApp(host: host, speech: ear));
    await settle(tester);
  }

  testWidgets('langsung mendengarkan, mencatat, lalu menutup sendiri', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('Sebutkan sekarang'), findsOneWidget);
    expect(ear.sessions, 1);
    expect(ear.phrases, contains('Dompet Tunai'));

    ear.hear('makan siang 20 ribu', isFinal: false);
    await tester.pump();
    expect(find.text('"makan siang 20 ribu"'), findsOneWidget);
    expect(host.saved, isEmpty);

    ear.hear('makan siang 20 ribu');
    await settle(tester);
    expect(find.text('Tercatat'), findsOneWidget);
    expect(find.text('Rp 20.000'), findsOneWidget);
    final entry = host.saved.single;
    expect(entry.title, 'Makan Siang');
    expect(entry.amount, 20000);
    expect(entry.walletId, 'tunai');
    expect(entry.type, TransactionType.expense);
    expect(entry.note, contains('makan siang 20 ribu'));

    expect(host.closed, 0);
    await tester.pump(const Duration(seconds: 5));
    expect(host.closed, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bisa dibatalkan lalu direkam ulang', (tester) async {
    await open(tester);
    ear.hear('kopi 20 ribu sama bensin 50 ribu');
    await settle(tester);
    expect(find.text('2 catatan tersimpan'), findsOneWidget);
    final ids = [for (final e in host.saved) e.id];

    await tester.tap(find.text('Batalkan'));
    await settle(tester);
    expect(host.undone, ids);
    expect(find.text('Dibatalkan'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    expect(host.closed, 0);

    await tester.tap(find.text('Rekam ulang'));
    await settle(tester);
    expect(ear.sessions, 2);
    expect(find.text('Sebutkan sekarang'), findsOneWidget);
  });

  testWidgets('menanyakan nominal sekali, lalu menggabungkan jawabannya', (
    tester,
  ) async {
    await open(tester);
    ear.hear('kopi kenangan');
    await tester.pump();
    expect(find.text('Berapa nominalnya?'), findsOneWidget);
    await settle(tester, 600);
    expect(ear.sessions, 2);

    ear.hear('dua puluh delapan ribu');
    await settle(tester);
    expect(host.saved.single.title, 'Kopi Kenangan');
    expect(host.saved.single.amount, 28000);
  });

  testWidgets('nominal yang belum terdengar tidak pernah dicatat', (
    tester,
  ) async {
    await open(tester);
    ear.hear('kopi kenangan');
    await settle(tester, 600);
    ear.hear('eh apa ya');
    await settle(tester);
    expect(find.text('Nominalnya belum terdengar'), findsOneWidget);
    expect(host.saved, isEmpty);
  });

  for (final (spoken, reason) in const [
    ('bensin lima puluh', 'Kata "ribu" tidak terdengar'),
    ('beli laptop 12 juta', 'Nominalnya besar'),
    ('kopi 18 ribu pakai OVO', 'OVO belum ada di dompetmu'),
    ('top up GoPay 100 ribu dari tunai', 'Pastikan dompet asal'),
  ]) {
    testWidgets('dipastikan dulu: $spoken', (tester) async {
      await open(tester);
      ear.hear(spoken);
      await settle(tester);
      expect(find.text('Sudah benar?'), findsOneWidget);
      expect(find.textContaining(reason), findsOneWidget);
      expect(host.saved, isEmpty);

      await tester.tap(find.text('Simpan'));
      await settle(tester);
      expect(host.saved, hasLength(1));
      expect(find.text('Tercatat'), findsOneWidget);
    });
  }

  testWidgets('penyimpanan yang gagal tidak disebut tercatat', (tester) async {
    host.accepts = false;
    await open(tester);
    ear.hear('kopi 18 ribu');
    await settle(tester);
    expect(find.text('Belum tersimpan'), findsOneWidget);
    expect(find.text('Tercatat'), findsNothing);
  });

  testWidgets('tanpa dompet, diarahkan membuka Rupopi', (tester) async {
    host.voice = const QuickVoiceContext();
    await open(tester);
    expect(ear.sessions, 0);
    await tester.tap(find.text('Buka Rupopi'));
    await settle(tester);
    expect(host.opened, 1);
  });

  testWidgets('mikrofon berhenti saat pindah aplikasi atau disentuh luarnya', (
    tester,
  ) async {
    await open(tester);
    final before = ear.cancelled;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await settle(tester);
    // Dialog izin mikrofon juga membuat aplikasinya sekadar "inactive".
    expect(host.closed, 0);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await settle(tester);
    expect(host.closed, 1);
    expect(ear.cancelled, greaterThan(before));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });

  testWidgets('disentuh di luar kartunya berarti batal', (tester) async {
    await open(tester);
    await tester.tapAt(const Offset(180, 8));
    await settle(tester);
    expect(host.closed, 1);
    expect(host.saved, isEmpty);
  });

  testWidgets('muat di layar kecil dengan huruf besar', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, size: const Size(320, 480));
    ear.hear('kopi susu gula aren literan 118 ribu sama parkir motor 2 ribu');
    await settle(tester);
    expect(host.saved, hasLength(2));
    expect(tester.takeException(), isNull);
  });
}

class _FakeHost implements QuickVoiceHost {
  QuickVoiceContext voice = QuickVoiceContext(
    wallets: [
      for (final (id, name, type) in const [
        ('tunai', 'Dompet Tunai', WalletType.cash),
        ('gopay', 'GoPay', WalletType.ewallet),
      ])
        WalletModel(
          id: id,
          name: name,
          type: type,
          accountSuffix: WalletModel.noSuffix,
          balance: 0,
          theme: WalletCardTheme.yellow,
        ),
    ],
  );
  bool accepts = true;
  final List<QuickLogEntry> saved = [];
  List<String> undone = const [];
  int closed = 0;
  int opened = 0;

  @override
  Future<QuickVoiceContext> load() async => voice;

  @override
  Future<bool> save(List<QuickLogEntry> entries) async {
    if (accepts) saved.addAll(entries);
    return accepts;
  }

  @override
  Future<void> undo(List<String> ids) async => undone = ids;

  @override
  Future<void> openApp() async => opened++;

  @override
  Future<void> close() async => closed++;
}

class _FakeEar implements VoiceSpeechClient {
  VoiceResultCallback? _onResult;
  int sessions = 0;
  int cancelled = 0;
  List<String> phrases = const [];

  void hear(String words, {bool isFinal = true}) =>
      _onResult!(words, isFinal: isFinal, alternates: [words]);

  @override
  Future<bool> initialize({
    required ValueChanged<String> onStatus,
    required ValueChanged<String> onError,
  }) async => true;

  @override
  Future<bool> startListening({
    required VoiceResultCallback onResult,
    required ValueChanged<double> onSoundLevel,
    List<String> phrases = const [],
    Duration Function(String words)? pauseAfter,
  }) async {
    sessions++;
    this.phrases = phrases;
    _onResult = onResult;
    return true;
  }

  @override
  Future<void> stopListening() async {}

  @override
  Future<void> cancelListening() async => cancelled++;
}
