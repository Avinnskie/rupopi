import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/sound_feedback_service.dart';
import 'package:sakuflow/src/lib/product_analytics.dart';
import 'package:sakuflow/src/lib/voice_hints.dart';
import 'package:sakuflow/src/lib/voice_speech_service.dart';
import 'package:sakuflow/src/lib/voice_transaction_parser.dart';

import '../../data/category_catalog.dart';
import '../../data/cloud_sender.dart';
import '../../data/transaction_model.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/finance_provider.dart';
import 'success_confirmation_overlay.dart';

/// Mencatat pengeluaran, pemasukan, atau top up dengan berbicara biasa dalam
/// bahasa Indonesia. Satu kalimat boleh berisi beberapa transaksi.
class VoiceExpensePage extends StatefulWidget {
  const VoiceExpensePage({
    super.key,
    this.initialWalletId,
    this.speechClient,
    this.parser = const LocalIndonesianVoiceParser(),
    this.autoStart = true,
  });

  final String? initialWalletId;
  final VoiceSpeechClient? speechClient;
  final VoiceExpenseParser parser;
  final bool autoStart;

  static Future<void> open(
    BuildContext context, {
    String? initialWalletId,
    VoiceSpeechClient? speechClient,
    VoiceExpenseParser parser = const LocalIndonesianVoiceParser(),
    bool autoStart = true,
  }) => SakuPage.open<void>(
    context,
    (_) => VoiceExpensePage(
      initialWalletId: initialWalletId,
      speechClient: speechClient,
      parser: parser,
      autoStart: autoStart,
    ),
  );

  /// Menggantikan halaman Catat, supaya tombol kembali tidak melewati dua
  /// halaman isian.
  static Future<void> replace(
    BuildContext context, {
    String? initialWalletId,
  }) => SakuPage.replace<void>(
    context,
    (_) => VoiceExpensePage(initialWalletId: initialWalletId),
  );

  @override
  State<VoiceExpensePage> createState() => _VoiceExpensePageState();
}

