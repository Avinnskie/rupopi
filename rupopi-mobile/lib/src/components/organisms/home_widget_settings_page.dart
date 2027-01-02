import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/finance_planner_engine.dart';
import 'package:sakuflow/src/lib/home_widget_sync_service.dart';

import '../../data/home_widget_snapshot.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/index.dart';

/// Halaman pengaturan Widget Homescreen di Profil: menampilkan pratinjau
/// langsung semua widget Rupopi bergaya minimalis, pengatur privasi & tema
/// widget (Gelap / Terang), sinkronisasi manual, serta tombol Pasang di Android.
class HomeWidgetSettingsPage extends StatefulWidget {
  const HomeWidgetSettingsPage({super.key, this.syncService});

  final HomeWidgetSyncService? syncService;

  static Future<void> open(
    BuildContext context, {
    HomeWidgetSyncService? syncService,
  }) => SakuPage.open<void>(
    context,
    (_) => HomeWidgetSettingsPage(syncService: syncService),
  );

  @override
  State<HomeWidgetSettingsPage> createState() => _HomeWidgetSettingsPageState();
}

class _HomeWidgetSettingsPageState extends State<HomeWidgetSettingsPage> {
  HomeWidgetSyncService get _service =>
      widget.syncService ?? HomeWidgetSyncService.instance;

  bool _hideBalance = false;
  bool _previewDark = true;
  bool _canPinAndroid = false;
  bool _syncing = false;
  int _previewGoalIndex = 0;
  LoggingStreakStatus? _previewMoodOverride;
  RupiHeroExpression? _previewExpressionOverride;
  int _pokeCount = 0;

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
      _previewDark = _service.darkThemeOnWidget;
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

  Future<void> _toggleWidgetTheme(
    bool isDark,
    FinanceProvider finance,
    String userName,
  ) async {
    setState(() => _previewDark = isDark);
    await _service.setDarkThemeOnWidget(
      isDark,
      finance: finance,
      userName: userName,
    );
  }

