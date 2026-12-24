import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/finance_planner_engine.dart';
import 'package:sakuflow/src/lib/home_widget_sync_service.dart';
import 'package:sakuflow/src/lib/rupopi_assets.dart';

import '../../data/home_widget_snapshot.dart';
import '../../data/savings_goal_model.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/index.dart';

/// Minimalist pure-white sheet in Profil allowing users to interactively
/// preview all 4 Rupopi home screen widgets (both 2x2 and 4x2 wide), toggle
/// privacy and light/dark card previews, force-refresh data, or pin widgets
/// directly on Android.
class HomeWidgetSettingsSheet extends StatefulWidget {
  const HomeWidgetSettingsSheet({super.key, this.syncService});

  final HomeWidgetSyncService? syncService;

  static Future<void> show(
    BuildContext context, {
    HomeWidgetSyncService? syncService,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SakuColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => HomeWidgetSettingsSheet(syncService: syncService),
    );
  }

  @override
  State<HomeWidgetSettingsSheet> createState() =>
      _HomeWidgetSettingsSheetState();
}

class _HomeWidgetSettingsSheetState extends State<HomeWidgetSettingsSheet> {
  HomeWidgetSyncService get _service =>
      widget.syncService ?? HomeWidgetSyncService.instance;

  bool _hideBalance = false;
  bool _previewDark = false;
  bool _canPinAndroid = false;
  bool _syncing = false;
  int _previewGoalIndex = 0;
  LoggingStreakStatus? _previewMoodOverride;

  @override
  void initState() {
    super.initState();
    _loadState();
  }

  Future<void> _loadState() async {
    await _service.initialize();
    final canPin = await _service.supportsAndroidPinning();
    if (!mounted) return;
    setState(() {
      _hideBalance = _service.hideBalanceOnWidget;
      _canPinAndroid = canPin;
    });
  }

  Future<void> _toggleHideBalance(
    bool value,
    FinanceProvider finance,
    String userName,
  ) async {
    setState(() => _hideBalance = value);
    await _service.setHideBalanceOnWidget(
      value,
      finance: finance,
      userName: userName,
    );
  }

