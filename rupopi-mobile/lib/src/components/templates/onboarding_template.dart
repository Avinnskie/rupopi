import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sakuflow/src/data/user_profile_model.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/auth_validators.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/rupopi_assets.dart';

import '../atoms/index.dart';
import '../molecules/index.dart';

/// Pure-white, ultra-clean 3-step interactive Rupopi onboarding inspired by
/// Family Wallet's playful floating-character welcome choreography:
/// - Step 0: Pure-white opening coin drop -> radial spring bloom of Rupopi IP
///   character stickers around interactive Rupi + crisp centered typography &
///   stacked pill CTAs ("Uangmu. Kendalimu.").
/// - Step 1: Interactive Goal Discovery ("Pakai Rupopi untuk apa?") with real
///   Rupopi IP icons, live reacting Rupi, & expandable custom need input.
/// - Step 2: Minimalist Rhythm Setup ("Atur Ritme Keuanganmu") for nickname,
///   payday cycle, optional target, & initial balance.
class OnboardingTemplate extends StatefulWidget {
  const OnboardingTemplate({
    super.key,
    required this.initialName,
    this.initialUsageGoals = const [],
    this.initialCustomGoalNote,
    this.initialCycleDay = 1,
    this.initialMonthlyIncomeTarget = 0,
    this.initialStep = 1,
    this.isRevisitMode = false,
    required this.isLoading,
    required this.onComplete,
    required this.onSkip,
  });

  final String initialName;
  final List<String> initialUsageGoals;
  final String? initialCustomGoalNote;
  final int initialCycleDay;
  final double initialMonthlyIncomeTarget;
  final int initialStep;
  final bool isRevisitMode;
  final bool isLoading;
  final Future<void> Function({
    required String fullName,
    required double monthlyIncomeTarget,
    required int allowanceCycleDay,
    required double initialMainBalance,
    required List<String> usageGoals,
    String? customGoalNote,
  }) onComplete;
  final Future<void> Function() onSkip;

  @override
  State<OnboardingTemplate> createState() => _OnboardingTemplateState();
}