  Future<void> _syncNow(FinanceProvider finance, String userName) async {
    setState(() => _syncing = true);
    try {
      await _service.syncFromFinance(finance, userName: userName, force: true);
      if (!mounted) return;
      SakuToast.show(
        context,
        title: 'Widget homescreen diperbarui',
        subtitle: 'Data dan grafik terbaru sudah dikirim ke semua widget',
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
      isIncomplete: finance.safeToSpendSummary.isIncomplete,
      hasNoBalance: finance.safeToSpendSummary.hasNoBalance,
      monthlyExpense: finance.currentMonthExpense,
      monthlyVoucherSavings: finance.currentMonthVoucherSavings,
      hideBalance: _hideBalance || finance.isTotalWalletBalanceHidden,
      streak: finance.loggingStreak,
      savingsGoals: finance.savingsGoals,
      billsDebts: finance.billsDebts,
      currentMonthBudgets: finance.currentMonthBudgets,
      spendByCategory: finance.currentMonthSpendByCategory,
      transactions: finance.transactions,
    );
    final dailyLabels = snapshot.dailyLabels7d
        .split(',')
        .map((e) => e.trim())
        .toList(growable: false);

    return SakuPage(
      title: 'Widget Homescreen',
      footer: PillButton(
        label: 'Perbarui Widget Sekarang',
        expand: true,
        isLoading: _syncing,
        onPressed: () => _syncNow(finance, auth.displayName),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Kontrol ringkas Tema & Privasi Widget
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            decoration: BoxDecoration(
              color: SakuColors.subtleSurface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: SakuColors.border),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tema Widget',
                            style: TextStyle(
                              color: SakuColors.ink,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Sesuaikan dengan wallpaper layar utama HP',
                            style: TextStyle(
                              color: SakuColors.inkMuted,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _ThemeChoiceChip(
                      label: 'Gelap',
                      icon: Icons.dark_mode_rounded,
                      selected: _previewDark,
                      onTap: () =>
                          _toggleWidgetTheme(true, finance, auth.displayName),
                    ),
                    const SizedBox(width: 6),
                    _ThemeChoiceChip(
                      label: 'Terang',
                      icon: Icons.wb_sunny_rounded,
                      selected: !_previewDark,
                      onTap: () =>
                          _toggleWidgetTheme(false, finance, auth.displayName),
                    ),
                  ],
                ),
                const Divider(height: 18, color: SakuColors.border),
                Row(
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
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Rupi ikut menutup mata saat mode privasi aktif',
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
                      activeThumbColor: SakuColors.onRupi,
                      activeTrackColor: SakuColors.lime,
                      onChanged: (v) =>
                          _toggleHideBalance(v, finance, auth.displayName),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),

          // Bagian 1: Hero Rupi Interaktif (Homescreen Preview Stage ala Figma 09A & 09E)
          const _WidgetChapterHeader(
            badge: 'HERO INTERAKTIF',
            title: 'Rupi Besar di Layar Utama',
            subtitle:
                'Ketuk Rupi untuk sapaan interaktif · ketuk mikrofon gelap untuk langsung catat suara',
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _MoodPreviewChip(
                  label: 'Status Asli',
                  selected:
                      _previewMoodOverride == null &&
                      _previewExpressionOverride == null,
                  onTap: () => setState(() {
                    _previewMoodOverride = null;
                    _previewExpressionOverride = null;
                  }),
                ),
                const SizedBox(width: 6),
                _MoodPreviewChip(
                  label: 'Aktif',
                  selected: _previewMoodOverride == LoggingStreakStatus.onFire,
                  onTap: () => setState(() {
                    _previewMoodOverride = LoggingStreakStatus.onFire;
                    _previewExpressionOverride = RupiHeroExpression.active;
                  }),
                ),
                const SizedBox(width: 6),
                _MoodPreviewChip(
                  label: 'Rawan',
                  selected: _previewMoodOverride == LoggingStreakStatus.atRisk,
                  onTap: () => setState(() {
                    _previewMoodOverride = LoggingStreakStatus.atRisk;
                    _previewExpressionOverride = RupiHeroExpression.atRisk;
                  }),
                ),
                const SizedBox(width: 6),
                _MoodPreviewChip(
                  label: 'Kangen',
                  selected: _previewMoodOverride == LoggingStreakStatus.broken,
                  onTap: () => setState(() {
                    _previewMoodOverride = LoggingStreakStatus.broken;
                    _previewExpressionOverride = RupiHeroExpression.sleepy;
                  }),
                ),
                const SizedBox(width: 6),
                _MoodPreviewChip(
                  label: 'Mepet',
                  selected:
                      _previewExpressionOverride == RupiHeroExpression.tight,
                  onTap: () => setState(() {
                    _previewMoodOverride = null;
                    _previewExpressionOverride = RupiHeroExpression.tight;
                  }),
                ),
                const SizedBox(width: 6),
                _MoodPreviewChip(
                  label: 'Tercapai',
                  selected:
                      _previewExpressionOverride == RupiHeroExpression.goalDone,
                  onTap: () => setState(() {
                    _previewMoodOverride = LoggingStreakStatus.onFire;
                    _previewExpressionOverride = RupiHeroExpression.goalDone;
                  }),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Panggung pratinjau homescreen (2×2 sejajar + 4×2 panjang)
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _previewDark
                  ? const Color(0xFF1A1820)
                  : const Color(0xFFF3EFE8),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: _previewDark
                    ? const Color(0xFF2B2736)
                    : const Color(0xFFE6DFD4),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _WidgetPreviewHeader(
                  title: 'Streak & Rupi (2x2)',
                  canPin: _canPinAndroid,
                  onDarkStage: _previewDark,
                  onPin: () => _service.requestPinAndroidWidget(
                    HomeWidgetSnapshot.streakWidgetAndroidName,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: RupiHeroMoodCardPreview.fromSnapshot(
                        snapshot: snapshot,
                        statusOverride: _previewMoodOverride,
                        expressionOverride: _previewExpressionOverride,
                        height: 168,
                        onTap: () => setState(() => _pokeCount++),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: RupiHeroMoodCardPreview(
                        expression: snapshot.hideBalance
                            ? RupiHeroExpression.privacy
                            : (snapshot.savingsProgressPct >= 100
                                  ? RupiHeroExpression.goalDone
                                  : RupiHeroExpression.active),
                        title: snapshot.hideBalance
                            ? 'Tabungan aman'
                            : (snapshot.hasSavingsGoal
                                  ? snapshot.savingsTitle
                                  : 'Target baru'),
                        subtitle: snapshot.hideBalance
                            ? 'Nominal tersembunyi'
                            : (snapshot.hasSavingsGoal
                                  ? '${snapshot.savingsProgressPct}% terkumpul'
                                  : 'Mulai nabung yuk'),
                        height: 168,
                        onTap: () => setState(() => _pokeCount++),
                      ),
                    ),
                  ],
                ),
                if (_pokeCount > 0) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Rupi menyapamu ($_pokeCount×) · sentuh Rupi di homescreen untuk reaksi instan',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _previewDark
                          ? const Color(0xFFB3ACC0)
                          : SakuColors.inkMuted,
                      fontSize: 10.5,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                _WidgetPreviewHeader(
                  title: 'Streak & Rupi Panjang (4x2)',
                  canPin: _canPinAndroid,
                  onDarkStage: _previewDark,
                  onPin: () => _service.requestPinAndroidWidget(
                    HomeWidgetSnapshot.streakWideWidgetAndroidName,
                  ),
                ),
                const SizedBox(height: 8),
                RupiHeroWidePreview(
                  snapshot: snapshot,
                  isDark: _previewDark,
                  statusOverride: _previewMoodOverride,
                  onToggleTheme: () => _toggleWidgetTheme(
                    !_previewDark,
                    finance,
                    auth.displayName,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Bagian 2: Widget Grafik & Akses Cepat dengan Rupi Background (Figma 09C & 09D)
          const _WidgetChapterHeader(
            badge: 'GRAFIK & AKSES CEPAT',
            title: 'Rupi Lembut di Belakang Fitur',
            subtitle:
                'Grafik 7 hari, nominal, dan tombol 1-tap tetap tajam di depan siluet Rupi besar',
          ),
          const SizedBox(height: 14),

          // Preview 1: Catat Cepat (4x2) — Android
          if (defaultTargetPlatform != TargetPlatform.iOS) ...[
            _WidgetPreviewHeader(
              title: 'Catat Cepat (4x2)',
              canPin: _canPinAndroid,
              onPin: () => _service.requestPinAndroidWidget(
                HomeWidgetSnapshot.quickLogWidgetAndroidName,
              ),
            ),
            const SizedBox(height: 8),
            QuickLogWidgetPreview(
              state: _service.quickLogState(finance),
              isHidden: snapshot.hideBalance,
              isDark: _previewDark,
              dailyExpenses7d: snapshot.dailyExpenses7d,
              dailyLabels7d: dailyLabels,
              onTogglePrivacy: () =>
                  _toggleHideBalance(!_hideBalance, finance, auth.displayName),
              onToggleTheme: () =>
                  _toggleWidgetTheme(!_previewDark, finance, auth.displayName),
            ),
            const SizedBox(height: 18),
          ],

          // Preview 2: Saldo & Pintasan Cepat (4x2)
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
            dailyLabels: dailyLabels,
            isDark: _previewDark,
            onTogglePrivacy: () =>
                _toggleHideBalance(!_hideBalance, finance, auth.displayName),
            onToggleTheme: () =>
                _toggleWidgetTheme(!_previewDark, finance, auth.displayName),
          ),
          const SizedBox(height: 18),

          // Preview 3: Tabungan & Tagihan (4x2)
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
                        (_previewGoalIndex + 1) % snapshot.savingsGoals.length,
                  )
                : null,
            onToggleTheme: () =>
                _toggleWidgetTheme(!_previewDark, finance, auth.displayName),
          ),
          const SizedBox(height: 24),

          // Bagian 3: Galeri 2×3 Bento 6 Ekspresi Rupi (Figma 09B)
          RupiMoodGalleryStrip(
            selectedExpression: _previewExpressionOverride,
            onSelectExpression: (expr) {
              setState(() {
                _previewExpressionOverride = expr;
                _previewMoodOverride = switch (expr) {
                  RupiHeroExpression.active ||
                  RupiHeroExpression.goalDone => LoggingStreakStatus.onFire,
                  RupiHeroExpression.atRisk => LoggingStreakStatus.atRisk,
                  RupiHeroExpression.sleepy => LoggingStreakStatus.broken,
                  RupiHeroExpression.tight ||
                  RupiHeroExpression.privacy => null,
                };
              });
            },
          ),
        ],
      ),
    );
  }
}

class _ThemeChoiceChip extends StatelessWidget {
  const _ThemeChoiceChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return BouncyTap(
      scaleDown: 0.94,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? SakuColors.inkFill : SakuColors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? SakuColors.inkFill : SakuColors.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13,
              color: selected ? SakuColors.rupi : SakuColors.inkMuted,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : SakuColors.inkSecondary,
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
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
          color: selected ? SakuColors.inkFill : SakuColors.softSurface,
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
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _WidgetChapterHeader extends StatelessWidget {
  const _WidgetChapterHeader({
    required this.badge,
    required this.title,
    required this.subtitle,
  });

  final String badge;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          badge,
          style: const TextStyle(
            color: SakuColors.inkMuted,
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.9,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          title,
          style: const TextStyle(
            color: SakuColors.ink,
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.35,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: const TextStyle(
            color: SakuColors.inkMuted,
            fontSize: 12,
            height: 1.35,
          ),
        ),
      ],
    );
  }
}

class _WidgetPreviewHeader extends StatelessWidget {
  const _WidgetPreviewHeader({
    required this.title,
    required this.canPin,
    required this.onPin,
    this.onDarkStage = false,
  });