  Future<void> _syncNow(FinanceProvider finance, String userName) async {
    setState(() => _syncing = true);
    try {
      await _service.syncFromFinance(
        finance,
        userName: userName,
        force: true,
      );
      if (!mounted) return;
      SakuToast.show(
        context,
        title: 'Widget homescreen diperbarui',
        subtitle: 'Data terbaru sudah dikirim ke semua widget Rupopi',
      );
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceProvider>();
    final auth = context.watch<AuthProvider>();
    final snapshot = HomeWidgetSnapshot.fromFinance(
      userName: auth.displayName,
      totalBalance: finance.totalBalance,
      safeToSpend: finance.safeToSpendSummary.safeToSpend,
      monthlyExpense: finance.currentMonthExpense,
      monthlyVoucherSavings: finance.currentMonthVoucherSavings,
      hideBalance: _hideBalance || finance.isTotalWalletBalanceHidden,
      streak: finance.loggingStreak,
      savingsGoals: finance.savingsGoals,
      billsDebts: finance.billsDebts,
      currentMonthBudgets: finance.currentMonthBudgets,
      spendByCategory: finance.currentMonthSpendByCategory,
    );
    final maxHeight = MediaQuery.sizeOf(context).height * 0.88;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SheetHandle(),
              const Text(
                'Widget Homescreen',
                style: TextStyle(
                  color: SakuColors.ink,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.45,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Tersedia ukuran 2x2 dan 4x2 panjang. Sentuh Rupi, ikon mata, tema, atau panah target langsung di widget untuk interaksi cepat.',
                style: TextStyle(
                  color: SakuColors.inkMuted,
                  fontSize: 12.5,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 14),

              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Privacy Toggle Card
                      Container(
                        padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
                        decoration: BoxDecoration(
                          color: SakuColors.subtleSurface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: SakuColors.border),
                        ),
                        child: Row(
                          children: [
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Sembunyikan Saldo di Widget',
                                    style: TextStyle(
                                      color: SakuColors.ink,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'Jaga privasi nominal di layar utama HP',
                                    style: TextStyle(
                                      color: SakuColors.inkMuted,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Switch.adaptive(
                              value: _hideBalance,
                              activeThumbColor: SakuColors.ink,
                              activeTrackColor: SakuColors.lime,
                              onChanged: (v) => _toggleHideBalance(
                                v,
                                finance,
                                auth.displayName,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Interactive mood preview selector for Streak widgets
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _MoodPreviewChip(
                              label: 'Mood Asli',
                              selected: _previewMoodOverride == null,
                              onTap: () =>
                                  setState(() => _previewMoodOverride = null),
                            ),
                            const SizedBox(width: 6),
                            _MoodPreviewChip(
                              label: 'Aktif',
                              selected:
                                  _previewMoodOverride ==
                                  LoggingStreakStatus.onFire,
                              onTap: () => setState(
                                () => _previewMoodOverride =
                                    LoggingStreakStatus.onFire,
                              ),
                            ),
                            const SizedBox(width: 6),
                            _MoodPreviewChip(
                              label: 'Rawan',
                              selected:
                                  _previewMoodOverride ==
                                  LoggingStreakStatus.atRisk,
                              onTap: () => setState(
                                () => _previewMoodOverride =
                                    LoggingStreakStatus.atRisk,
                              ),
                            ),
                            const SizedBox(width: 6),
                            _MoodPreviewChip(
                              label: 'Mulai',
                              selected:
                                  _previewMoodOverride ==
                                  LoggingStreakStatus.freshStart,
                              onTap: () => setState(
                                () => _previewMoodOverride =
                                    LoggingStreakStatus.freshStart,
                              ),
                            ),
                            const SizedBox(width: 6),
                            _MoodPreviewChip(
                              label: 'Kangen',
                              selected:
                                  _previewMoodOverride ==
                                  LoggingStreakStatus.broken,
                              onTap: () => setState(
                                () => _previewMoodOverride =
                                    LoggingStreakStatus.broken,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Preview 1: Streak & Rupi Panjang (4x2)
                      _WidgetPreviewHeader(
                        title: 'Streak & Rupi Panjang (4x2)',
                        canPin: _canPinAndroid,
                        onPin: () => _service.requestPinAndroidWidget(
                          HomeWidgetSnapshot.streakWideWidgetAndroidName,
                        ),
                      ),
                      const SizedBox(height: 8),
                      LoggingStreakCard(
                        streak: finance.loggingStreak,
                        previewStatusOverride: _previewMoodOverride,
                        interactiveMascot: true,
                      ),
                      const SizedBox(height: 16),

                      // Preview 2: Streak & Rupi (2x2)
                      _WidgetPreviewHeader(
                        title: 'Streak & Rupi (2x2)',
                        canPin: _canPinAndroid,
                        onPin: () => _service.requestPinAndroidWidget(
                          HomeWidgetSnapshot.streakWidgetAndroidName,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _StreakCompactPreviewCard(
                        snapshot: snapshot,
                        statusOverride: _previewMoodOverride,
                      ),
                      const SizedBox(height: 16),

                      // Preview 3: Saldo & Pintasan Cepat (4x2)
                      _WidgetPreviewHeader(
                        title: 'Saldo & Pintasan Cepat (4x2)',
                        canPin: _canPinAndroid,
                        onPin: () => _service.requestPinAndroidWidget(
                          HomeWidgetSnapshot.quickSummaryWidgetAndroidName,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _QuickSummaryWidgetPreviewCard(
                        snapshot: snapshot,
                        isDark: _previewDark,
                        onTogglePrivacy: () => _toggleHideBalance(
                          !_hideBalance,
                          finance,
                          auth.displayName,
                        ),
                        onToggleTheme: () =>
                            setState(() => _previewDark = !_previewDark),
                      ),
                      const SizedBox(height: 16),

                      // Preview 4: Tabungan & Tagihan + Budget (4x2)
                      _WidgetPreviewHeader(
                        title: 'Tabungan & Tagihan (4x2)',
                        canPin: _canPinAndroid,
                        onPin: () => _service.requestPinAndroidWidget(
                          HomeWidgetSnapshot.goalsBillsWidgetAndroidName,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _GoalsBillsWidgetPreviewCard(
                        snapshot: snapshot,
                        isDark: _previewDark,
                        goalIndex: _previewGoalIndex,
                        onCycleGoal: snapshot.savingsGoals.length > 1
                            ? () => setState(
                                () => _previewGoalIndex =
                                    (_previewGoalIndex + 1) %
                                    snapshot.savingsGoals.length,
                              )
                            : null,
                        onToggleTheme: () =>
                            setState(() => _previewDark = !_previewDark),
                      ),
                      const SizedBox(height: 18),

                      PillButton(
                        label: 'Perbarui Widget Sekarang',
                        variant: PillButtonVariant.darkSolid,
                        expand: true,
                        isLoading: _syncing,
                        onPressed: () => _syncNow(finance, auth.displayName),
                      ),
                      const SizedBox(height: 4),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MoodPreviewChip extends StatelessWidget {
  const _MoodPreviewChip({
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
      scaleDown: 0.94,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? SakuColors.ink : SakuColors.softSurface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? SakuColors.ink : SakuColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : SakuColors.inkSecondary,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _WidgetPreviewHeader extends StatelessWidget {
  const _WidgetPreviewHeader({
    required this.title,
    required this.canPin,
    required this.onPin,
  });

  final String title;
  final bool canPin;
  final VoidCallback onPin;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: SakuColors.inkSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (canPin)
          BouncyTap(
            scaleDown: 0.94,
            onTap: onPin,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
              decoration: BoxDecoration(
                color: SakuColors.softSurface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: SakuColors.border),
              ),
              child: const Text(
                'Pasang',
                style: TextStyle(
                  color: SakuColors.ink,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _StreakCompactPreviewCard extends StatelessWidget {
  const _StreakCompactPreviewCard({
    required this.snapshot,
    this.statusOverride,
  });

  final HomeWidgetSnapshot snapshot;
  final LoggingStreakStatus? statusOverride;

  String get _effectiveStatus => statusOverride?.name ?? snapshot.streakStatus;

  List<Color> get _gradientColors => switch (_effectiveStatus) {
    'onFire' => const [Color(0xFFFF6D00), Color(0xFFFF8F00), Color(0xFFFF7A00)],
    'atRisk' => const [Color(0xFF4F1610), Color(0xFF7B2117), Color(0xFFA92F1E)],
    'broken' => const [Color(0xFF2B82D9), Color(0xFF53A4F0), Color(0xFF83C3FF)],
    _ => const [Color(0xFF8348F6), Color(0xFF9F66FF), Color(0xFF743CE8)],
  };

  RupiMood get _mascotMood => switch (_effectiveStatus) {
    'onFire' => RupiMood.celebrating,
    'atRisk' => RupiMood.cautious,
    'broken' => RupiMood.sleepy,
    _ => RupiMood.wink,
  };

  Color get _checkColor => switch (_effectiveStatus) {
    'onFire' => const Color(0xFFFF7A00),
    'atRisk' => const Color(0xFF9C2518),
    'broken' => const Color(0xFF2B82D9),
    _ => const Color(0xFF7C3AED),
  };

  @override
  Widget build(BuildContext context) {
    final titleColor = _effectiveStatus == 'atRisk'
        ? const Color(0xFFFF9B8D)
        : Colors.white;
    final displayTagline = statusOverride == null
        ? snapshot.streakTagline
        : switch (statusOverride!) {
            LoggingStreakStatus.onFire => 'Hari ini aman!',
            LoggingStreakStatus.atRisk => 'Catat biar aman!',
            LoggingStreakStatus.freshStart => 'Yuk mulai catat!',
            LoggingStreakStatus.broken => 'Rupi kangen!',
          };

    return Container(
      width: 164,
      height: 154,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: _gradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(26),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Stack(
          children: [
            Positioned(
              right: -6,
              bottom: -6,
              child: RupiInteractiveMascot(
                width: 92,
                height: 82,
                mood: _mascotMood,
                isStarry: _effectiveStatus == 'onFire',
                interactive: true,
                enableAutoBlink: false,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.local_fire_department_rounded,
                        size: 20,
                        color: _effectiveStatus == 'onFire'
                            ? const Color(0xFFFFE066)
                            : titleColor,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          snapshot.streakHeadline,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: titleColor,
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ),
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.24),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.north_east_rounded,
                          size: 13,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    displayTagline,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.92),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  Row(
                    children: List.generate(5, (i) {
                      final done =
                          i < snapshot.streakDaysMask.length &&
                          snapshot.streakDaysMask[i] == '1';
                      final isToday = i == 4;
                      return Container(
                        width: 14,
                        height: 14,
                        margin: EdgeInsets.only(right: i == 4 ? 0 : 3),
                        decoration: BoxDecoration(
                          color: done
                              ? Colors.white
                              : Colors.white.withValues(
                                  alpha: isToday ? 0.2 : 0.3,
                                ),
                          shape: BoxShape.circle,
                          border: !done && isToday
                              ? Border.all(
                                  color: Colors.white.withValues(alpha: 0.9),
                                  width: 1.5,
                                )
                              : null,
                        ),
                        child: done
                            ? Icon(
                                Icons.check_rounded,
                                size: 9.5,
                                color: _checkColor,
                              )
                            : null,
                      );
                    }),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickSummaryWidgetPreviewCard extends StatelessWidget {
  const _QuickSummaryWidgetPreviewCard({
    required this.snapshot,
    required this.isDark,
    required this.onTogglePrivacy,
    required this.onToggleTheme,
  });

  final HomeWidgetSnapshot snapshot;
  final bool isDark;
  final VoidCallback onTogglePrivacy;
  final VoidCallback onToggleTheme;

  @override
  Widget build(BuildContext context) {
    final baseBg = isDark ? const Color(0xFF1D1721) : SakuColors.surface;
    final border = isDark ? const Color(0xFF3A3043) : const Color(0xFFECE8E4);
    final primaryFg = isDark ? Colors.white : SakuColors.ink;
    final mutedFg = isDark ? const Color(0xFFB9ADBF) : SakuColors.inkMuted;
    final circleBg = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : Colors.white.withValues(alpha: 0.86);
    final circleBorder = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : const Color(0xFFECE8E4);
    final badgeText = snapshot.hideBalance
        ? 'Saldo disembunyikan'
        : snapshot.voucherSavingsText.isNotEmpty
            ? snapshot.voucherSavingsText
            : snapshot.safeToSpendText;
    final badgeIcon = snapshot.hideBalance
        ? Icons.lock_rounded
        : snapshot.voucherSavingsText.isNotEmpty
            ? Icons.auto_awesome_rounded
            : Icons.verified_user_outlined;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      width: double.infinity,
      decoration: BoxDecoration(
        color: baseBg,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: (isDark ? Colors.black : const Color(0xFF8A5A00))
                .withValues(alpha: isDark ? 0.28 : 0.07),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(25),
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            // Luminous 08A Sky-Mint radial aura (Light) / Emerald-Obsidian aura (Dark)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0.92, -0.78),
                    radius: 1.25,
                    colors: isDark
                        ? const [
                            Color(0x4AB07A12),
                            Color(0x1C6A4A10),
                            Color(0x001D1721),
                          ]
                        : const [
                            Color(0xFFC5ECFF),
                            Color(0xFFE9F8FF),
                            Color(0x00FFFFFF),
                          ],
                    stops: const [0.0, 0.48, 1.0],
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0.84, 0.92),
                    radius: 0.95,
                    colors: isDark
                        ? const [
                            Color(0x2AFFC546),
                            Color(0x001D1721),
                          ]
                        : const [
                            Color(0x99FFEBC2),
                            Color(0x00FFFFFF),
                          ],
                  ),
                ),
              ),
            ),

            // Interactive Peeking Rupi Mascot (turns shy automatically when balance hidden!)
            Positioned(
              right: -6,
              top: 34,
              child: Transform.rotate(
                angle: 0.12,
                child: RupiInteractiveMascot(
                  width: 84,
                  height: 74,
                  isShy: snapshot.hideBalance,
                  isStarry:
                      !snapshot.hideBalance &&
                      snapshot.voucherSavingsText.isNotEmpty,
                  mood: RupiMood.happy,
                  interactive: true,
                  enableAutoBlink: false,
                ),
              ),
            ),

            // Foreground content
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: isDark
                              ? SakuColors.lime
                              : const Color(0xFF1B8FC4),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Total Saldo',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: mutedFg,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      BouncyTap(
                        scaleDown: 0.9,
                        onTap: onTogglePrivacy,
                        child: Container(
                          width: 27,
                          height: 27,
                          decoration: BoxDecoration(
                            color: circleBg,
                            shape: BoxShape.circle,
                            border: Border.all(color: circleBorder),
                          ),
                          child: Icon(
                            snapshot.hideBalance
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            size: 14,
                            color: primaryFg,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      BouncyTap(
                        scaleDown: 0.9,
                        onTap: onToggleTheme,
                        child: Container(
                          width: 27,
                          height: 27,
                          decoration: BoxDecoration(
                            color: circleBg,
                            shape: BoxShape.circle,
                            border: Border.all(color: circleBorder),
                          ),
                          child: Icon(
                            isDark
                                ? Icons.wb_sunny_rounded
                                : Icons.dark_mode_rounded,
                            size: 13.5,
                            color: isDark ? SakuColors.lime : SakuColors.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Padding(
                    padding: const EdgeInsets.only(right: 76),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        snapshot.totalBalanceText,
                        maxLines: 1,
                        style: TextStyle(
                          color: primaryFg,
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.7,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Padding(
                    padding: const EdgeInsets.only(right: 74),
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            snapshot.monthlyExpenseText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: mutedFg,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          flex: 2,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF3B2F1C)
                                  : SakuColors.limeSoft,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: isDark
                                    ? SakuColors.lime.withValues(alpha: 0.25)
                                    : const Color(0xFFFFDD8F),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  badgeIcon,
                                  size: 10.5,
                                  color: isDark
                                      ? SakuColors.lime
                                      : const Color(0xFF8A5A00),
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    badgeText,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: isDark
                                          ? SakuColors.lime
                                          : SakuColors.ink,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 4 Tactile Custom IP Quick-Action Tiles
                  Row(
                    children: [
                      Expanded(
                        child: _PreviewActionTile(
                          label: 'Catat',
                          assetPath: RupopiAssets.featCatat,
                          bg: isDark ? SakuColors.lime : SakuColors.ink,
                          fg: isDark ? SakuColors.ink : Colors.white,
                          borderColor: isDark
                              ? SakuColors.lime
                              : SakuColors.ink,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _PreviewActionTile(
                          label: 'Scan',
                          assetPath: RupopiAssets.featPindaiStruk,
                          bg: isDark
                              ? const Color(0xFF2C2432)
                              : Colors.white.withValues(alpha: 0.92),
                          fg: primaryFg,
                          borderColor: isDark
                              ? const Color(0xFF40354A)
                              : const Color(0xFFECE8E4),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _PreviewActionTile(
                          label: 'Suara',
                          icon: Icons.mic_rounded,
                          iconBadgeBg: isDark
                              ? SakuColors.lime
                              : SakuColors.ink,
                          iconColor: isDark
                              ? SakuColors.ink
                              : SakuColors.lime,
                          bg: isDark
                              ? const Color(0xFF3B2F1C)
                              : SakuColors.lime,
                          fg: isDark ? SakuColors.lime : SakuColors.ink,
                          borderColor: isDark
                              ? SakuColors.lime.withValues(alpha: 0.35)
                              : const Color(0xFFF0B02E),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _PreviewActionTile(
                          label: 'Top Up',
                          assetPath: RupopiAssets.featIsiSaldo,
                          bg: isDark
                              ? const Color(0xFF2C2432)
                              : Colors.white.withValues(alpha: 0.92),
                          fg: primaryFg,
                          borderColor: isDark
                              ? const Color(0xFF40354A)
                              : const Color(0xFFECE8E4),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PreviewActionTile extends StatelessWidget {
  const _PreviewActionTile({
    required this.label,
    required this.bg,
    required this.fg,
    required this.borderColor,
    this.assetPath,
    this.icon,
    this.iconBadgeBg,
    this.iconColor,
  });

  final String label;
  final Color bg;
  final Color fg;
  final Color borderColor;
  final String? assetPath;
  final IconData? icon;
  final Color? iconBadgeBg;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (assetPath != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Image.asset(
                assetPath!,
                width: 21,
                height: 21,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.medium,
              ),
            )
          else if (icon != null)
            Container(
              width: 21,
              height: 21,
              decoration: BoxDecoration(
                color: iconBadgeBg ?? fg.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Icon(icon, size: 13, color: iconColor ?? fg),
            ),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: fg,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              height: 1.05,
            ),
          ),
        ],
      ),
    );
  }
}

class _GoalsBillsWidgetPreviewCard extends StatelessWidget {
  const _GoalsBillsWidgetPreviewCard({
    required this.snapshot,
    required this.isDark,
    required this.goalIndex,
    required this.onCycleGoal,
    required this.onToggleTheme,
  });

  final HomeWidgetSnapshot snapshot;
  final bool isDark;
  final int goalIndex;
  final VoidCallback? onCycleGoal;
  final VoidCallback onToggleTheme;

  @override
  Widget build(BuildContext context) {
    final baseBg = isDark ? const Color(0xFF1D1721) : SakuColors.surface;
    final border = isDark ? const Color(0xFF3A3043) : const Color(0xFFECE8E4);
    final primaryFg = isDark ? Colors.white : SakuColors.ink;
    final mutedFg = isDark ? const Color(0xFFB9ADBF) : SakuColors.inkMuted;
    final circleBg = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : Colors.white.withValues(alpha: 0.90);
    final circleBorder = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : const Color(0xFFECE8E4);

    final billBg = snapshot.billIsUrgent
        ? (isDark ? const Color(0xFF33181D) : const Color(0xFFFFF1F2))
        : (isDark ? const Color(0xFF172230) : const Color(0xFFEEF5FF));
    final billBorder = snapshot.billIsUrgent
        ? (isDark ? const Color(0xFF5D262F) : const Color(0xFFFECDD3))
        : (isDark ? const Color(0xFF24344A) : const Color(0xFFDCE9FC));

    final budgetBg = snapshot.budgetIsWarning
        ? (isDark ? const Color(0xFF332714) : const Color(0xFFFFFBEB))
        : (isDark ? const Color(0xFF261F19) : const Color(0xFFFFF5EB));
    final budgetBorder = snapshot.budgetIsWarning
        ? (isDark ? const Color(0xFF5B451F) : const Color(0xFFFDE68A))
        : (isDark ? const Color(0xFF3D3125) : const Color(0xFFF5E2CC));

    final goals = snapshot.savingsGoals;
    final safeIdx = goals.isEmpty ? 0 : goalIndex % goals.length;
    final activeTitle = goals.isEmpty
        ? snapshot.savingsTitle
        : goals.length > 1
            ? '${goals[safeIdx].title} (${safeIdx + 1}/${goals.length})'
            : goals[safeIdx].title;
    final activePct = goals.isEmpty
        ? snapshot.savingsProgressPct
        : goals[safeIdx].progressPct;
    final activeCollected = goals.isEmpty
        ? snapshot.savingsCollectedText
        : goals[safeIdx].collectedText;
    final activeTarget = goals.isEmpty
        ? snapshot.savingsTargetText
        : goals[safeIdx].targetText;
    final activeGoalAsset = goals.isEmpty
        ? RupopiAssets.featTargetBaru
        : SavingsGoalModel.assetPathForIconKey(goals[safeIdx].iconKey);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      width: double.infinity,
      decoration: BoxDecoration(
        color: baseBg,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: (isDark ? Colors.black : const Color(0xFF8A5A00))
                .withValues(alpha: isDark ? 0.28 : 0.07),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(25),
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            // Soft Mint-Gold Top Aura (Light) / Forest-Obsidian Aura (Dark)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(-0.85, -0.85),
                    radius: 1.25,
                    colors: isDark
                        ? const [
                            Color(0x3DB07A12),
                            Color(0x001D1721),
                          ]
                        : const [
                            Color(0xFFFFEBC2),
                            Color(0x00FFFFFF),
                          ],
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0.95, -0.75),
                    radius: 0.9,
                    colors: isDark
                        ? const [
                            Color(0x1FFFC546),
                            Color(0x001D1721),
                          ]
                        : const [
                            Color(0xB8FFF3D1),
                            Color(0x00FFFFFF),
                          ],
                  ),
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top Savings Goal Hero with Custom Rupopi IP Icon
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(11),
                        child: Image.asset(
                          activeGoalAsset,
                          width: 36,
                          height: 36,
                          fit: BoxFit.cover,
                          filterQuality: FilterQuality.medium,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              activeTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: primaryFg,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    activeCollected,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: isDark
                                          ? SakuColors.lime
                                          : const Color(0xFF8A5A00),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  flex: 2,
                                  child: Text(
                                    activeTarget,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: mutedFg,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: SakuColors.lime,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '$activePct%',
                          style: const TextStyle(
                            color: SakuColors.ink,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      if (onCycleGoal != null) ...[
                        const SizedBox(width: 5),
                        BouncyTap(
                          scaleDown: 0.9,
                          onTap: onCycleGoal,
                          child: Container(
                            width: 25,
                            height: 25,
                            decoration: BoxDecoration(
                              color: circleBg,
                              shape: BoxShape.circle,
                              border: Border.all(color: circleBorder),
                            ),
                            child: Icon(
                              Icons.chevron_right_rounded,
                              size: 16,
                              color: primaryFg,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(width: 5),
                      BouncyTap(
                        scaleDown: 0.9,
                        onTap: onToggleTheme,
                        child: Container(
                          width: 25,
                          height: 25,
                          decoration: BoxDecoration(
                            color: circleBg,
                            shape: BoxShape.circle,
                            border: Border.all(color: circleBorder),
                          ),
                          child: Icon(
                            isDark
                                ? Icons.wb_sunny_rounded
                                : Icons.dark_mode_rounded,
                            size: 13,
                            color: isDark ? SakuColors.lime : SakuColors.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 9),

                  // Luminous Emerald-to-Lime Gradient Progress Capsule
                  Container(
                    height: 8,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF3A3043)
                          : const Color(0xFFECE8E4),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: activePct <= 0
                            ? 0.045
                            : (activePct / 100.0).clamp(0.05, 1.0),
                        child: Container(
                          height: 8,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [
                                Color(0xFFF0A020),
                                Color(0xFFFFB52E),
                                Color(0xFFFFC546),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Bottom Color-Coded Custom IP Bento Tiles (Tagihan & Budget)
                  Row(
                    children: [
                      Expanded(
                        child: _BentoInfoTile(
                          assetPath: RupopiAssets.featTagihan,
                          title: snapshot.billTitle,
                          subtitle: snapshot.billDueText,
                          bg: billBg,
                          borderColor: billBorder,
                          titleColor: primaryFg,
                          subtitleColor: snapshot.billIsUrgent
                              ? (isDark
                                    ? const Color(0xFFFCA5A5)
                                    : SakuColors.danger)
                              : mutedFg,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: _BentoInfoTile(
                          assetPath: RupopiAssets.featBudget,
                          title: snapshot.budgetTitleText,
                          subtitle: snapshot.budgetSubtitleText,
                          bg: budgetBg,
                          borderColor: budgetBorder,
                          titleColor: primaryFg,
                          subtitleColor: snapshot.budgetIsWarning
                              ? (isDark
                                    ? const Color(0xFFFCD34D)
                                    : SakuColors.warning)
                              : mutedFg,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BentoInfoTile extends StatelessWidget {
  const _BentoInfoTile({
    required this.assetPath,
    required this.title,
    required this.subtitle,
    required this.bg,
    required this.borderColor,
    required this.titleColor,
    required this.subtitleColor,
  });

  final String assetPath;
  final String title;
  final String subtitle;
  final Color bg;
  final Color borderColor;
  final Color titleColor;
  final Color subtitleColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset(
              assetPath,
              width: 26,
              height: 26,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.medium,
            ),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: titleColor,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.1,
                  ),
                ),
                const SizedBox(height: 1.5),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: subtitleColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
