import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/components/organisms/voice_expense_page.dart';
import 'package:sakuflow/src/components/providers/finance_provider.dart';
import 'package:sakuflow/src/data/transaction_model.dart';
import 'package:sakuflow/src/lib/voice_speech_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeEar implements VoiceSpeechClient {
  VoiceResultCallback? _onResult;
  late ValueChanged<String> fail;
  int sessions = 0;
  List<String> phrases = const [];

  @override
  Future<bool> initialize({
    required ValueChanged<String> onStatus,
    required ValueChanged<String> onError,
  }) async {
    fail = onError;
    return true;
  }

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

  void hear(String words, {bool isFinal = true, List<String>? alternates}) =>
      _onResult!(words, isFinal: isFinal, alternates: alternates ?? [words]);

  @override
  Future<void> stopListening() async {}

  @override
  Future<void> cancelListening() async {}
}

void main() {
  late FinanceProvider provider;
  late _FakeEar ear;

  Future<void> settle(WidgetTester tester, [int ms = 400]) async {
    await tester.pump();
    await tester.pump(Duration(milliseconds: ms));
  }

  Future<void> open(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    provider = FinanceProvider();
    await provider.initialize();
    ear = _FakeEar();
    await tester.pumpWidget(
      ChangeNotifierProvider<FinanceProvider>.value(
        value: provider,
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () =>
                    VoiceExpensePage.open(context, speechClient: ear),
                child: const Text('Buka'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Buka'));
    await settle(tester);
  }

  testWidgets('satu kalimat bisa menyimpan beberapa transaksi', (tester) async {
    await open(tester);
    final before = provider.transactions.length;
    ear.hear('kemarin kopi 20 ribu sama bensin 50 ribu pakai tunai');
    await settle(tester);

    expect(find.text('Terdengar 2 transaksi, cek dulu ya'), findsOneWidget);
    expect(find.text('Simpan 2 transaksi'), findsOneWidget);
    await tester.tap(find.text('Simpan 2 transaksi'));
    await settle(tester);

    expect(provider.transactions.length, before + 2);
    final saved = provider.transactions
        .where((t) => t.note?.contains('sama bensin') ?? false)
        .toList();
    expect({for (final t in saved) t.title}, {'Kopi', 'Bensin'});
    expect(saved.fold(0.0, (sum, t) => sum + t.amount), 70000);
    final yesterday = DateTime.now().subtract(const Duration(days: 1)).day;
    expect(saved.every((t) => t.occurredAt.day == yesterday), isTrue);
    expect(find.text('2 Pengeluaran Dicatat'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('transaksi yang salah dengar bisa dihapus dari daftar', (
    tester,
  ) async {
    await open(tester);
    ear.hear('kopi 20 ribu sama bensin 50 ribu');
    await settle(tester);
    await tester.tap(find.byTooltip('Hapus dari daftar').first);
    await settle(tester);
    expect(find.text('Simpan Rp 50.000'), findsOneWidget);
    expect(find.byTooltip('Hapus dari daftar'), findsNothing);
  });

  testWidgets('menanyakan nominal sekali lalu menggabungkan jawabannya', (
    tester,
  ) async {
    await open(tester);
    expect(ear.sessions, 1);
    ear.hear('kopi kenangan');
    await tester.pump();
    expect(find.text('Berapa nominalnya?'), findsOneWidget);
    await settle(tester, 600);
    expect(ear.sessions, 2);

    ear.hear('dua puluh delapan ribu');
    await settle(tester);
    expect(find.text('Simpan Rp 28.000'), findsOneWidget);
    expect(find.text('Kopi Kenangan'), findsOneWidget);
    expect(ear.sessions, 2);
  });

  testWidgets('nominal lain yang terdengar tinggal dipilih', (tester) async {
    await open(tester);
    ear.hear('bakso 15 ribu', alternates: ['bakso 15 ribu', 'bakso 50 ribu']);
    await settle(tester);
    expect(find.text('Bukan ini nominalnya? Pilih:'), findsOneWidget);
    await tester.tap(find.text('Rp 50.000'));
    await settle(tester);
    expect(find.text('Simpan Rp 50.000'), findsOneWidget);
    // Yang tadi masih bisa dipilih lagi.
    expect(find.text('Rp 15.000'), findsOneWidget);
  });

  testWidgets('hemat dari voucher ikut tersimpan', (tester) async {
    await open(tester);
    ear.hear('makan 50 ribu pakai voucher 20 ribu');
    await settle(tester);
    await tester.ensureVisible(find.text('Hemat dari voucher'));
    await tester.tap(find.text('Simpan Rp 30.000'));
    await settle(tester);
    final saved = provider.transactions.first;
    expect((saved.amount, saved.discountAmount), (30000, 20000));
    expect(saved.type, TransactionType.expense);
  });

  testWidgets('alasan mikrofon berhenti disebut dengan jelas', (tester) async {
    await open(tester);
    ear.fail('error_network');
    await settle(tester);
    expect(find.textContaining('Koneksi sedang terganggu'), findsOneWidget);
    await tester.tap(find.byTooltip('Mulai bicara'));
    await settle(tester);
    ear.fail('error_no_match');
    await settle(tester);
    expect(find.textContaining('Belum terdengar'), findsOneWidget);
  });

  testWidgets('kategori yang dibetulkan diingat untuk ucapan berikutnya', (
    tester,
  ) async {
    await open(tester);
    await provider.addTransaction(
      walletId: provider.wallets.first.id,
      title: 'Pakan Kucing',
      categoryId: 'groceries',
      type: TransactionType.expense,
      amount: 40000,
    );
    expect(provider.spokenHabits.first, (
      title: 'Pakan Kucing',
      categoryId: 'groceries',
      isIncome: false,
    ));
    await tester.tap(find.byTooltip('Berhenti merekam'));
    await settle(tester);
    await tester.tap(find.byTooltip('Mulai bicara'));
    await settle(tester);
    expect(ear.phrases, contains('Pakan Kucing'));
    ear.hear('pakan kuching 45 ribu');
    await settle(tester);
    await tester.tap(find.text('Simpan Rp 45.000'));
    await settle(tester);
    expect(provider.transactions.first.title, 'Pakan Kucing');
    expect(provider.transactions.first.categoryId, 'groceries');
  });
}