  final String title;
  final bool canPin;
  final VoidCallback onPin;
  final bool onDarkStage;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              color: onDarkStage
                  ? const Color(0xFFD6D0E0)
                  : SakuColors.inkSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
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
                color: onDarkStage
                    ? const Color(0xFF282433)
                    : SakuColors.softSurface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: onDarkStage
                      ? const Color(0xFF3A3548)
                      : SakuColors.border,
                ),
              ),
              child: Text(
                'Pasang',
                style: TextStyle(
                  color: onDarkStage ? Colors.white : SakuColors.ink,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _MinimalWidgetShell extends StatelessWidget {
  const _MinimalWidgetShell({
    required this.isDark,
    required this.child,
    this.backgroundMascot,
  });

  final bool isDark;
  final Widget child;
  final Widget? backgroundMascot;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 220),
    width: double.infinity,
    decoration: BoxDecoration(
      color: isDark ? const Color(0xFF0E0D11) : Colors.white,
      borderRadius: BorderRadius.circular(26),
      border: Border.all(
        color: isDark ? const Color(0xFF23202B) : const Color(0xFFEAE6E0),
      ),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(25),
      child: Stack(
        children: [
          if (backgroundMascot != null) backgroundMascot!,
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: child,
          ),
        ],
      ),
    ),
  );
}

