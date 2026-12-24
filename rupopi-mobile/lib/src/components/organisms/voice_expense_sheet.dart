import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/sound_feedback_service.dart';
import 'package:sakuflow/src/lib/voice_speech_service.dart';
import 'package:sakuflow/src/lib/voice_transaction_parser.dart';

import '../../data/category_catalog.dart';
import '../../data/transaction_model.dart';
import '../../data/wallet_model.dart';
import '../atoms/index.dart';
import '../providers/finance_provider.dart';
import 'success_confirmation_overlay.dart';

/// Pure-white minimalist bottom sheet for recording expenses, income, or Top Up
/// transfers by speaking naturally in Indonesian.
class VoiceExpenseSheet extends StatefulWidget {
  const VoiceExpenseSheet({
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

  static Future<void> show(
    BuildContext context, {
    String? initialWalletId,
    VoiceSpeechClient? speechClient,
    VoiceExpenseParser parser = const LocalIndonesianVoiceParser(),
    bool autoStart = true,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SakuColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => VoiceExpenseSheet(
        initialWalletId: initialWalletId,
        speechClient: speechClient,
        parser: parser,
        autoStart: autoStart,
      ),
    );
  }

  @override
  State<VoiceExpenseSheet> createState() => _VoiceExpenseSheetState();
}

class _VoiceExpenseSheetState extends State<VoiceExpenseSheet>
    with SingleTickerProviderStateMixin {
  static const List<String> _examplePhrases = [
    'Kopi kenangan 28rb e-wallet',
    'Parkir goceng tunai',
    'Top up DANA 100rb dari tunai',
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

  TransactionType _type = TransactionType.expense;
  String _categoryId = 'food';
  String? _sourceWalletId;
  String? _destinationWalletId;
  int _parseRequestSeq = 0;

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
      _syncDefaultWallets();
      if (widget.autoStart) {
        _startListening();
      }
    });
  }

