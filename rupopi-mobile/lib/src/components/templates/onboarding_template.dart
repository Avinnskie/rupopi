import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sakuflow/src/data/user_profile_model.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/auth_validators.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/rupopi_assets.dart';

import '../atoms/index.dart';
import '../organisms/profile_pages.dart';

/// Mengubah lagi tujuan pemakaian dan ritme keuangan dari Profil, dua langkah.
/// Akun baru memakai [FirstSetupTemplate], yang juga menyiapkan dompetnya.
class OnboardingTemplate extends StatefulWidget {
  const OnboardingTemplate({
    super.key,
    required this.initialName,
    this.initialUsageGoals = const [],
    this.initialCustomGoalNote,
    this.initialCycleDay = 1,
    this.initialMonthlyIncomeTarget = 0,
    required this.isLoading,
    required this.onComplete,
  });

  final String initialName;
  final List<String> initialUsageGoals;
  final String? initialCustomGoalNote;
  final int initialCycleDay;
  final double initialMonthlyIncomeTarget;
  final bool isLoading;
  final Future<void> Function({
    required String fullName,
    required double monthlyIncomeTarget,
    required int allowanceCycleDay,
    required List<String> usageGoals,
    String? customGoalNote,
  })
  onComplete;

  @override
  State<OnboardingTemplate> createState() => _OnboardingTemplateState();
}

class _OnboardingTemplateState extends State<OnboardingTemplate> {
  static const _quickDays = [1, 5, 10, 15, 25, 28];
  static const _quickIncomePresets = <({String label, int amount})>[
    (label: '3jt', amount: 3000000),
    (label: '5jt', amount: 5000000),
    (label: '10jt', amount: 10000000),
  ];

  late final TextEditingController _nameCtrl;
  late final TextEditingController _incomeCtrl;
  late final TextEditingController _customGoalCtrl;
  final RupiMascotController _mascotCtrl = RupiMascotController();

  int _step = 1; // 1 = tujuan pemakaian, 2 = ritme keuangan
  int _prevStep = 1;
  late Set<String> _selectedGoals;
  bool _showCustomGoalInput = false;
  late int _cycleDay;
  String? _nameError;
  bool _isSubmitting = false;
  bool _setupTouched = false;

  bool get _busy => widget.isLoading || _isSubmitting;

  @override
  void initState() {
    super.initState();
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
    _nameCtrl.dispose();
    _incomeCtrl.dispose();
    _customGoalCtrl.dispose();
    _mascotCtrl.dispose();
    super.dispose();
  }

  void _goToStep(int next) {
    final clamped = next.clamp(1, 2);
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

  void _handleSystemBack() =>
      _step == 1 ? Navigator.of(context).pop() : _goToStep(1);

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
            onBack: () => Navigator.of(context).pop(),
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
                                      ? SakuColors.inkFill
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
                  color: SakuColors.inkFill,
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

  Future<void> _pickCustomDay() async {
    final day = await MonthDayPage.open(context, selected: _cycleDay);
    if (day == null || !mounted) return;
    setState(() {
      _cycleDay = day;
      _setupTouched = true;
    });
    _mascotCtrl.jump();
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
    final currentIncome = SakuFormatters.parseRupiahInput(_incomeCtrl.text);
    final hasValidName =
        AuthValidators.validateName(_nameCtrl.text.trim()) == null;
    final isCustomDay = !_quickDays.contains(_cycleDay);
    final pickedGoalAssets = _selectedGoals.map(_assetForGoal).toList();
    final rupiMood = (_setupTouched || currentIncome > 0)
        ? RupiMood.celebrating
        : RupiMood.proud;

    return SafeArea(
      child: Column(
        children: [
          _buildMinimalTopBar(stepProgress: 1.0, onBack: () => _goToStep(1)),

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
                    'Perubahannya langsung terlihat di kartu ini.',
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
                          color: SakuColors.shadow.withValues(alpha: 0.045),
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
                                    SakuColors.pastelSky.withValues(
                                      alpha: 0.35,
                                    ),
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
                                        width:
                                            (pickedGoalAssets.take(3).length *
                                                15.0) +
                                            8,
                                        child: Stack(
                                          children: [
                                            for (
                                              var i = 0;
                                              i <
                                                  pickedGoalAssets
                                                      .take(3)
                                                      .length;
                                              i++
                                            )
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
                                    const Text(
                                      'Target bulanan',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: SakuColors.inkMuted,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      currentIncome > 0
                                          ? SakuFormatters.rupiah(currentIncome)
                                          : 'Belum diatur',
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
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: false,
                                          ),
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
                                  ? SakuColors.inkFill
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
                        onTap: _pickCustomDay,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: isCustomDay
                                ? SakuColors.inkFill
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
                  color: SakuColors.inkFill,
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
                        'Simpan Preferensi',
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
    required VoidCallback onBack,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(
        children: [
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
          ),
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
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            style: TextButton.styleFrom(
              foregroundColor: SakuColors.inkMuted,
              minimumSize: const Size(38, 38),
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: const Text(
              'Tutup',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),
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
              color: SakuColors.shadow.withValues(alpha: 0.08),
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
            color: selected ? SakuColors.onRupi : SakuColors.ink,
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
              color: errorText != null
                  ? SakuColors.danger
                  : SakuColors.inkMuted,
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