class _VoiceExpensePageState extends State<VoiceExpensePage>
    with SingleTickerProviderStateMixin {
  static const List<String> _examplePhrases = [
    'Kopi susu 18 ribu pakai e-wallet',
    'Kemarin makan siang 35 ribu tunai',
    'Bensin 50 ribu terus parkir 2 ribu',
    'Top up DANA 100 ribu dari tunai',
    'Gaji 5 juta masuk rekening',
  ];

  late final VoiceSpeechClient _speechClient;
  late final AnimationController _voiceMotionCtrl;
  final RupiMascotController _mascotCtrl = RupiMascotController();
  final TextEditingController _transcriptCtrl = TextEditingController();
  final TextEditingController _amountCtrl = TextEditingController();
  final TextEditingController _titleCtrl = TextEditingController();

  bool _isListening = false;
  bool _speechUnavailable = false;
  bool _saving = false;
  double _soundLevel = 0.0;
  String? _statusHint;
  String? _formError;

  /// Semua transaksi yang terdengar. Formulir menampilkan yang ke-[_index].
  List<ParsedVoiceTransaction> _drafts = const [_emptyDraft];
  int _index = 0;

  /// Hasil sebelum mikrofon dinyalakan lagi, untuk digabung dengan susulannya.
  VoiceReading? _carried;
  bool _askedForAmount = false;
  Timer? _askTimer;
  int _parseRequestSeq = 0;

  static const _emptyDraft = ParsedVoiceTransaction(
    rawTranscript: '',
    type: TransactionType.expense,
    amount: 0,
    title: '',
    categoryId: 'food',
    confidence: 0,
  );

  ParsedVoiceTransaction get _draft => _drafts[_index];
  TransactionType get _type => _draft.type;
  bool get _hasSeveral => _drafts.length > 1;

  void _editDraft(ParsedVoiceTransaction next) =>
      _drafts = [..._drafts]..[_index] = next;

  @override
  void initState() {
    super.initState();
    _speechClient = widget.speechClient ?? DeviceVoiceSpeechClient();
    _voiceMotionCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _drafts = [_withWallets(_emptyDraft)]);
      if (widget.autoStart) _startListening();
    });
  }

  @override
  void dispose() {
    _askTimer?.cancel();
    _speechClient.cancelListening();
    _voiceMotionCtrl.dispose();
    _mascotCtrl.dispose();
    _transcriptCtrl.dispose();
    _amountCtrl.dispose();
    _titleCtrl.dispose();
    super.dispose();
  }

  void _syncListeningAnimation(bool active) {
    if (active) {
      if (!_voiceMotionCtrl.isAnimating) {
        _voiceMotionCtrl.repeat();
      }
    } else if (_voiceMotionCtrl.isAnimating) {
      _voiceMotionCtrl.stop();
      _voiceMotionCtrl.reset();
    }
  }

  String? get _defaultWalletId => widget.initialWalletId;

  /// Mengisi dompet yang belum disebut supaya pilihannya selalu sah.
  ParsedVoiceTransaction _withWallets(ParsedVoiceTransaction draft) {
    final wallets = context.read<FinanceProvider>().wallets;
    if (wallets.isEmpty) return draft;
    final source = draft.sourceWalletId ?? _defaultWalletId ?? wallets.first.id;
    var target = draft.destinationWalletId;
    if (target == null || target == source) {
      target = wallets.where((w) => w.id != source).firstOrNull?.id;
    }
    return draft.copyWith(sourceWalletId: source, destinationWalletId: target);
  }

  double get _currentAmount =>
      SakuFormatters.parseRupiahInput(_amountCtrl.text);

  bool get _hasTranscript => _transcriptCtrl.text.trim().isNotEmpty;

  bool get _showReviewSection => _hasTranscript || _currentAmount > 0;

  Future<void> _toggleListening() async {
    SoundFeedbackService.hapticTick();
    _askTimer?.cancel();
    if (_isListening) {
      await _stopListening();
    } else {
      _askedForAmount = false;
      await _startListening();
    }
  }

  Future<void> _startListening({String prompt = 'Mendengarkan...'}) async {
    if (!mounted) return;
    setState(() {
      _formError = null;
      _statusHint = 'Menyiapkan mikrofon...';
      _carried = _hasTranscript
          ? VoiceReading(
              transcript: _transcriptCtrl.text.trim(),
              items: _drafts,
            )
          : null;
    });

    final ready = await _speechClient.initialize(
      onStatus: _handleSpeechStatus,
      onError: _handleSpeechError,
    );
    if (!mounted) return;
    if (!ready) {
      if (!_speechUnavailable) _handleSpeechError('init_failed');
      return;
    }

    final provider = context.read<FinanceProvider>();
    final started = await _speechClient.startListening(
      phrases: VoiceHints.phrases(
        provider.recordWallets,
        provider.spokenHabits,
      ),
      pauseAfter: (_) => _soundsComplete
          ? const Duration(milliseconds: 2000)
          : const Duration(milliseconds: 3800),
      onResult: (words, {required isFinal, alternates}) {
        if (!mounted) return;
        _hear(words, alternates: isFinal ? alternates ?? const [] : null);
        if (isFinal) _finishListening();
      },
      onSoundLevel: (level) {
        if (!mounted || !_isListening) return;
        setState(() => _soundLevel = level);
      },
    );

    if (!mounted) return;
    if (!started) {
      _handleSpeechError('error_busy');
      return;
    }

    // Tanpa bunyi: suara apa pun di sini ikut terekam mikrofon.
    SoundFeedbackService.hapticTick();
    _mascotCtrl.jump();
    _syncListeningAnimation(true);
    setState(() {
      _isListening = true;
      _speechUnavailable = false;
      _statusHint = prompt;
    });
  }

  /// Nominalnya sudah lengkap, jadi tidak perlu menunggu lama.
  bool get _soundsComplete =>
      _drafts.every((d) => d.hasAmount && !d.isAmountGuess);

  Future<void> _stopListening() async {
    // Dihentikan sendiri, jadi jangan bertanya lagi.
    _askedForAmount = true;
    await _speechClient.stopListening();
    if (!mounted) return;
    _rest(
      _currentAmount > 0
          ? 'Siap disimpan, cek dulu ya'
          : 'Ketuk mikrofon lalu sebutkan transaksimu',
    );
  }

  void _rest(String hint) {
    _syncListeningAnimation(false);
    setState(() {
      _isListening = false;
      _soundLevel = 0;
      _statusHint = hint;
    });
  }

  void _finishListening() {
    if (_drafts.any((d) => d.hasAmount)) {
      _rest(
        _hasSeveral
            ? 'Terdengar ${_drafts.length} transaksi, cek dulu ya'
            : _draft.isAmountGuess
            ? 'Pastikan nominalnya sudah benar ya'
            : 'Siap disimpan, cek dulu ya',
      );
      return;
    }
    if (_askedForAmount) {
      _rest('Sebutkan atau ketik nominalnya ya');
      return;
    }
    // Belum ada nominal: tanyakan sekali, tanpa perlu mengetuk lagi.
    _askedForAmount = true;
    _rest('Berapa nominalnya?');
    _askTimer = Timer(const Duration(milliseconds: 450), () {
      if (!mounted || _isListening || _currentAmount > 0) return;
      _startListening(prompt: 'Berapa nominalnya?');
    });
  }

  void _handleSpeechStatus(String status) {
    if (!mounted || !_isListening) return;
    if (status == 'done' || status == 'notListening') {
      _rest(
        _currentAmount > 0
            ? 'Siap disimpan, cek dulu ya'
            : 'Ketuk mikrofon untuk bicara lagi',
      );
    }
  }

  void _handleSpeechError(String errorMsg) {
    if (!mounted) return;
    final issue = VoiceIssue.fromCode(errorMsg);
    _speechUnavailable = issue != VoiceIssue.notHeard;
    _rest(switch (issue) {
      _ when _currentAmount > 0 => 'Siap disimpan, cek dulu ya',
      VoiceIssue.notHeard when _hasTranscript =>
        'Sebutkan atau ketik nominalnya ya',
      VoiceIssue.notHeard => 'Belum terdengar, coba bicara lebih dekat ya',
      VoiceIssue.noPermission =>
        'Izin mikrofon belum aktif. Nyalakan di pengaturan ponsel, atau ketik di bawah',
      VoiceIssue.offline =>
        'Koneksi sedang terganggu. Coba lagi, atau ketik di bawah',
      VoiceIssue.noLanguage =>
        'Ponsel ini belum punya pengenal suara bahasa Indonesia. Ketik di bawah dulu ya',
      VoiceIssue.unavailable =>
        'Mikrofon belum bisa dipakai. Coba lagi, atau ketik di bawah',
    });
  }

  /// Memahami yang terdengar. [alternates] adalah semua kemungkinan dari
  /// ponsel, dan yang paling masuk akal yang dipakai.
  Future<void> _hear(
    String words, {
    List<String>? alternates,
    bool typed = false,
  }) async {
    final provider = context.read<FinanceProvider>();
    // Dompet bersama hanya ikut kalau namanya disebut, supaya "tunai" tetap
    // berarti uang tunai sendiri.
    final heard = [words, ...?alternates].join(' ').toLowerCase();
    final wallets = [
      for (final w in provider.recordWallets)
        if (!w.isShared || heard.contains(w.name.toLowerCase())) w,
    ];
    final seq = ++_parseRequestSeq;

    VoiceReading reading;
    final parser = widget.parser;
    if (parser is LocalIndonesianVoiceParser) {
      final habits = provider.spokenHabits;
      reading = parser.hear(
        [words, ...?alternates],
        wallets: wallets,
        defaultWalletId: _defaultWalletId,
        habits: habits,
      );
      final carried = _carried;
      if (!typed && carried != null) {
        reading = parser.followUp(
          carried,
          reading,
          wallets: wallets,
          defaultWalletId: _defaultWalletId,
          habits: habits,
        );
      }
    } else {
      final parsed = await parser.parse(
        words,
        wallets: wallets,
        defaultWalletId: _defaultWalletId,
      );
      reading = VoiceReading(transcript: words, items: [parsed]);
    }
    if (!mounted || seq != _parseRequestSeq) return;

    setState(() {
      _formError = null;
      if (!typed) _setText(_transcriptCtrl, reading.transcript);
      _drafts = [for (final item in reading.items) _withWallets(item)];
      _index = 0;
      _showDraft();
    });
    if (alternates != null && reading.hasAmount) {
      _mascotCtrl.celebrate();
    }
  }

  void _onTranscriptTyped(String text) {
    _askTimer?.cancel();
    if (_isListening) {
      _speechClient.cancelListening();
      _rest('Mikrofon berhenti selama kamu mengetik');
    }
    _hear(text, typed: true);
  }

  static void _setText(TextEditingController controller, String text) {
    if (controller.text == text) return;
    controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  /// Menyalin transaksi yang dipilih ke isian formulir.
  void _showDraft() {
    _setText(
      _amountCtrl,
      _draft.hasAmount ? SakuFormatters.formatPlainNumber(_draft.amount) : '',
    );
    _setText(_titleCtrl, _draft.title);
  }

  void _selectDraft(int index) {
    if (index == _index) return;
    SoundFeedbackService.hapticTick();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _formError = null;
      _index = index;
      _showDraft();
    });
  }

  void _removeDraft(int index) {
    SoundFeedbackService.hapticTick();
    setState(() {
      _formError = null;
      _drafts = [..._drafts]..removeAt(index);
      if (_index >= _drafts.length || _index > index) _index--;
      _showDraft();
    });
  }

  void _setAmount(double amount) {
    SoundFeedbackService.hapticTick();
    setState(() {
      _formError = null;
      _editDraft(
        _draft.copyWith(
          amount: amount,
          isAmountGuess: false,
          // Pilihan sebelumnya tetap bisa dikembalikan.
          otherAmounts: [
            _draft.amount,
            ..._draft.otherAmounts.where((v) => v != amount),
          ],
        ),
      );
      _showDraft();
    });
  }

  void _onAmountTyped() => setState(() {
    _formError = null;
    _editDraft(
      _draft.copyWith(
        amount: _currentAmount,
        isAmountGuess: false,
        otherAmounts: const [],
      ),
    );
  });

  void _clearTranscript() {
    SoundFeedbackService.hapticTick();
    _askTimer?.cancel();
    setState(() {
      _transcriptCtrl.clear();
      _amountCtrl.clear();
      _titleCtrl.clear();
      _carried = null;
      _drafts = [_withWallets(_emptyDraft)];
      _index = 0;
      _askedForAmount = false;
      _formError = null;
      _statusHint = _isListening
          ? 'Mendengarkan...'
          : 'Ketuk mikrofon lalu sebutkan transaksimu';
    });
  }

  void _selectType(TransactionType next) {
    var categoryId = _draft.categoryId;
    if (next == TransactionType.income &&
        !CategoryCatalog.incomeCategories.any((c) => c.id == categoryId)) {
      categoryId = 'salary';
    }
    if (next == TransactionType.expense &&
        !CategoryCatalog.expenseCategories.any((c) => c.id == categoryId)) {
      categoryId = 'food';
    }
    setState(() {
      _formError = null;
      _editDraft(
        _withWallets(_draft.copyWith(type: next, categoryId: categoryId)),
      );
    });
  }

  void _selectSourceWallet(String walletId) => setState(() {
    final previous = _draft.sourceWalletId;
    final swaps =
        _type == TransactionType.transfer &&
        _draft.destinationWalletId == walletId;
    _editDraft(
      _draft.copyWith(
        sourceWalletId: walletId,
        destinationWalletId: swaps ? previous : null,
        hasOwnWallet: true,
        forgetMissingWallet: true,
      ),
    );
  });

  void _selectDestinationWallet(String walletId) => setState(() {
    final previous = _draft.destinationWalletId;
    final swaps = _draft.sourceWalletId == walletId;
    _editDraft(
      _draft.copyWith(
        destinationWalletId: walletId,
        sourceWalletId: swaps ? previous : null,
        forgetMissingWallet: true,
      ),
    );
  });

  Future<void> _pickDate() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final now = DateTime.now();
    final current = _draft.occurredAt ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2020),
      lastDate: now,
    );
    if (picked == null || !mounted) return;
    final when = DateTime(
      picked.year,
      picked.month,
      picked.day,
      current.hour,
      current.minute,
    );
    setState(
      () => _editDraft(
        _draft.copyWith(occurredAt: when.isAfter(now) ? now : when),
      ),
    );
  }

  /// Yang membuat satu transaksi belum bisa disimpan: judul dan penjelasannya.
  (String, String)? _problemWith(ParsedVoiceTransaction draft) {
    if (!draft.hasAmount) {
      return (
        'Nominal perlu diisi',
        'Contoh: "Kopi 25rb" atau ubah nominal di atas.',
      );
    }
    final byId = context.read<FinanceProvider>().walletsById;
    final source = byId[draft.sourceWalletId];
    if (source == null) {
      return ('Dompet perlu dipilih', 'Belum ada dompet yang tersedia.');
    }
    if (source.isFrozen) {
      return (
        'Dompet sedang dibekukan',
        'Dompet ${source.name} sedang dibekukan. Aktifkan dulu.',
      );
    }
    if (draft.type != TransactionType.transfer) return null;
    final target = byId[draft.destinationWalletId];
    if (target == null || target.id == source.id) {
      return (
        'Dompet tujuan sama',
        'Pilih dompet asal dan tujuan yang berbeda untuk Top Up.',
      );
    }
    if (target.isFrozen) {
      return (
        'Dompet tujuan dibekukan',
        'Dompet ${target.name} sedang dibekukan. Aktifkan dulu.',
      );
    }
    return null;
  }

  String _titleOf(ParsedVoiceTransaction draft) {
    final title = draft.title.trim();
    if (title.isNotEmpty) return title;
    if (draft.type != TransactionType.transfer) {
      return CategoryCatalog.byId(draft.categoryId).label;
    }
    final byId = context.read<FinanceProvider>().walletsById;
    return 'Top Up ${byId[draft.destinationWalletId]?.name ?? 'Saldo'}';
  }

  Future<void> _submit() async {
    if (_saving) return;
    _askTimer?.cancel();
    if (_isListening) {
      await _speechClient.cancelListening();
      if (!mounted) return;
      _rest('Siap disimpan, cek dulu ya');
    }

    for (final (i, draft) in _drafts.indexed) {
      final problem = _problemWith(draft);
      if (problem == null) continue;
      setState(() {
        _index = i;
        _showDraft();
        _formError = draft.hasAmount
            ? problem.$2
            : 'Sebutkan atau isi nominalnya dulu ya.';
      });
      SakuToast.warning(context, title: problem.$1, subtitle: problem.$2);
      return;
    }

    final provider = context.read<FinanceProvider>();
    final transcript = _transcriptCtrl.text.trim();
    final saved = [for (final d in _drafts) d.copyWith(title: _titleOf(d))];
    setState(() {
      _saving = true;
      _formError = null;
    });
    try {
      for (final draft in saved) {
        final isTransfer = draft.type == TransactionType.transfer;
        await provider.addTransaction(
          walletId: draft.sourceWalletId!,
          destinationWalletId: isTransfer ? draft.destinationWalletId : null,
          title: draft.title,
          categoryId: isTransfer ? 'other_expense' : draft.categoryId,
          type: draft.type,
          amount: draft.amount,
          discountAmount: draft.type == TransactionType.expense
              ? draft.discountAmount
              : 0,
          occurredAt: draft.occurredAt,
          recordingMethod: RecordingMethod.voice,
          note: transcript.isNotEmpty
              ? 'Dicatat lewat suara: "$transcript"'
              : 'Dicatat lewat suara',
        );
      }
      ProductAnalytics.instance.log(
        ProductEvent.voiceRecordingCompleted(
          outcome: AnalyticsOutcome.success,
          elapsed: const Duration(seconds: 15),
        ),
      );
    } on SaveFailure catch (failure) {
      if (!mounted) return;
      setState(() => _formError = failure.message);
      return;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    if (!mounted) return;

    final (amount, title, subtitle, isPositive) = _confirmation(saved);
    final nav = Navigator.of(context);
    nav.pop();
    SuccessConfirmationOverlay.show(
      nav.context,
      amount: amount,
      title: title,
      subtitle: subtitle,
      isPositive: isPositive,
    );
  }

  (double, String, String, bool?) _confirmation(
    List<ParsedVoiceTransaction> saved,
  ) {
    final byId = context.read<FinanceProvider>().walletsById;
    String wallet(String? id) => byId[id]?.name ?? 'Dompet';

    if (saved.length == 1) {
      final only = saved.first;
      final source = wallet(only.sourceWalletId);
      final hemat = only.discountAmount > 0
          ? ' - Hemat ${SakuFormatters.compactRupiah(only.discountAmount)}'
          : '';
      return switch (only.type) {
        TransactionType.income => (
          only.amount,
          'Pemasukan Dicatat',
          '${only.title} - $source',
          true,
        ),
        TransactionType.transfer => (
          only.amount,
          'Top Up Dicatat',
          '$source → ${wallet(only.destinationWalletId)}',
          null,
        ),
        _ => (
          only.amount,
          'Pengeluaran Dicatat',
          '${only.title} - $source$hemat',
          false,
        ),
      };
    }

    final titles = saved.map((d) => d.title).join(', ');
    final net = saved.fold(
      0.0,
      (sum, d) =>
          d.type == TransactionType.income ? sum + d.amount : sum - d.amount,
    );
    final kinds = saved.map((d) => d.type).toSet();
    final label = kinds.length > 1
        ? 'Transaksi'
        : kinds.first == TransactionType.income
        ? 'Pemasukan'
        : 'Pengeluaran';
    return (net.abs(), '${saved.length} $label Dicatat', titles, net > 0);
  }

  RupiMood get _mascotMood {
    if (_isListening) return RupiMood.celebrating;
    if (_speechUnavailable && !_hasTranscript) return RupiMood.cautious;
    return RupiMood.happy;
  }

  String get _resolvedStatusText {
    if (_statusHint != null && _statusHint!.isNotEmpty) return _statusHint!;
    if (_isListening) return 'Mendengarkan...';
    if (_currentAmount > 0) return 'Siap disimpan, cek dulu ya';
    return 'Ketuk mikrofon lalu sebutkan transaksimu';
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final wallets = provider.recordWallets;
    final categories = _type == TransactionType.income
        ? CategoryCatalog.incomeCategories
        : CategoryCatalog.expenseCategories;
    final hasAmount = _currentAmount > 0;

    return SakuPage(
      title: 'Catat Suara',
      footer: _buildFooter(hasAmount),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Mascot + Expressive Organic Acoustic Halo Stage
          Center(
            child: GestureDetector(
              onTap: _toggleListening,
              child: AnimatedBuilder(
                animation: _voiceMotionCtrl,
                builder: (context, _) {
                  final phase = _voiceMotionCtrl.value;
                  final earLift = _isListening
                      ? (0.25 +
                                0.35 * math.sin(phase * math.pi * 2) +
                                _soundLevel * 0.45)
                            .clamp(-1.0, 1.0)
                      : 0.0;
                  return VoiceWaveHalo(
                    isListening: _isListening,
                    soundLevel: _soundLevel,
                    size: 168,
                    child: RupiInteractiveMascot(
                      width: 96,
                      height: 96,
                      mood: _mascotMood,
                      isStarry: hasAmount && !_isListening,
                      interactive: false,
                      enableSound: false,
                      externalPhase: _isListening ? phase : 0.0,
                      externalEarLift: earLift,
                      controller: _mascotCtrl,
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: _isListening
                  ? AnimatedBuilder(
                      key: const ValueKey('listening_pill'),
                      animation: _voiceMotionCtrl,
                      builder: (context, _) {
                        final pulse =
                            0.45 +
                            0.55 *
                                math
                                    .sin(_voiceMotionCtrl.value * math.pi * 2)
                                    .abs();
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: SakuColors.limeSoft,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: SakuColors.limeDeep.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: SakuColors.limeDeep.withValues(
                                    alpha: pulse,
                                  ),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 7),
                              Flexible(
                                child: Text(
                                  _isListening
                                      ? _resolvedStatusText
                                      : 'Mendengarkan...',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: SakuColors.ink,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    )
                  : Text(
                      _resolvedStatusText,
                      key: const ValueKey('idle_hint'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: SakuColors.inkMuted,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 14),

          // Live editable transcript box
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            decoration: BoxDecoration(
              color: SakuColors.softSurface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: _isListening ? SakuColors.ink : SakuColors.border,
                width: _isListening ? 1.4 : 1,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(
                  _isListening
                      ? Icons.graphic_eq_rounded
                      : Icons.format_quote_rounded,
                  size: 18,
                  color: _isListening ? SakuColors.ink : SakuColors.inkMuted,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _transcriptCtrl,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.done,
                    onChanged: _onTranscriptTyped,
                    style: const TextStyle(
                      color: SakuColors.ink,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                    ),
                    decoration: const InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                      hintText: 'Contoh: "Kopi susu 18 ribu e-wallet"',
                      hintStyle: TextStyle(
                        color: SakuColors.inkMuted,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
                if (_hasTranscript)
                  IconButton(
                    tooltip: 'Hapus teks',
                    onPressed: _clearTranscript,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    padding: EdgeInsets.zero,
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 17,
                      color: SakuColors.inkMuted,
                    ),
                  ),
              ],
            ),
          ),

          // Example suggestion chips when empty
          if (!_showReviewSection) ...[
            const SizedBox(height: 14),
            const Text(
              'Coba ucapkan seperti ini',
              style: TextStyle(
                color: SakuColors.inkMuted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _examplePhrases.map((phrase) {
                return BouncyTap(
                  onTap: () {
                    _askTimer?.cancel();
                    _hear(phrase, alternates: const []);
                    setState(() {
                      _statusHint = 'Siap disimpan, cek dulu ya';
                    });
                  },
                  scaleDown: 0.96,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: SakuColors.surface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: SakuColors.border),
                    ),
                    child: Text(
                      '"$phrase"',
                      style: const TextStyle(
                        color: SakuColors.ink,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],

          // Instant Parsed Minimalist Preview & Quick Edit
          if (_showReviewSection) ...[
            if (_hasSeveral) ...[
              const SizedBox(height: 16),
              _HeardList(
                drafts: _drafts,
                selected: _index,
                onSelected: _selectDraft,
                onRemoved: _removeDraft,
              ),
            ],
            const SizedBox(height: 20),
            SegmentedPill<TransactionType>(
              selected: _type,
              onChanged: _selectType,
              items: const [
                (value: TransactionType.expense, label: 'Pengeluaran'),
                (value: TransactionType.income, label: 'Pemasukan'),
                (value: TransactionType.transfer, label: 'Top Up'),
              ],
            ),
            const SizedBox(height: 20),
            AmountField(
              controller: _amountCtrl,
              label: 'Nominal',
              onChanged: _onAmountTyped,
            ),
            if (!_isListening)
              _AmountDoubt(draft: _draft, onSelected: _setAmount),
            const SizedBox(height: 18),

            // Hairline grouped detail card
            Container(
              decoration: BoxDecoration(
                color: SakuColors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: SakuColors.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title field
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 15,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.notes_rounded,
                          size: 18,
                          color: SakuColors.inkMuted,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _titleCtrl,
                            onChanged: (text) =>
                                _editDraft(_draft.copyWith(title: text)),
                            textCapitalization: TextCapitalization.sentences,
                            style: const TextStyle(
                              color: SakuColors.ink,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                            decoration: const InputDecoration(
                              isDense: true,
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.zero,
                              hintText: 'Nama transaksi',
                              hintStyle: TextStyle(
                                color: SakuColors.inkMuted,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: SakuColors.border),

                  // Wallet selector(s)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 13, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _type == TransactionType.transfer
                              ? 'Dari dompet'
                              : 'Dompet',
                          style: const TextStyle(
                            color: SakuColors.inkMuted,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        WalletChoiceStrip(
                          bleed: 16,
                          wallets: wallets,
                          selectedId: _draft.sourceWalletId,
                          onSelected: _selectSourceWallet,
                        ),
                        if (_draft.missingWallet != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            '${_draft.missingWallet} belum ada di dompetmu. '
                            'Pilih dompet yang dipakai ya.',
                            style: const TextStyle(
                              color: SakuColors.warning,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              height: 1.35,
                            ),
                          ),
                        ],
                        if (_type == TransactionType.transfer &&
                            wallets.length > 1) ...[
                          const SizedBox(height: 12),
                          const Text(
                            'Ke dompet (tujuan)',
                            style: TextStyle(
                              color: SakuColors.inkMuted,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          WalletChoiceStrip(
                            bleed: 16,
                            wallets: wallets,
                            selectedId: _draft.destinationWalletId,
                            onSelected: _selectDestinationWallet,
                          ),
                        ],
                      ],
                    ),
                  ),

                  // Category selector for expense/income
                  if (_type != TransactionType.transfer) ...[
                    const Divider(height: 1, color: SakuColors.border),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 13, 16, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Kategori',
                            style: TextStyle(
                              color: SakuColors.inkMuted,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          CategoryChoiceStrip(
                            bleed: 16,
                            categories: categories,
                            selectedId: _draft.categoryId,
                            onSelected: (id) => setState(
                              () => _editDraft(_draft.copyWith(categoryId: id)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (_type == TransactionType.expense &&
                      _draft.discountAmount > 0) ...[
                    const Divider(height: 1, color: SakuColors.border),
                    _DiscountRow(
                      amount: _draft.discountAmount,
                      onRemoved: () => setState(
                        () => _editDraft(_draft.copyWith(discountAmount: 0)),
                      ),
                    ),
                  ],
                  const Divider(height: 1, color: SakuColors.border),
                  Material(
                    type: MaterialType.transparency,
                    child: FormValueRow(
                      icon: Icons.event_rounded,
                      label: 'Tanggal',
                      value: _draft.occurredAt == null
                          ? 'Hari ini'
                          : SakuFormatters.relativeDay(_draft.occurredAt!),
                      onTap: _pickDate,
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (_formError != null) ...[
            const SizedBox(height: 12),
            FormValidationBanner(message: _formError),
          ],
        ],
      ),
    );
  }

  Widget _buildFooter(bool hasAmount) {
    return Row(
      children: [
        VoiceMicPulseButton(
          isListening: _isListening,
          hasAmount: hasAmount,
          soundLevel: _soundLevel,
          onTap: _toggleListening,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: BouncyTap(
            onTap: _saving ? null : _submit,
            scaleDown: 0.97,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              height: 52,
              decoration: BoxDecoration(
                color: hasAmount ? SakuColors.inkFill : SakuColors.softSurface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: hasAmount ? SakuColors.ink : SakuColors.border,
                ),
              ),
              alignment: Alignment.center,
              child: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      _hasSeveral
                          ? 'Simpan ${_drafts.length} transaksi'
                          : hasAmount
                          ? 'Simpan ${SakuFormatters.rupiah(_currentAmount)}'
                          : 'Simpan',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: hasAmount ? Colors.white : SakuColors.inkMuted,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Daftar transaksi saat satu kalimat menyebut lebih dari satu.
class _HeardList extends StatelessWidget {
  const _HeardList({
    required this.drafts,
    required this.selected,
    required this.onSelected,
    required this.onRemoved,
  });

  final List<ParsedVoiceTransaction> drafts;
  final int selected;
  final ValueChanged<int> onSelected;
  final ValueChanged<int> onRemoved;

  @override
  Widget build(BuildContext context) {
    return FormGroup(
      indent: 62,
      children: [
        for (final (i, draft) in drafts.indexed)
          Semantics(
            button: true,
            selected: i == selected,
            child: InkWell(
              onTap: () => onSelected(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                // Bening, supaya lengkung garis tepinya tidak tertutup.
                color: SakuColors.rupiSoft.withValues(
                  alpha: i == selected ? 1 : 0,
                ),
                padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                child: _row(i, draft),
              ),
            ),
          ),
      ],
    );
  }

  Widget _row(int index, ParsedVoiceTransaction draft) {
    final category = CategoryCatalog.byId(draft.categoryId);
    final isIncome = draft.type == TransactionType.income;
    return Row(
      children: [
        CategoryAvatar(
          icon: category.icon,
          color: category.color,
          assetPath: category.assetPath,
          size: 34,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                draft.title.trim().isEmpty ? category.label : draft.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: SakuColors.ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                draft.hasAmount
                    ? '${isIncome ? '+' : ''}'
                          '${SakuFormatters.rupiah(draft.amount)}'
                    : 'Nominal belum ada',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: !draft.hasAmount
                      ? SakuColors.warning
                      : isIncome
                      ? SakuColors.positive
                      : SakuColors.inkSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Hapus dari daftar',
          onPressed: () => onRemoved(index),
          icon: const Icon(
            Icons.close_rounded,
            size: 18,
            color: SakuColors.inkMuted,
          ),
        ),
      ],
    );
  }
}

/// Muncul hanya kalau nominalnya belum pasti: tidak menyebut "ribu", atau
/// ponsel mendengar kemungkinan angka lain.
class _AmountDoubt extends StatelessWidget {
  const _AmountDoubt({required this.draft, required this.onSelected});

  final ParsedVoiceTransaction draft;
  final ValueChanged<double> onSelected;

  @override
  Widget build(BuildContext context) {
    final choices = draft.otherAmounts.where((v) => v > 0).take(3).toList();
    if (!draft.hasAmount || !draft.isAmountGuess && choices.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        children: [
          Text(
            draft.isAmountGuess
                ? 'Aku baca dalam ribuan. Betulkan kalau bukan ya.'
                : 'Bukan ini nominalnya? Pilih:',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: SakuColors.inkSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (choices.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final choice in choices)
                  ChoicePill(
                    label: SakuFormatters.rupiah(choice),
                    selected: false,
                    onTap: () => onSelected(choice),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _DiscountRow extends StatelessWidget {
  const _DiscountRow({required this.amount, required this.onRemoved});

  final double amount;
  final VoidCallback onRemoved;

  @override
  Widget build(BuildContext context) {
    return FormFieldRow(
      icon: Icons.sell_outlined,
      label: 'Hemat dari voucher',
      trailing: IconButton(
        tooltip: 'Hapus voucher',
        onPressed: onRemoved,
        icon: const Icon(
          Icons.close_rounded,
          size: 18,
          color: SakuColors.inkMuted,
        ),
      ),
      child: Text(
        SakuFormatters.rupiah(amount),
        style: const TextStyle(
          color: SakuColors.positive,
          fontSize: 15.5,
          fontWeight: FontWeight.w700,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
