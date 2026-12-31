import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/quick_voice_host.dart';
import 'package:sakuflow/src/lib/sound_feedback_service.dart';
import 'package:sakuflow/src/lib/voice_hints.dart';
import 'package:sakuflow/src/lib/voice_speech_service.dart';
import 'package:sakuflow/src/lib/voice_transaction_parser.dart';
import 'package:uuid/uuid.dart';

import '../components/atoms/index.dart';
import '../data/category_catalog.dart';
import '../data/quick_log.dart';
import '../data/transaction_model.dart';

/// Catat Suara dari widget: kartu kecil di atas layar utama yang langsung
/// mendengarkan, menyimpan, lalu menutup sendiri.
///
/// Berjalan terpisah dari aplikasinya, lihat `QuickVoiceActivity.kt`. Karena
/// terbuka tanpa PIN, isinya hanya yang baru diucapkan: tidak ada saldo atau
/// catatan lama di sini.
class QuickVoiceApp extends StatelessWidget {
  const QuickVoiceApp({super.key, required this.host, required this.speech});

  final QuickVoiceHost host;
  final VoiceSpeechClient speech;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Rupopi',
    debugShowCheckedModeBanner: false,
    theme: SakuTheme.buildTheme(),
    home: QuickVoiceCard(host: host, speech: speech),
  );
}

enum _Stage {
  preparing,
  listening,

  /// Terdengar, tetapi ada yang perlu dipastikan sebelum disimpan.
  confirming,
  saved,
  canceled,
  problem,

  /// Dompetnya belum diketahui, karena Rupopi belum pernah dibuka atau sudah
  /// keluar akun.
  needsApp,
}

class QuickVoiceCard extends StatefulWidget {
  const QuickVoiceCard({super.key, required this.host, required this.speech});

  final QuickVoiceHost host;
  final VoiceSpeechClient speech;

  @override
  State<QuickVoiceCard> createState() => _QuickVoiceCardState();
}