  @override
  void dispose() {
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

  void _syncDefaultWallets() {
    final wallets = context.read<FinanceProvider>().wallets;
    if (wallets.isEmpty) return;
    setState(() {
      _sourceWalletId ??= widget.initialWalletId ?? wallets.first.id;
      if (_destinationWalletId == null && wallets.length > 1) {
        _destinationWalletId = wallets
            .firstWhere(
              (w) => w.id != _sourceWalletId,
              orElse: () => wallets.last,
            )
            .id;
      }
    });
  }

  double get _currentAmount =>
      SakuFormatters.parseRupiahInput(_amountCtrl.text);

  bool get _hasTranscript => _transcriptCtrl.text.trim().isNotEmpty;

  bool get _showReviewSection => _hasTranscript || _currentAmount > 0;

  Future<void> _toggleListening() async {
    SoundFeedbackService.hapticTick();
    if (_isListening) {
      await _stopListening();
    } else {
      await _startListening();
    }
  }

  Future<void> _startListening() async {
    if (!mounted) return;
    setState(() {
      _formError = null;
      _statusHint = 'Menyiapkan mikrofon...';
    });

    final ready = await _speechClient.initialize(
      onStatus: _handleSpeechStatus,
      onError: _handleSpeechError,
    );
    if (!mounted) return;

    if (!ready) {
      _syncListeningAnimation(false);
      setState(() {
        _isListening = false;
        _speechUnavailable = true;
        _soundLevel = 0;
        _statusHint = 'Mikrofon belum aktif, kamu bisa ketik langsung di bawah';
      });
      return;
    }

    final started = await _speechClient.startListening(
      onResult: (words, {required isFinal}) {
        if (!mounted) return;
        _applyTranscriptText(words, triggerMascot: isFinal);
        if (isFinal) {
          _syncListeningAnimation(false);
          setState(() {
            _isListening = false;
            _soundLevel = 0;
            _statusHint = _currentAmount > 0
                ? 'Siap disimpan, cek dulu ya'
                : 'Sebutkan nominalnya juga ya';
          });
        }
      },
      onSoundLevel: (level) {
        if (!mounted || !_isListening) return;
        setState(() => _soundLevel = level);
      },
    );

    if (!mounted) return;
    if (!started) {
      _syncListeningAnimation(false);
      setState(() {
        _isListening = false;
        _speechUnavailable = true;
        _soundLevel = 0;
        _statusHint = 'Mikrofon sedang tidak tersedia, ketik langsung di bawah';
      });
      return;
    }

    SoundFeedbackService.playPop();
    _mascotCtrl.jump();
    _syncListeningAnimation(true);
    setState(() {
      _isListening = true;
      _speechUnavailable = false;
      _statusHint = 'Mendengarkan...';
    });
  }

  Future<void> _stopListening() async {
    await _speechClient.stopListening();
    if (!mounted) return;
    _syncListeningAnimation(false);
    setState(() {
      _isListening = false;
      _soundLevel = 0;
      _statusHint = _currentAmount > 0
          ? 'Siap disimpan, cek dulu ya'
          : 'Ketuk mikrofon lalu sebutkan transaksimu';
    });
  }

  void _handleSpeechStatus(String status) {
    if (!mounted) return;
    if (status == 'done' || status == 'notListening') {
      if (_isListening) {
        _syncListeningAnimation(false);
        setState(() {
          _isListening = false;
          _soundLevel = 0;
          _statusHint = _currentAmount > 0
              ? 'Siap disimpan, cek dulu ya'
              : 'Ketuk mikrofon untuk bicara lagi';
        });
      }
    }
  }

  void _handleSpeechError(String errorMsg) {
    if (!mounted) return;
    final lower = errorMsg.toLowerCase();
    final isNoMatch =
        lower.contains('no_match') || lower.contains('speech_timeout');
    _syncListeningAnimation(false);
    setState(() {
      _isListening = false;
      _soundLevel = 0;
      _speechUnavailable = !isNoMatch;
      _statusHint = isNoMatch
          ? 'Belum terdengar jelas, coba bicara lagi ya'
          : 'Mikrofon belum aktif, kamu bisa ketik langsung di bawah';
    });
  }

  void _applyTranscriptText(String text, {bool triggerMascot = false}) {
    if (_transcriptCtrl.text != text) {
      _transcriptCtrl.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
    _parseTranscript(text, triggerMascot: triggerMascot);
  }

  Future<void> _parseTranscript(
    String rawText, {
    bool triggerMascot = false,
  }) async {
    final wallets = context.read<FinanceProvider>().wallets;
    final seq = ++_parseRequestSeq;

    ParsedVoiceTransaction parsed;
    if (widget.parser is LocalIndonesianVoiceParser) {
      parsed = (widget.parser as LocalIndonesianVoiceParser).parseSync(
        rawText,
        wallets: wallets,
        defaultWalletId: widget.initialWalletId ?? _sourceWalletId,
      );
    } else {
      parsed = await widget.parser.parse(
        rawText,
        wallets: wallets,
        defaultWalletId: widget.initialWalletId ?? _sourceWalletId,
      );
    }

    if (!mounted || seq != _parseRequestSeq) return;

    setState(() {
      _formError = null;
      _type = parsed.type;
      _categoryId = parsed.categoryId;
      if (parsed.sourceWalletId != null) {
        _sourceWalletId = parsed.sourceWalletId;
      }
      if (parsed.destinationWalletId != null) {
        _destinationWalletId = parsed.destinationWalletId;
      } else if (_type == TransactionType.transfer && wallets.length > 1) {
        _destinationWalletId = wallets
            .firstWhere(
              (w) => w.id != _sourceWalletId,
              orElse: () => wallets.last,
            )
            .id;
      }

      if (parsed.amount > 0) {
        final formatted = SakuFormatters.formatPlainNumber(parsed.amount);
        if (_amountCtrl.text != formatted) {
          _amountCtrl.value = TextEditingValue(
            text: formatted,
            selection: TextSelection.collapsed(offset: formatted.length),
          );
        }
      } else if (rawText.trim().isEmpty) {
        _amountCtrl.clear();
      }

      if (parsed.title.isNotEmpty) {
        if (_titleCtrl.text != parsed.title) {
          _titleCtrl.value = TextEditingValue(
            text: parsed.title,
            selection: TextSelection.collapsed(offset: parsed.title.length),
          );
        }
      } else if (rawText.trim().isEmpty) {
        _titleCtrl.clear();
      }
    });

    if (triggerMascot && parsed.hasAmount) {
      _mascotCtrl.celebrate();
    }
  }

  void _clearTranscript() {
    SoundFeedbackService.hapticTick();
    setState(() {
      _transcriptCtrl.clear();
      _amountCtrl.clear();
      _titleCtrl.clear();
      _formError = null;
      _statusHint = 'Ketuk mikrofon lalu sebutkan transaksimu';
    });
  }

  void _selectType(TransactionType next) {
    final wallets = context.read<FinanceProvider>().wallets;
    setState(() {
      _formError = null;
      _type = next;
      if (next == TransactionType.income) {
        final isIncomeCat =
            CategoryCatalog.incomeCategories.any((c) => c.id == _categoryId);
        if (!isIncomeCat) _categoryId = 'salary';
      } else if (next == TransactionType.expense) {
        final isExpenseCat =
            CategoryCatalog.expenseCategories.any((c) => c.id == _categoryId);
        if (!isExpenseCat) _categoryId = 'food';
      } else if (next == TransactionType.transfer && wallets.length > 1) {
        if (_destinationWalletId == null ||
            _destinationWalletId == _sourceWalletId) {
          _destinationWalletId = wallets
              .firstWhere(
                (w) => w.id != _sourceWalletId,
                orElse: () => wallets.last,
              )
              .id;
        }
      }
    });
  }

  void _selectSourceWallet(String walletId) {
    setState(() {
      final prevSource = _sourceWalletId;
      _sourceWalletId = walletId;
      if (_type == TransactionType.transfer &&
          _destinationWalletId == walletId &&
          prevSource != null &&
          prevSource != walletId) {
        _destinationWalletId = prevSource;
      }
    });
  }

  void _selectDestinationWallet(String walletId) {
    setState(() {
      final prevDest = _destinationWalletId;
      _destinationWalletId = walletId;
      if (_type == TransactionType.transfer &&
          _sourceWalletId == walletId &&
          prevDest != null &&
          prevDest != walletId) {
        _sourceWalletId = prevDest;
      }
    });
  }

  Future<void> _submit() async {
    if (_saving) return;
    if (_isListening) {
      await _stopListening();
    }
    if (!mounted) return;

    final amount = _currentAmount;
    if (amount <= 0) {
      setState(() => _formError = 'Sebutkan atau isi nominalnya dulu ya.');
      SakuToast.warning(
        context,
        title: 'Nominal perlu diisi',
        subtitle: 'Contoh: "Kopi 25rb" atau ubah nominal di atas.',
      );
      return;
    }

    final provider = context.read<FinanceProvider>();
    final wallets = provider.wallets;
    if (wallets.isEmpty) {
      setState(() => _formError = 'Belum ada dompet yang tersedia.');
      return;
    }

    final sourceId = _sourceWalletId ?? wallets.first.id;
    final sourceWallet = provider.walletsById[sourceId];
    if (sourceWallet?.isFrozen == true) {
      final msg =
          'Dompet ${sourceWallet!.name} sedang dibekukan. Aktifkan dulu.';
      setState(() => _formError = msg);
      SakuToast.warning(
        context,
        title: 'Dompet sedang dibekukan',
        subtitle: msg,
      );
      return;
    }

    String? destId;
    if (_type == TransactionType.transfer) {
      destId = _destinationWalletId;
      if (destId == null || destId == sourceId) {
        setState(() => _formError = 'Pilih dompet tujuan yang berbeda.');
        SakuToast.warning(
          context,
          title: 'Dompet tujuan sama',
          subtitle: 'Pilih dompet asal dan tujuan yang berbeda untuk Top Up.',
        );
        return;
      }
      final destWallet = provider.walletsById[destId];
      if (destWallet?.isFrozen == true) {
        final msg =
            'Dompet ${destWallet!.name} sedang dibekukan. Aktifkan dulu.';
        setState(() => _formError = msg);
        SakuToast.warning(
          context,
          title: 'Dompet tujuan dibekukan',
          subtitle: msg,
        );
        return;
      }
    }

    final categoryId = _type == TransactionType.transfer
        ? 'other_expense'
        : _categoryId;
    final cleanTitle = _titleCtrl.text.trim().isEmpty
        ? (_type == TransactionType.transfer
            ? 'Top Up ${provider.walletsById[destId]?.name ?? 'Saldo'}'
            : CategoryCatalog.byId(categoryId).label)
        : _titleCtrl.text.trim();
    final transcript = _transcriptCtrl.text.trim();

    setState(() {
      _saving = true;
      _formError = null;
    });

    try {
      await provider.addTransaction(
        walletId: sourceId,
        destinationWalletId: destId,
        title: cleanTitle,
        categoryId: categoryId,
        type: _type,
        amount: amount,
        note: transcript.isNotEmpty
            ? 'Dicatat lewat suara: "$transcript"'
            : 'Dicatat lewat suara',
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }

    if (!mounted) return;

    final sourceName = provider.walletsById[sourceId]?.name ?? 'Dompet';
    final destName = destId != null
        ? (provider.walletsById[destId]?.name ?? 'Dompet')
        : null;

    final confirmationTitle = switch (_type) {
      TransactionType.income => 'Pemasukan Dicatat',
      TransactionType.transfer => 'Top Up Dicatat',
      _ => 'Pengeluaran Dicatat',
    };

    final confirmationSubtitle = _type == TransactionType.transfer && destName != null
        ? '$sourceName → $destName'
        : '$cleanTitle - $sourceName';

    final bool? isPositive = switch (_type) {
      TransactionType.income => true,
      TransactionType.expense => false,
      _ => null,
    };

    final nav = Navigator.of(context);
    nav.pop();

    SuccessConfirmationOverlay.show(
      nav.context,
      amount: amount,
      title: confirmationTitle,
      subtitle: confirmationSubtitle,
      isPositive: isPositive,
    );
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
    final wallets = provider.wallets;
    final categories = _type == TransactionType.income
        ? CategoryCatalog.incomeCategories
        : CategoryCatalog.expenseCategories;
    final hasAmount = _currentAmount > 0;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.88;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 16, 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SheetHandle(),
                    Row(
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Catat Suara',
                                style: TextStyle(
                                  color: SakuColors.ink,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.4,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Bilang aja, Rupi yang catat',
                                style: TextStyle(
                                  color: SakuColors.inkMuted,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Tooltip(
                          message: 'Tutup',
                          child: BouncyTap(
                            onTap: () => Navigator.of(context).maybePop(),
                            scaleDown: 0.9,
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: SakuColors.softSurface,
                                shape: BoxShape.circle,
                                border: Border.all(color: SakuColors.border),
                              ),
                              child: const Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: SakuColors.ink,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Scrollable body
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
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
                                          0.35 *
                                              math.sin(phase * math.pi * 2) +
                                          _soundLevel * 0.45)
                                      .clamp(-1.0, 1.0)
                                  : 0.0;
                              return VoiceWaveHalo(
                                isListening: _isListening,
                                soundLevel: _soundLevel,
                                size: 132,
                                child: RupiInteractiveMascot(
                                  width: 74,
                                  height: 74,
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
                                    final pulse = 0.45 +
                                        0.55 *
                                            math.sin(
                                              _voiceMotionCtrl.value *
                                                  math.pi *
                                                  2,
                                            ).abs();
                                    return Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: SakuColors.limeSoft,
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                        border: Border.all(
                                          color: SakuColors.limeDeep
                                              .withValues(alpha: 0.4),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 7,
                                            height: 7,
                                            decoration: BoxDecoration(
                                              color: SakuColors.limeDeep
                                                  .withValues(alpha: pulse),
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
                            color: _isListening
                                ? SakuColors.ink
                                : SakuColors.border,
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
                              color: _isListening
                                  ? SakuColors.ink
                                  : SakuColors.inkMuted,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _transcriptCtrl,
                                minLines: 1,
                                maxLines: 2,
                                textInputAction: TextInputAction.done,
                                onChanged: (val) => _parseTranscript(val),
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
                                  hintText:
                                      'Contoh: "Kopi kenangan 28rb e-wallet"',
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
                                _applyTranscriptText(
                                  phrase,
                                  triggerMascot: true,
                                );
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
                        const SizedBox(height: 16),
                        SegmentedPill<TransactionType>(
                          selected: _type,
                          onChanged: _selectType,
                          items: const [
                            (
                              value: TransactionType.expense,
                              label: 'Pengeluaran',
                            ),
                            (
                              value: TransactionType.income,
                              label: 'Pemasukan',
                            ),
                            (
                              value: TransactionType.transfer,
                              label: 'Top Up',
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // Hero Editable Rupiah Amount
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            const Text(
                              'Rp',
                              style: TextStyle(
                                color: SakuColors.inkMuted,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 6),
                            IntrinsicWidth(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minWidth: 72,
                                  maxWidth: 230,
                                ),
                                child: TextField(
                                  controller: _amountCtrl,
                                  keyboardType: TextInputType.number,
                                  textAlign: TextAlign.center,
                                  inputFormatters: const [
                                    RupiahInputFormatter(),
                                  ],
                                  onChanged: (_) => setState(() {
                                    _formError = null;
                                  }),
                                  style: const TextStyle(
                                    color: SakuColors.ink,
                                    fontSize: 32,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -1.0,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                  decoration: InputDecoration(
                                    isDense: true,
                                    border: InputBorder.none,
                                    contentPadding: EdgeInsets.zero,
                                    hintText: '0',
                                    hintStyle: TextStyle(
                                      color: SakuColors.inkMuted
                                          .withValues(alpha: 0.4),
                                      fontSize: 32,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Icon(
                              Icons.edit_rounded,
                              size: 16,
                              color: SakuColors.inkMuted,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Hairline grouped detail card
                        Container(
                          decoration: BoxDecoration(
                            color: SakuColors.surface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: SakuColors.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Title field
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  14,
                                  12,
                                  14,
                                  10,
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
                                        textCapitalization:
                                            TextCapitalization.sentences,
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
                              const Divider(
                                height: 1,
                                color: SakuColors.border,
                              ),

                              // Wallet selector(s)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  14,
                                  10,
                                  14,
                                  12,
                                ),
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
                                    _WalletChipStrip(
                                      wallets: wallets,
                                      selectedWalletId: _sourceWalletId,
                                      onSelected: _selectSourceWallet,
                                    ),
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
                                      _WalletChipStrip(
                                        wallets: wallets,
                                        selectedWalletId: _destinationWalletId,
                                        onSelected: _selectDestinationWallet,
                                      ),
                                    ],
                                  ],
                                ),
                              ),

                              // Category selector for expense/income
                              if (_type != TransactionType.transfer) ...[
                                const Divider(
                                  height: 1,
                                  color: SakuColors.border,
                                ),
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    14,
                                    10,
                                    14,
                                    12,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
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
                                      SizedBox(
                                        height: 36,
                                        child: ListView.separated(
                                          scrollDirection: Axis.horizontal,
                                          itemCount: categories.length,
                                          separatorBuilder: (_, _) =>
                                              const SizedBox(width: 8),
                                          itemBuilder: (_, idx) {
                                            final cat = categories[idx];
                                            final selected =
                                                cat.id == _categoryId;
                                            return BouncyTap(
                                              onTap: () => setState(
                                                () => _categoryId = cat.id,
                                              ),
                                              scaleDown: 0.95,
                                              child: AnimatedContainer(
                                                duration: const Duration(
                                                  milliseconds: 160,
                                                ),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 10,
                                                  vertical: 6,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: selected
                                                      ? SakuColors.ink
                                                      : SakuColors.softSurface,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                    999,
                                                  ),
                                                  border: Border.all(
                                                    color: selected
                                                        ? SakuColors.ink
                                                        : SakuColors.border,
                                                  ),
                                                ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    CategoryAvatar(
                                                      icon: cat.icon,
                                                      color: cat.color,
                                                      assetPath: cat.assetPath,
                                                      size: 20,
                                                    ),
                                                    const SizedBox(width: 6),
                                                    Text(
                                                      cat.label,
                                                      style: TextStyle(
                                                        color: selected
                                                            ? Colors.white
                                                            : SakuColors.ink,
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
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
                ),
              ),

              // Sticky bottom bar: Mic toggle + Save CTA
              Container(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                decoration: const BoxDecoration(
                  color: SakuColors.surface,
                  border: Border(top: BorderSide(color: SakuColors.border)),
                ),
                child: Row(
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
                            color: hasAmount
                                ? SakuColors.ink
                                : SakuColors.softSurface,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: hasAmount
                                  ? SakuColors.ink
                                  : SakuColors.border,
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
                                  hasAmount
                                      ? 'Simpan ${SakuFormatters.rupiah(_currentAmount)}'
                                      : 'Simpan',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: hasAmount
                                        ? Colors.white
                                        : SakuColors.inkMuted,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WalletChipStrip extends StatelessWidget {
  const _WalletChipStrip({
    required this.wallets,
    required this.selectedWalletId,
    required this.onSelected,
  });

  final List<WalletModel> wallets;
  final String? selectedWalletId;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: wallets.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, idx) {
          final wallet = wallets[idx];
          final selected = wallet.id == selectedWalletId;
          return BouncyTap(
            onTap: () => onSelected(wallet.id),
            scaleDown: 0.95,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: selected ? SakuColors.lime : SakuColors.softSurface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: selected ? SakuColors.limeDeep : SakuColors.border,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    wallet.type.icon,
                    size: 14,
                    color: SakuColors.ink,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    wallet.name,
                    style: TextStyle(
                      color: SakuColors.ink,
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