class _OnboardingTemplateState extends State<OnboardingTemplate>
    with SingleTickerProviderStateMixin {
  static const _quickDays = [1, 5, 10, 15, 25, 28];
  static const _quickBalancePresets = <({String label, int amount})>[
    (label: '500rb', amount: 500000),
    (label: '1jt', amount: 1000000),
    (label: '2jt', amount: 2000000),
    (label: '5jt', amount: 5000000),
  ];
  static const _quickIncomePresets = <({String label, int amount})>[
    (label: '3jt', amount: 3000000),
    (label: '5jt', amount: 5000000),
    (label: '10jt', amount: 10000000),
  ];

  late final AnimationController _entranceCtrl;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _incomeCtrl;
  final TextEditingController _balanceCtrl = TextEditingController();
  late final TextEditingController _customGoalCtrl;
  final RupiMascotController _mascotCtrl = RupiMascotController();

  late int _step; // 0 = Welcome Cloud (optional), 1 = Usage Goals, 2 = Rhythm Setup
  late int _prevStep;
  late Set<String> _selectedGoals;
  bool _showCustomGoalInput = false;
  late int _cycleDay;
  String? _nameError;
  bool _isSubmitting = false;
  bool _setupTouched = false;
  DateTime? _lastExitAttempt;

  bool get _busy => widget.isLoading || _isSubmitting;

  @override
  void initState() {
    super.initState();
    _step = widget.initialStep.clamp(0, 2);
    _prevStep = _step;
    _entranceCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1450),
    )..forward();

    _nameCtrl = TextEditingController(text: widget.initialName);
    _incomeCtrl = TextEditingController(
      text: widget.initialMonthlyIncomeTarget > 0
          ? SakuFormatters.formatPlainNumber(widget.initialMonthlyIncomeTarget)
          : '',
    );
    _customGoalCtrl = TextEditingController(
      text: widget.initialCustomGoalNote ?? '',
    );
    _selectedGoals = Set<String>.from(widget.initialUsageGoals);
    _showCustomGoalInput =
        (widget.initialCustomGoalNote?.trim().isNotEmpty ?? false);
    _cycleDay = widget.initialCycleDay.clamp(1, 31);
  }

  @override
  void dispose() {
    _entranceCtrl.dispose();
    _nameCtrl.dispose();
    _incomeCtrl.dispose();
    _balanceCtrl.dispose();
    _customGoalCtrl.dispose();
    _mascotCtrl.dispose();
    super.dispose();
  }

  void _goToStep(int next) {
    final clamped = next.clamp(0, 2);
    if (clamped == _step) return;
    HapticFeedback.selectionClick();
    FocusScope.of(context).unfocus();
    setState(() {
      _prevStep = _step;
      _step = clamped;
    });
  }

  void _toggleGoal(String goalId) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_selectedGoals.contains(goalId)) {
        _selectedGoals.remove(goalId);
      } else {
        _selectedGoals.add(goalId);
        _mascotCtrl.jump();
      }
    });
  }

  void _handleSystemBack() {
    final minStep = widget.initialStep.clamp(0, 2);
    if (_step > minStep) {
      _goToStep(_step - 1);
      return;
    }

    if (widget.isRevisitMode) {
      Navigator.of(context).maybePop();
      return;
    }

    final now = DateTime.now();
    if (_lastExitAttempt != null &&
        now.difference(_lastExitAttempt!) < const Duration(seconds: 2)) {
      SystemNavigator.pop();
      return;
    }

    _lastExitAttempt = now;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      const SnackBar(
        content: Text('Tekan kembali sekali lagi untuk keluar dari Rupopi'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  Future<void> _submitSetup() async {
    if (_busy) return;
    final resolvedName = _nameCtrl.text.trim().isEmpty
        ? widget.initialName.trim()
        : _nameCtrl.text.trim();
    final nameErr = AuthValidators.validateName(resolvedName);
    if (nameErr != null) {
      setState(() => _nameError = nameErr);
      SakuToast.warning(
        context,
        title: 'Nama panggilan belum sesuai',
        subtitle: nameErr,
      );
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _nameError = null;
      _isSubmitting = true;
    });

    final customNote = _showCustomGoalInput ? _customGoalCtrl.text.trim() : '';
    try {
      await widget.onComplete(
        fullName: resolvedName,
        monthlyIncomeTarget: SakuFormatters.parseRupiahInput(_incomeCtrl.text),
        allowanceCycleDay: _cycleDay,
        initialMainBalance: widget.isRevisitMode
            ? 0
            : SakuFormatters.parseRupiahInput(_balanceCtrl.text),
        usageGoals: _selectedGoals.toList(),
        customGoalNote: customNote.isEmpty ? null : customNote,
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  String _assetForGoal(String id) => switch (id) {
        'daily_tracking' => RupopiAssets.featPindaiStruk,
        'saving_goals' => RupopiAssets.featNabung,
        'budget_control' => RupopiAssets.featBudget,
        'multi_wallet' => RupopiAssets.featDompet,
        'entrusted_shared' => RupopiAssets.featTitipan,
        'side_business' => RupopiAssets.featInsight,
        _ => RupopiAssets.featTargetBaru,
      };

  int get _totalSelectedCount =>
      _selectedGoals.length +
      (_showCustomGoalInput && _customGoalCtrl.text.trim().isNotEmpty ? 1 : 0);

  @override
  Widget build(BuildContext context) {
    final forward = _step >= _prevStep;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleSystemBack();
      },
      child: Scaffold(
        backgroundColor: SakuColors.surface,
        resizeToAvoidBottomInset: true,
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 340),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, anim) {
            final slideTween = Tween<Offset>(
              begin: Offset(forward ? 0.08 : -0.08, 0),
              end: Offset.zero,
            );
            return FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: slideTween.animate(anim),
                child: child,
              ),
            );
          },
          child: switch (_step) {
            0 => KeyedSubtree(
                key: const ValueKey<int>(0),
                child: _buildWelcomeStep(),
              ),
            1 => KeyedSubtree(
                key: const ValueKey<int>(1),
                child: _buildGoalDiscoveryStep(),
              ),
            _ => KeyedSubtree(
                key: const ValueKey<int>(2),
                child: _buildSetupStep(),
              ),
          },
        ),
      ),
    );
  }

  /// Step 0: Iconic Family-Wallet-style pure-white welcome with coin drop,
  /// radial floating Rupopi IP character cloud, centered headline & stacked pills.
  Widget _buildWelcomeStep() {
    return SafeArea(
      top: false,
      child: AnimatedBuilder(
        animation: _entranceCtrl,
        builder: (_, _) {
          final t = _entranceCtrl.value;
          final textRaw = ((t - 0.56) / 0.30).clamp(0.0, 1.0);
          final textEase = Curves.easeOutCubic.transform(textRaw);
          final ctaRaw = ((t - 0.68) / 0.30).clamp(0.0, 1.0);
          final ctaEase = Curves.easeOutCubic.transform(ctaRaw);

          return Column(
            children: [
              // Upper ~56% living floating sticker cloud on pure white
              Expanded(
                flex: 56,
                child: OnboardingStickerCloud(
                  entranceProgress: t,
                  mascotController: _mascotCtrl,
                ),
              ),

              // Lower centered Family-Wallet typography + stacked pill actions
              Padding(
                padding: const EdgeInsets.fromLTRB(26, 4, 26, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Opacity(
                      opacity: textEase,
                      child: Transform.translate(
                        offset: Offset(0, (1.0 - textEase) * 18),
                        child: const Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Uangmu.\nKendalimu.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: SakuColors.ink,
                                fontSize: 32,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -1.1,
                                height: 1.08,
                              ),
                            ),
                            SizedBox(height: 10),
                            Text(
                              'Catat pengeluaran secepat foto, pisahkan titipan, dan wujudkan tabunganmu bareng Rupi.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: SakuColors.inkMuted,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    Opacity(
                      opacity: ctaEase,
                      child: Transform.translate(
                        offset: Offset(0, (1.0 - ctaEase) * 20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Primary Full-Width Pill Button
                            BouncyTap(
                              scaleDown: 0.97,
                              onTap: widget.isLoading
                                  ? null
                                  : () => _goToStep(1),
                              child: Container(
                                width: double.infinity,
                                height: 52,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: SakuColors.ink,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: const Text(
                                  'Mulai Sekarang',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),

                            // Soft Secondary Pill Button (no harsh outline)
                            BouncyTap(
                              scaleDown: 0.97,
                              onTap: widget.isLoading
                                  ? null
                                  : () {
                                      if (widget.isRevisitMode) {
                                        Navigator.of(context).pop();
                                      } else {
                                        widget.onSkip();
                                      }
                                    },
                              child: Container(
                                width: double.infinity,
                                height: 50,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: SakuColors.softSurface,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  widget.isRevisitMode
                                      ? 'Tutup'
                                      : 'Lewati Dulu',
                                  style: const TextStyle(
                                    color: SakuColors.ink,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              'Butuh 30 detik agar Rupopi pas dengan kebutuhanmu.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: SakuColors.inkMuted,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Step 1: Pure-white interactive goal discovery ("Pakai Rupopi untuk apa?")
  /// using real Rupopi IP icons & live reacting Rupi.
  Widget _buildGoalDiscoveryStep() {
    final selectedCount = _totalSelectedCount;
    final RupiMood rupiMood = selectedCount >= 2
        ? RupiMood.celebrating
        : selectedCount == 1
            ? RupiMood.happy
            : RupiMood.wink;

    return SafeArea(
      child: Column(
        children: [
          _buildMinimalTopBar(
            stepProgress: 0.5,
            onBack: widget.initialStep == 0
                ? () => _goToStep(0)
                : (widget.isRevisitMode
                    ? () => Navigator.of(context).maybePop()
                    : null),
            trailingLabel: widget.isRevisitMode ? 'Tutup' : 'Lewati',
            onTrailingTap: () {
              if (widget.isRevisitMode) {
                Navigator.of(context).pop();
              } else {
                _goToStep(2);
              }
            },
          ),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 6, 22, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Interactive Rupi centerpiece + orbiting mini badges of picked goals
                  SizedBox(
                    height: 82,
                    child: Stack(
                      alignment: Alignment.center,
                      clipBehavior: Clip.none,
                      children: [
                        RupiInteractiveMascot(
                          width: 78,
                          height: 68,
                          mood: rupiMood,
                          isStarry: selectedCount >= 2,
                          controller: _mascotCtrl,
                        ),
                        if (_selectedGoals.isNotEmpty)
                          Positioned(
                            right: -28,
                            top: 4,
                            child: _MiniGoalOrb(
                              assetPath: _assetForGoal(_selectedGoals.first),
                            ),
                          ),
                        if (_selectedGoals.length >= 2)
                          Positioned(
                            left: -28,
                            bottom: 6,
                            child: _MiniGoalOrb(
                              assetPath: _assetForGoal(
                                _selectedGoals.elementAt(1),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Pakai Rupopi untuk apa?',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: SakuColors.ink,
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.7,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Pilih satu atau beberapa agar Rupopi makin pas dan terus berkembang sesuai kebutuhanmu.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: SakuColors.inkMuted,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Clean Tactile Goal Cards with real Rupopi IP icons
                  ...RupopiUsageGoalOption.catalog.map((goal) {
                    final isSel = _selectedGoals.contains(goal.id);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: BouncyTap(
                        scaleDown: 0.98,
                        onTap: () => _toggleGoal(goal.id),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: isSel
                                ? SakuColors.subtleSurface
                                : SakuColors.surface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: isSel ? SakuColors.ink : SakuColors.border,
                              width: isSel ? 1.5 : 1.0,
                            ),
                          ),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.asset(
                                  _assetForGoal(goal.id),
                                  width: 40,
                                  height: 40,
                                  fit: BoxFit.cover,
                                  filterQuality: FilterQuality.medium,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      goal.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: SakuColors.ink,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 1),
                                    Text(
                                      goal.subtitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: SakuColors.inkMuted,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  color: isSel
                                      ? SakuColors.ink
                                      : Colors.transparent,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isSel
                                        ? SakuColors.ink
                                        : SakuColors.border,
                                    width: 1.5,
                                  ),
                                ),
                                child: isSel
                                    ? const Icon(
                                        Icons.check_rounded,
                                        size: 14,
                                        color: SakuColors.lime,
                                      )
                                    : null,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),

                  // Expandable Custom Need Card for product discovery
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    decoration: BoxDecoration(
                      color: _showCustomGoalInput
                          ? SakuColors.subtleSurface
                          : SakuColors.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: _showCustomGoalInput
                            ? SakuColors.ink
                            : SakuColors.border,
                        width: _showCustomGoalInput ? 1.5 : 1.0,
                      ),
                    ),
                    child: Column(
                      children: [
                        InkWell(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              _showCustomGoalInput = !_showCustomGoalInput;
                              if (_showCustomGoalInput) {
                                _mascotCtrl.jump();
                              }
                            });
                          },
                          borderRadius: BorderRadius.circular(18),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Image.asset(
                                    RupopiAssets.featTargetBaru,
                                    width: 40,
                                    height: 40,
                                    fit: BoxFit.cover,
                                    filterQuality: FilterQuality.medium,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Kebutuhan lainnya',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: SakuColors.ink,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      SizedBox(height: 1),
                                      Text(
                                        'Usulkan kebutuhan agar kami kembangkan',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: SakuColors.inkMuted,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Icon(
                                  _showCustomGoalInput
                                      ? Icons.keyboard_arrow_up_rounded
                                      : Icons.add_rounded,
                                  size: 20,
                                  color: SakuColors.ink,
                                ),
                              ],
                            ),
                          ),
                        ),
                        AnimatedSize(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          child: _showCustomGoalInput
                              ? Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    14,
                                    0,
                                    14,
                                    14,
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: SakuColors.surface,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: SakuColors.border,
                                      ),
                                    ),
                                    child: TextField(
                                      controller: _customGoalCtrl,
                                      maxLength: 200,
                                      maxLines: 2,
                                      minLines: 1,
                                      onChanged: (_) => setState(() {}),
                                      style: const TextStyle(
                                        color: SakuColors.ink,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w500,
                                      ),
                                      decoration: const InputDecoration(
                                        hintText:
                                            'Ceritakan kebutuhanmu agar bisa kami kembangkan...',
                                        hintStyle: TextStyle(
                                          color: SakuColors.inkMuted,
                                          fontSize: 13,
                                        ),
                                        counterText: '',
                                        isDense: true,
                                        contentPadding: EdgeInsets.zero,
                                        border: InputBorder.none,
                                      ),
                                    ),
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Sticky Minimalist Pure-White Footer CTA
          Container(
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 16),
            decoration: const BoxDecoration(
              color: SakuColors.surface,
              border: Border(top: BorderSide(color: SakuColors.border)),
            ),
            child: BouncyTap(
              scaleDown: 0.97,
              onTap: widget.isLoading ? null : () => _goToStep(2),
              child: Container(
                width: double.infinity,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: SakuColors.ink,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  selectedCount > 0
                      ? 'Lanjut ($selectedCount dipilih)'
                      : 'Lanjut',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openCustomDayPickerSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: SakuColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SheetHandle(),
                const Text(
                  'Pilih Tanggal Rutin',
                  style: TextStyle(
                    color: SakuColors.ink,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Sesuaikan dengan tanggal gajian atau kirimanmu setiap bulan.',
                  style: TextStyle(
                    color: SakuColors.inkMuted,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 16),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 1.05,
                  ),
                  itemCount: 31,
                  itemBuilder: (_, idx) {
                    final day = idx + 1;
                    final selected = day == _cycleDay;
                    return BouncyTap(
                      scaleDown: 0.9,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _cycleDay = day;
                          _setupTouched = true;
                        });
                        _mascotCtrl.jump();
                        Navigator.of(ctx).pop();
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: selected
                              ? SakuColors.ink
                              : SakuColors.softSurface,
                          borderRadius: BorderRadius.circular(12),
                          border: selected
                              ? null
                              : Border.all(
                                  color: SakuColors.border,
                                  width: 0.8,
                                ),
                        ),
                        child: Text(
                          '$day',
                          style: TextStyle(
                            color: selected ? Colors.white : SakuColors.ink,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Step 2: Refined pure-white Rhythm Setup ("Atur Ritme Keuanganmu") with a
  /// live interactive Rupopi card preview, 1-tap balance/income presets, and
  /// full 1–31 payday date selection.
  Widget _buildSetupStep() {
    final previewName = _nameCtrl.text.trim().isEmpty
        ? (widget.initialName.trim().isEmpty
            ? 'Kamu'
            : widget.initialName.trim().split(RegExp(r'\s+')).first)
        : _nameCtrl.text.trim().split(RegExp(r'\s+')).first;
    final currentBalance = SakuFormatters.parseRupiahInput(_balanceCtrl.text);
    final currentIncome = SakuFormatters.parseRupiahInput(_incomeCtrl.text);
    final hasValidName =
        AuthValidators.validateName(_nameCtrl.text.trim()) == null;
    final isCustomDay = !_quickDays.contains(_cycleDay);
    final pickedGoalAssets = _selectedGoals.map(_assetForGoal).toList();
    final previewAmount = !widget.isRevisitMode && currentBalance > 0
        ? currentBalance
        : currentIncome;
    final previewAmountLabel = !widget.isRevisitMode && currentBalance > 0
        ? 'Saldo awal utama'
        : (currentIncome > 0 ? 'Target bulanan' : 'Saldo awal utama');
    final rupiMood = (_setupTouched || currentBalance > 0 || currentIncome > 0)
        ? RupiMood.celebrating
        : RupiMood.proud;

    return SafeArea(
      child: Column(
        children: [
          _buildMinimalTopBar(
            stepProgress: 1.0,
            onBack: () => _goToStep(1),
            trailingLabel: widget.isRevisitMode ? 'Tutup' : 'Lewati',
            onTrailingTap: () {
              if (widget.isRevisitMode) {
                Navigator.of(context).pop();
              } else {
                widget.onSkip();
              }
            },
          ),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 6, 22, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Atur Ritme Keuanganmu',
                    style: TextStyle(
                      color: SakuColors.ink,
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Lihat langsung tampilan ruang Rupopimu sebelum mulai.',
                    style: TextStyle(
                      color: SakuColors.inkMuted,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Live Personalized Rupopi Card Preview
                  Container(
                    height: 152,
                    decoration: BoxDecoration(
                      color: SakuColors.surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: SakuColors.border),
                      boxShadow: [
                        BoxShadow(
                          color: SakuColors.ink.withValues(alpha: 0.045),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(23),
                      child: Stack(
                        children: [
                          // Subtle top-right signature sky-lime aura
                          Positioned(
                            right: -24,
                            top: -28,
                            child: Container(
                              width: 148,
                              height: 148,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  colors: [
                                    SakuColors.limeSoft.withValues(alpha: 0.9),
                                    SakuColors.pastelSky.withValues(alpha: 0.35),
                                    SakuColors.surface.withValues(alpha: 0),
                                  ],
                                ),
                              ),
                            ),
                          ),

                          // Live peeking interactive Rupi
                          Positioned(
                            right: 8,
                            bottom: -6,
                            child: RupiInteractiveMascot(
                              width: 88,
                              height: 78,
                              mood: rupiMood,
                              isStarry: rupiMood == RupiMood.celebrating,
                              controller: _mascotCtrl,
                            ),
                          ),

                          // Live personalized details on the left
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 14, 92, 14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        'Halo, $previewName!',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: SakuColors.ink,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -0.2,
                                        ),
                                      ),
                                    ),
                                    if (pickedGoalAssets.isNotEmpty) ...[
                                      const SizedBox(width: 8),
                                      SizedBox(
                                        height: 22,
                                        width: (pickedGoalAssets
                                                    .take(3)
                                                    .length *
                                                15.0) +
                                            8,
                                        child: Stack(
                                          children: [
                                            for (var i = 0;
                                                i <
                                                    pickedGoalAssets
                                                        .take(3)
                                                        .length;
                                                i++)
                                              Positioned(
                                                left: i * 14.0,
                                                child: Container(
                                                  width: 22,
                                                  height: 22,
                                                  decoration: BoxDecoration(
                                                    color: SakuColors.surface,
                                                    shape: BoxShape.circle,
                                                    border: Border.all(
                                                      color: SakuColors.surface,
                                                      width: 1.5,
                                                    ),
                                                  ),
                                                  child: ClipOval(
                                                    child: Image.asset(
                                                      pickedGoalAssets[i],
                                                      fit: BoxFit.cover,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ],
                                ),

                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      previewAmountLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: SakuColors.inkMuted,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      SakuFormatters.rupiah(previewAmount),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: SakuColors.ink,
                                        fontSize: 23,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.7,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),

                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: SakuColors.limeSoft,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.calendar_today_rounded,
                                        size: 11,
                                        color: SakuColors.ink,
                                      ),
                                      const SizedBox(width: 5),
                                      Flexible(
                                        child: Text(
                                          'Siklus tiap tgl $_cycleDay',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: SakuColors.ink,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Grouped Minimalist Inputs Card
                  Container(
                    decoration: BoxDecoration(
                      color: SakuColors.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: SakuColors.border),
                    ),
                    child: Column(
                      children: [
                        _OnboardingFieldRow(
                          icon: Icons.person_outline_rounded,
                          label: 'Nama Panggilan',
                          errorText: _nameError,
                          trailing: hasValidName
                              ? const Icon(
                                  Icons.check_circle_rounded,
                                  size: 17,
                                  color: SakuColors.positiveBright,
                                )
                              : null,
                          child: TextField(
                            controller: _nameCtrl,
                            textCapitalization: TextCapitalization.words,
                            onChanged: (_) => setState(() {
                              _nameError = null;
                            }),
                            style: const TextStyle(
                              color: SakuColors.ink,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                            decoration: const InputDecoration(
                              hintText: 'Contoh: Avin',
                              hintStyle: TextStyle(
                                color: SakuColors.inkMuted,
                                fontWeight: FontWeight.w400,
                              ),
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                        if (!widget.isRevisitMode) ...[
                          const Divider(
                            height: 1,
                            indent: 46,
                            color: SakuColors.border,
                          ),
                          _OnboardingFieldRow(
                            icon: Icons.account_balance_wallet_outlined,
                            label: 'Saldo Awal Utama (opsional)',
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Text(
                                      'Rp ',
                                      style: TextStyle(
                                        color: SakuColors.inkMuted,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Expanded(
                                      child: TextField(
                                        controller: _balanceCtrl,
                                        keyboardType: const TextInputType
                                            .numberWithOptions(decimal: false),
                                        inputFormatters: const [
                                          RupiahInputFormatter(),
                                        ],
                                        onChanged: (_) => setState(() {
                                          _setupTouched = true;
                                        }),
                                        style: const TextStyle(
                                          color: SakuColors.ink,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                        ),
                                        decoration: const InputDecoration(
                                          hintText: '0',
                                          hintStyle: TextStyle(
                                            color: SakuColors.inkMuted,
                                            fontWeight: FontWeight.w400,
                                          ),
                                          isDense: true,
                                          contentPadding: EdgeInsets.zero,
                                          border: InputBorder.none,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: _quickBalancePresets.map((preset) {
                                    final active =
                                        currentBalance.round() == preset.amount;
                                    return _QuickAmountChip(
                                      label: 'Rp ${preset.label}',
                                      selected: active,
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        final formatted =
                                            SakuFormatters.formatPlainNumber(
                                          preset.amount,
                                        );
                                        _balanceCtrl.value = TextEditingValue(
                                          text: formatted,
                                          selection: TextSelection.collapsed(
                                            offset: formatted.length,
                                          ),
                                        );
                                        setState(() => _setupTouched = true);
                                        _mascotCtrl.jump();
                                      },
                                    );
                                  }).toList(),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const Divider(
                          height: 1,
                          indent: 46,
                          color: SakuColors.border,
                        ),
                        _OnboardingFieldRow(
                          icon: Icons.trending_up_rounded,
                          label: 'Target Pemasukan Bulanan (opsional)',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Text(
                                    'Rp ',
                                    style: TextStyle(
                                      color: SakuColors.inkMuted,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Expanded(
                                    child: TextField(
                                      controller: _incomeCtrl,
                                      keyboardType: const TextInputType
                                          .numberWithOptions(decimal: false),
                                      inputFormatters: const [
                                        RupiahInputFormatter(),
                                      ],
                                      onChanged: (_) => setState(() {
                                        _setupTouched = true;
                                      }),
                                      style: const TextStyle(
                                        color: SakuColors.ink,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                      decoration: const InputDecoration(
                                        hintText: '5.000.000',
                                        hintStyle: TextStyle(
                                          color: SakuColors.inkMuted,
                                          fontWeight: FontWeight.w400,
                                        ),
                                        isDense: true,
                                        contentPadding: EdgeInsets.zero,
                                        border: InputBorder.none,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: _quickIncomePresets.map((preset) {
                                  final active =
                                      currentIncome.round() == preset.amount;
                                  return _QuickAmountChip(
                                    label: 'Rp ${preset.label}',
                                    selected: active,
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      final formatted =
                                          SakuFormatters.formatPlainNumber(
                                        preset.amount,
                                      );
                                      _incomeCtrl.value = TextEditingValue(
                                        text: formatted,
                                        selection: TextSelection.collapsed(
                                          offset: formatted.length,
                                        ),
                                      );
                                      setState(() => _setupTouched = true);
                                      _mascotCtrl.jump();
                                    },
                                  );
                                }).toList(),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Payday / Allowance Cycle Selector with full 1-31 picker
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Tanggal gajian / kiriman rutin',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: SakuColors.ink,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: SakuColors.limeSoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Tiap tgl $_cycleDay',
                          style: const TextStyle(
                            color: SakuColors.ink,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ..._quickDays.map((day) {
                        final isSel = day == _cycleDay;
                        return BouncyTap(
                          scaleDown: 0.94,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              _cycleDay = day;
                              _setupTouched = true;
                            });
                            _mascotCtrl.jump();
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: isSel
                                  ? SakuColors.ink
                                  : SakuColors.softSurface,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Tgl $day',
                              style: TextStyle(
                                color: isSel ? Colors.white : SakuColors.ink,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        );
                      }),
                      BouncyTap(
                        scaleDown: 0.94,
                        onTap: _openCustomDayPickerSheet,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: isCustomDay
                                ? SakuColors.ink
                                : SakuColors.surface,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: isCustomDay
                                  ? SakuColors.ink
                                  : SakuColors.border,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.calendar_month_rounded,
                                size: 13.5,
                                color: isCustomDay
                                    ? Colors.white
                                    : SakuColors.inkSecondary,
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  isCustomDay ? 'Tgl $_cycleDay' : 'Lainnya',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: isCustomDay
                                        ? Colors.white
                                        : SakuColors.ink,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // Sticky Minimalist Pure-White Footer CTA
          Container(
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 16),
            decoration: const BoxDecoration(
              color: SakuColors.surface,
              border: Border(top: BorderSide(color: SakuColors.border)),
            ),
            child: BouncyTap(
              scaleDown: 0.97,
              onTap: _busy ? null : _submitSetup,
              child: Container(
                width: double.infinity,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: SakuColors.ink,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        widget.isRevisitMode
                            ? 'Simpan Preferensi'
                            : 'Mulai Pakai Rupopi',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMinimalTopBar({
    required double stepProgress,
    VoidCallback? onBack,
    String? trailingLabel,
    VoidCallback? onTrailingTap,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(
        children: [
          if (onBack != null)
            BouncyTap(
              scaleDown: 0.9,
              onTap: _busy ? null : onBack,
              child: Container(
                width: 38,
                height: 38,
                decoration: const BoxDecoration(
                  color: SakuColors.softSurface,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.arrow_back_rounded,
                  size: 19,
                  color: SakuColors.ink,
                ),
              ),
            )
          else
            const SizedBox(width: 38),
          Expanded(
            child: Center(
              child: Container(
                width: 88,
                height: 5,
                decoration: BoxDecoration(
                  color: SakuColors.softSurface,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: AnimatedFractionallySizedBox(
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    widthFactor: stepProgress,
                    child: Container(
                      decoration: BoxDecoration(
                        color: SakuColors.ink,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (trailingLabel != null && onTrailingTap != null)
            TextButton(
              onPressed: widget.isLoading ? null : onTrailingTap,
              style: TextButton.styleFrom(
                foregroundColor: SakuColors.inkMuted,
                minimumSize: const Size(38, 38),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: Text(
                trailingLabel,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            )
          else
            const SizedBox(width: 38),
        ],
      ),
    );
  }
}

class _MiniGoalOrb extends StatelessWidget {
  const _MiniGoalOrb({required this.assetPath});

  final String assetPath;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey<String>(assetPath),
      tween: Tween<double>(begin: 0.2, end: 1.0),
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOutBack,
      builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
      child: Container(
        width: 30,
        height: 30,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: SakuColors.ink.withValues(alpha: 0.08),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: ClipOval(
          child: Image.asset(
            assetPath,
            fit: BoxFit.cover,
            filterQuality: FilterQuality.medium,
          ),
        ),
      ),
    );
  }
}

class _QuickAmountChip extends StatelessWidget {
  const _QuickAmountChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return BouncyTap(
      scaleDown: 0.93,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? SakuColors.lime : SakuColors.softSurface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? SakuColors.limeDeep.withValues(alpha: 0.45)
                : Colors.transparent,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: SakuColors.ink,
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _OnboardingFieldRow extends StatelessWidget {
  const _OnboardingFieldRow({
    required this.icon,
    required this.label,
    required this.child,
    this.errorText,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final Widget child;
  final String? errorText;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              icon,
              size: 18,
              color: errorText != null ? SakuColors.danger : SakuColors.inkMuted,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: TextStyle(
                          color: errorText != null
                              ? SakuColors.danger
                              : SakuColors.inkMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (trailing != null) trailing!,
                  ],
                ),
                const SizedBox(height: 3),
                child,
                if (errorText != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    errorText!,
                    style: const TextStyle(
                      color: SakuColors.danger,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