class _QuickVoiceCardState extends State<QuickVoiceCard>
    with WidgetsBindingObserver {
  static const _parser = LocalIndonesianVoiceParser();
  static const _uuid = Uuid();
  static const _savedFor = Duration(seconds: 5);

  /// Nominal sebesar ini dipastikan dulu, karena salah dengar satu kata saja
  /// akibatnya besar.
  static const _largeAmount = 1000000;

  _Stage _stage = _Stage.preparing;
  QuickVoiceContext _voice = const QuickVoiceContext();

  /// Judul dan penjelasan di kartu, sesuai [_stage].
  String _title = 'Menyiapkan mikrofon...';
  String _message = '';
  String _words = '';
  bool _hasHeard = false;
  double _soundLevel = 0;

  VoiceReading? _reading;

  /// Ucapan sebelum nominalnya ditanyakan, untuk digabung dengan jawabannya.
  VoiceReading? _carried;
  List<ParsedVoiceTransaction> _drafts = const [];
  List<String> _savedIds = const [];
  bool _isLeaving = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_open());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    unawaited(widget.speech.cancelListening());
    super.dispose();
  }

  /// Layar dimatikan atau pindah aplikasi: mikrofonnya jangan tertinggal
  /// menyala.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) unawaited(_leave());
  }

  Future<void> _open() async {
    try {
      _voice = await widget.host.load();
    } catch (_) {
      // Tanpa daftar dompet, pesan di bawah yang muncul.
    }
    if (!mounted) return;
    if (_voice.wallets.isEmpty) {
      _show(
        _Stage.needsApp,
        'Buka Rupopi sekali dulu',
        'Masuk ke akunmu dan siapkan dompetnya. Setelah itu bisa mencatat '
            'dari sini.',
      );
      return;
    }
    await _listen();
  }

  void _show(_Stage stage, String title, [String message = '']) {
    setState(() {
      _stage = stage;
      _title = title;
      _message = message;
      _soundLevel = 0;
    });
  }

  Future<void> _restart() {
    _timer?.cancel();
    _reading = null;
    _carried = null;
    _drafts = const [];
    _savedIds = const [];
    _words = '';
    return _listen();
  }

  Future<void> _listen() async {
    final isFollowUp = _carried != null;
    _hasHeard = false;
    _show(
      _Stage.preparing,
      isFollowUp ? 'Berapa nominalnya?' : 'Menyiapkan mikrofon...',
    );
    final isReady = await widget.speech.initialize(
      onStatus: (_) {},
      onError: _handleIssue,
    );
    if (!mounted || _stage != _Stage.preparing) return;
    if (!isReady) {
      _handleIssue('init_failed');
      return;
    }

    final isListening = await widget.speech.startListening(
      phrases: VoiceHints.phrases(_voice.wallets, _voice.habits),
      // Kalau nominalnya sudah lengkap, tidak perlu menunggu lama.
      pauseAfter: (_) => _soundsComplete
          ? const Duration(milliseconds: 1800)
          : const Duration(milliseconds: 3800),
      onResult: _handleWords,
      onSoundLevel: (level) {
        if (mounted && _stage == _Stage.listening) {
          setState(() => _soundLevel = level);
        }
      },
    );
    if (!mounted || _stage != _Stage.preparing) return;
    if (!isListening) {
      _handleIssue('error_busy');
      return;
    }
    SoundFeedbackService.hapticTick();
    _show(
      _Stage.listening,
      isFollowUp ? 'Berapa nominalnya?' : 'Sebutkan sekarang',
    );
  }

  bool get _soundsComplete =>
      _reading?.items.every((d) => d.hasAmount && !d.isAmountGuess) ?? false;

  Future<void> _finishTalking() async {
    await widget.speech.stopListening();
    // Kalau ada yang terdengar, hasilnya menyusul lewat [_handleWords].
    if (mounted && _stage == _Stage.listening && !_hasHeard) {
      _handleIssue('no_match');
    }
  }

  void _handleWords(
    String words, {
    required bool isFinal,
    List<String>? alternates,
  }) {
    if (!mounted || _stage != _Stage.listening) return;
    var reading = _parser.hear(
      [words, if (isFinal) ...?alternates],
      wallets: _voice.wallets,
      habits: _voice.habits,
    );
    final carried = _carried;
    if (carried != null) {
      reading = _parser.followUp(
        carried,
        reading,
        wallets: _voice.wallets,
        habits: _voice.habits,
      );
    }
    setState(() {
      _hasHeard = true;
      _reading = reading;
      _words = reading.transcript;
    });
    if (isFinal) unawaited(_settle(reading));
  }

  Future<void> _settle(VoiceReading reading) async {
    if (!reading.hasAmount) {
      if (_carried != null) {
        _show(
          _Stage.problem,
          'Nominalnya belum terdengar',
          'Sebut sekalian, misalnya "kopi 18 ribu".',
        );
        return;
      }
      // Ditanyakan sekali, tanpa perlu menyentuh apa pun.
      _carried = reading;
      _show(_Stage.preparing, 'Berapa nominalnya?');
      _timer = Timer(const Duration(milliseconds: 450), () {
        if (mounted) unawaited(_listen());
      });
      return;
    }

    _drafts = [
      for (final draft in reading.items)
        if (draft.hasAmount)
          draft.copyWith(
            sourceWalletId: draft.sourceWalletId ?? _voice.wallets.first.id,
          ),
    ];
    if (_drafts.any(_hasNoTarget)) {
      _show(
        _Stage.problem,
        'Dompet tujuannya belum jelas',
        'Sebut keduanya, misalnya "top up DANA 100 ribu dari tunai".',
      );
      return;
    }
    final doubt = _doubtAbout(reading);
    if (doubt == null) {
      await _save();
    } else {
      _show(_Stage.confirming, 'Sudah benar?', doubt);
    }
  }

  bool _hasNoTarget(ParsedVoiceTransaction draft) =>
      draft.type == TransactionType.transfer &&
      (draft.destinationWalletId == null ||
          draft.destinationWalletId == draft.sourceWalletId);

  /// Alasan untuk bertanya dulu. Null kalau boleh langsung disimpan.
  String? _doubtAbout(VoiceReading reading) {
    final unpriced = reading.items.where((d) => !d.hasAmount).firstOrNull;
    if (unpriced != null) {
      return '"${_titleOf(unpriced)}" belum ada nominalnya, jadi tidak ikut '
          'dicatat.';
    }
    for (final draft in _drafts) {
      if (draft.isAmountGuess) {
        return 'Kata "ribu" tidak terdengar, jadi pastikan nominalnya.';
      }
      final isTransfer = draft.type == TransactionType.transfer;
      final missing = draft.missingWallet;
      if (missing != null) {
        return isTransfer
            ? '$missing belum ada di dompetmu. Pastikan dompet asal dan '
                  'tujuannya.'
            : '$missing belum ada di dompetmu, jadi dicatat di '
                  '${_walletName(draft.sourceWalletId)}.';
      }
      if (isTransfer) return 'Pastikan dompet asal dan tujuannya.';
      if (draft.amount >= _largeAmount) {
        return 'Nominalnya besar, jadi pastikan dulu.';
      }
    }
    return null;
  }

  Future<void> _save() async {
    final now = DateTime.now();
    final entries = [
      for (final draft in _drafts)
        QuickLogEntry(
          id: _uuid.v4(),
          title: _titleOf(draft),
          amount: draft.amount,
          walletId: draft.sourceWalletId!,
          categoryId: draft.type == TransactionType.transfer
              ? 'other_expense'
              : draft.categoryId,
          at: draft.occurredAt ?? now,
          type: draft.type,
          destinationWalletId: draft.type == TransactionType.transfer
              ? draft.destinationWalletId
              : null,
          discountAmount: draft.type == TransactionType.expense
              ? draft.discountAmount
              : 0,
          note: 'Dicatat lewat suara: "$_words"',
        ),
    ];
    var isSaved = false;
    try {
      isSaved = await widget.host.save(entries);
    } catch (_) {
      // Pesannya sama dengan yang ditolak penyimpanan HP.
    }
    if (!mounted) return;
    if (!isSaved) {
      _show(
        _Stage.problem,
        'Belum tersimpan',
        'Penyimpanan HP menolak catatannya. Coba lagi, atau catat di Rupopi.',
      );
      return;
    }
    _savedIds = [for (final entry in entries) entry.id];
    unawaited(SoundFeedbackService.playSuccessChime());
    _show(
      _Stage.saved,
      entries.length == 1 ? 'Tercatat' : '${entries.length} catatan tersimpan',
      'Masuk ke akunmu saat Rupopi dibuka.',
    );
    _timer = Timer(_savedFor, () => unawaited(_leave()));
  }

  Future<void> _undo() async {
    _timer?.cancel();
    try {
      await widget.host.undo(_savedIds);
    } catch (_) {
      if (mounted) {
        _show(
          _Stage.problem,
          'Belum bisa dibatalkan',
          'Hapus catatannya lewat Riwayat di Rupopi.',
        );
      }
      return;
    }
    if (!mounted) return;
    _savedIds = const [];
    _show(_Stage.canceled, 'Dibatalkan', 'Tidak ada yang dicatat.');
  }

  void _handleIssue(String code) {
    if (!mounted ||
        (_stage != _Stage.preparing && _stage != _Stage.listening)) {
      return;
    }
    final (title, message) = switch (VoiceIssue.fromCode(code)) {
      VoiceIssue.notHeard => (
        'Belum terdengar',
        'Coba lagi dan bicara lebih dekat ke HP.',
      ),
      VoiceIssue.noPermission => (
        'Izin mikrofon belum aktif',
        'Nyalakan di pengaturan HP, bagian aplikasi Rupopi.',
      ),
      VoiceIssue.offline => (
        'Koneksi sedang terganggu',
        'Pengenal suara di HP ini butuh internet. Coba lagi sebentar.',
      ),
      VoiceIssue.noLanguage => (
        'Bahasa Indonesia belum tersedia',
        'HP ini belum punya pengenal suaranya. Catat lewat Rupopi dulu.',
      ),
      VoiceIssue.unavailable => (
        'Mikrofon belum bisa dipakai',
        'Mungkin sedang dipakai aplikasi lain. Coba lagi sebentar.',
      ),
    };
    _show(_Stage.problem, title, message);
  }

  Future<void> _leave() => _closeWith(widget.host.close);

  Future<void> _closeWith(Future<void> Function() close) async {
    if (_isLeaving) return;
    _isLeaving = true;
    _timer?.cancel();
    await widget.speech.cancelListening();
    await close();
  }

  String _walletName(String? id) =>
      _voice.wallets.where((w) => w.id == id).firstOrNull?.name ?? 'Dompet';

  String _titleOf(ParsedVoiceTransaction draft) {
    final title = draft.title.trim();
    if (title.isNotEmpty) return title;
    return draft.type == TransactionType.transfer
        ? 'Top Up ${_walletName(draft.destinationWalletId)}'
        : CategoryCatalog.byId(draft.categoryId).label;
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _leave,
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  // Sentuhan di kartunya jangan sampai menutup.
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {},
                    child: _buildCard(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCard() {
    final isVoiceStage =
        _stage == _Stage.preparing || _stage == _Stage.listening;
    final showsDrafts =
        _stage == _Stage.confirming || _stage == _Stage.saved;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      decoration: BoxDecoration(
        color: SakuColors.surface,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: SakuColors.border),
      ),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Catat Suara',
                    style: TextStyle(
                      color: SakuColors.inkMuted,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Tutup',
                  onPressed: _leave,
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 20,
                    color: SakuColors.inkMuted,
                  ),
                ),
              ],
            ),
            if (!showsDrafts) ...[
              Center(
                child: VoiceWaveHalo(
                  isListening: _stage == _Stage.listening,
                  soundLevel: _soundLevel,
                  size: 132,
                  child: RupiInteractiveMascot(
                    width: 74,
                    height: 74,
                    mood: _stage == _Stage.problem
                        ? RupiMood.cautious
                        : RupiMood.happy,
                    interactive: false,
                    enableSound: false,
                    // Versi Rive hanya disiapkan di aplikasi penuh.
                    riveAssetPath: '',
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
            Text(
              _title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: SakuColors.ink,
                fontSize: 19,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
            if (isVoiceStage) ...[
              const SizedBox(height: 6),
              Text(
                _words.isEmpty
                    ? 'Contohnya "makan siang 20 ribu"'
                    : '"$_words"',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _words.isEmpty
                      ? SakuColors.inkMuted
                      : SakuColors.inkSecondary,
                  fontSize: 14.5,
                  height: 1.4,
                ),
              ),
            ],
            if (showsDrafts) ...[
              const SizedBox(height: 12),
              for (final draft in _drafts) _buildDraft(draft),
            ],
            if (_message.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                _message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: SakuColors.inkMuted,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ],
            const SizedBox(height: 18),
            _buildActions(),
          ],
        ),
      ),
    );
  }

  Widget _buildDraft(ParsedVoiceTransaction draft) {
    final isTransfer = draft.type == TransactionType.transfer;
    final isIncome = draft.type == TransactionType.income;
    final category = CategoryCatalog.byId(draft.categoryId);
    final wallet = _walletName(draft.sourceWalletId);
    final day = draft.occurredAt;
    final past = day == null || DateUtils.isSameDay(day, DateTime.now())
        ? null
        : SakuFormatters.compactTimeOrDay(day);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: LayoutBuilder(
        builder: (context, box) => Row(
          children: [
            CategoryAvatar(
              icon: isTransfer ? Icons.swap_horiz_rounded : category.icon,
              color: category.color,
              assetPath: isTransfer ? null : category.assetPath,
              size: 40,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _titleOf(draft),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: SakuColors.ink,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    [
                      isTransfer
                          ? '$wallet → ${_walletName(draft.destinationWalletId)}'
                          : wallet,
                      ?past,
                    ].join(', '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: SakuColors.inkMuted,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            // Di layar sempit nominalnya mengecil, bukan keluar dari kartu.
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: box.maxWidth / 2),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${isIncome ? '+' : ''}${SakuFormatters.rupiah(draft.amount)}',
                  style: TextStyle(
                    color: isIncome ? SakuColors.positive : SakuColors.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActions() {
    Future<void> openApp() => _closeWith(widget.host.openApp);

    Widget pair(PillButton quiet, PillButton main) => Row(
      children: [
        Expanded(child: quiet),
        const SizedBox(width: 10),
        Expanded(child: main),
      ],
    );
    PillButton quiet(String label, VoidCallback onPressed) => PillButton(
      label: label,
      variant: PillButtonVariant.light,
      expand: true,
      onPressed: onPressed,
    );
    PillButton main(String label, VoidCallback onPressed) =>
        PillButton(label: label, expand: true, onPressed: onPressed);

    return switch (_stage) {
      _Stage.preparing => quiet('Batal', _leave),
      _Stage.listening => quiet('Selesai bicara', _finishTalking),
      _Stage.confirming => pair(
        quiet('Ulangi', _restart),
        main('Simpan', _save),
      ),
      _Stage.saved => pair(quiet('Batalkan', _undo), main('Selesai', _leave)),
      _Stage.canceled => pair(
        quiet('Tutup', _leave),
        main('Rekam ulang', _restart),
      ),
      _Stage.problem => pair(
        quiet('Buka Rupopi', openApp),
        main('Coba lagi', _restart),
      ),
      _Stage.needsApp => main('Buka Rupopi', openApp),
    };
  }
}