class _VoiceFab extends StatelessWidget {
  const _VoiceFab({this.size = 44, this.iconSize = 20});

  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: const BoxDecoration(
      color: SakuColors.rupi,
      shape: BoxShape.circle,
    ),
    child: Icon(Icons.mic_rounded, size: iconSize, color: const Color(0xFF141218)),
  );
}

class _PreviewIcon extends StatelessWidget {
  const _PreviewIcon({
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => BouncyTap(
    scaleDown: 0.9,
    onTap: onTap,
    child: SizedBox(
      width: 28,
      height: 26,
      child: Icon(icon, size: 15, color: color),
    ),
  );
}

class _PreviewThemeIcon extends StatelessWidget {
  const _PreviewThemeIcon({required this.isDark, required this.onTap});

  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _PreviewIcon(
    icon: isDark ? Icons.wb_sunny_rounded : Icons.dark_mode_rounded,
    color: isDark ? SakuColors.rupi : const Color(0xFF756E7F),
    onTap: onTap,
  );
}

class _QuickSummaryWidgetPreviewCard extends StatelessWidget {
  const _QuickSummaryWidgetPreviewCard({
    required this.snapshot,
    required this.dailyLabels,
    required this.isDark,
    required this.onTogglePrivacy,
    required this.onToggleTheme,
  });

  final HomeWidgetSnapshot snapshot;
  final List<String> dailyLabels;
  final bool isDark;
  final VoidCallback onTogglePrivacy;
  final VoidCallback onToggleTheme;

  @override
  Widget build(BuildContext context) {
    final ink = isDark ? const Color(0xFFF6F1F8) : const Color(0xFF1D1922);
    final muted = isDark ? const Color(0xFF8E8899) : const Color(0xFF756E7F);
    final accentText = isDark ? SakuColors.rupi : const Color(0xFFA36A00);
    final pill = isDark
        ? const Color(0xFF17151E).withValues(alpha: 0.86)
        : const Color(0xFFF6F4F0).withValues(alpha: 0.88);
    final pillBorder = isDark
        ? const Color(0xFF332E40)
        : const Color(0xFFE3DDD3);
    final badgeText = snapshot.hideBalance
        ? 'Saldo disembunyikan'
        : snapshot.voucherSavingsText.isNotEmpty
        ? snapshot.voucherSavingsText
        : snapshot.safeToSpendText;

    return _MinimalWidgetShell(
      isDark: isDark,
      backgroundMascot: Positioned(
        right: -14,
        bottom: -6,
        child: IgnorePointer(
          child: Opacity(
            opacity: isDark ? 0.24 : 0.28,
            child: RupiInteractiveMascot(
              width: 182,
              height: 158,
              mood: snapshot.hideBalance ? RupiMood.shy : RupiMood.happy,
              interactive: false,
              enableSound: false,
              enableAutoBlink: false,
            ),
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            'Total saldo',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: muted,
                              fontSize: 11,
                              fontWeight: FontWeight.w400,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                        const SizedBox(width: 2),
                        _PreviewIcon(
                          icon: snapshot.hideBalance
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          color: muted,
                          onTap: onTogglePrivacy,
                        ),
                        _PreviewThemeIcon(
                          isDark: isDark,
                          onTap: onToggleTheme,
                        ),
                      ],
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        snapshot.totalBalanceText,
                        maxLines: 1,
                        style: TextStyle(
                          color: ink,
                          fontSize: 32,
                          fontWeight: FontWeight.w300,
                          letterSpacing: -0.9,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            badgeText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: snapshot.hideBalance ? muted : accentText,
                              fontSize: 11,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ),
                        if (!snapshot.hideBalance) ...[
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              '· ${snapshot.monthlyExpenseText}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: muted,
                                fontSize: 11,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const _VoiceFab(size: 42, iconSize: 19),
                  const SizedBox(height: 3),
                  Text(
                    'Suara',
                    style: TextStyle(
                      color: muted,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          WidgetMinimalSparkline(
            values: snapshot.dailyExpenses7d,
            labels: dailyLabels,
            isDark: isDark,
            isHidden: snapshot.hideBalance,
            height: 46,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final (idx, label) in ['Catat', 'Scan', 'Top Up'].indexed)
                Expanded(
                  child: Container(
                    height: 32,
                    margin: EdgeInsets.only(right: idx == 2 ? 0 : 6),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: pill,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: pillBorder),
                    ),
                    child: Text(
                      label,
                      maxLines: 1,
                      style: TextStyle(
                        color: ink,
                        fontSize: 11,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
                ),
            ],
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
    final ink = isDark ? const Color(0xFFF6F1F8) : const Color(0xFF1D1922);
    final muted = isDark ? const Color(0xFF8E8899) : const Color(0xFF756E7F);
    final pill = isDark
        ? const Color(0xFF17151E).withValues(alpha: 0.86)
        : const Color(0xFFF6F4F0).withValues(alpha: 0.88);
    final pillBorder = isDark
        ? const Color(0xFF332E40)
        : const Color(0xFFE3DDD3);
    final accentText = isDark ? SakuColors.rupi : const Color(0xFFA36A00);
    final danger = isDark ? const Color(0xFFFF837A) : const Color(0xFFC62828);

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

    return _MinimalWidgetShell(
      isDark: isDark,
      backgroundMascot: Positioned(
        right: -10,
        bottom: -8,
        child: IgnorePointer(
          child: Opacity(
            opacity: isDark ? 0.24 : 0.28,
            child: RupiInteractiveMascot(
              width: 152,
              height: 132,
              mood: snapshot.hideBalance
                  ? RupiMood.shy
                  : (activePct >= 50 ? RupiMood.celebrating : RupiMood.happy),
              interactive: false,
              enableSound: false,
              enableAutoBlink: false,
            ),
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          WidgetMinimalArcGauge(
            percent: activePct,
            isDark: isDark,
            size: 92,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            activeTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: ink,
                              fontSize: 14,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            snapshot.hideBalance
                                ? '$activePct% tercapai'
                                : '$activeCollected $activeTarget',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: muted,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w300,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (onCycleGoal != null)
                      _PreviewIcon(
                        icon: Icons.chevron_right_rounded,
                        color: muted,
                        onTap: onCycleGoal,
                      ),
                    _PreviewThemeIcon(isDark: isDark, onTap: onToggleTheme),
                    const SizedBox(width: 4),
                    const _VoiceFab(size: 34, iconSize: 16),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: pill,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: pillBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              snapshot.billTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: ink,
                                fontSize: 11,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              snapshot.billDueText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: snapshot.billIsUrgent ? danger : muted,
                                fontSize: 10,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: pill,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: pillBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              snapshot.budgetTitleText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: ink,
                                fontSize: 11,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              snapshot.budgetSubtitleText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: snapshot.budgetIsWarning
                                    ? accentText
                                    : muted,
                                fontSize: 10,
                                fontWeight: FontWeight.w400,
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
        ],
      ),
    );
  }
}
