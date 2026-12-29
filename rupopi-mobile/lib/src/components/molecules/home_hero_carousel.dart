import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/finance_planner_engine.dart';
import 'package:sakuflow/src/lib/formatters.dart';

import '../../data/bill_debt_model.dart';
import '../../data/budget_model.dart';
import '../../data/savings_goal_model.dart';
import '../../data/wallet_model.dart';
import '../atoms/index.dart';
import 'incomplete_balance_note.dart';
import 'wallet_picker_page.dart';

/// Swipeable hero container on Beranda combining 4 live cards:
/// 1. Total Saldo Semua Dompet (with wallet filter, hide toggle & Titipan split)
/// 2. Sisa Aman Belanja + quick entry to Coba Dulu & Susun Ulang
/// 3. Progress Rencana Tabungan (overall bar + top goal chip)
/// 4. Budget, Tagihan & Total Hemat Voucher bulan ini
class HomeHeroCarousel extends StatefulWidget {
  const HomeHeroCarousel({
    super.key,
    required this.displayedBalance,
    required this.activeWallet,
    required this.wallets,
    required this.totalSavings,
    required this.totalSavingsTarget,
    required this.savingsGoals,
    required this.budgets,
    required this.spendByCategory,
    required this.billsDebts,
    required this.safeToSpendSummary,
    required this.monthlyVoucherSavings,
    required this.obscureBalance,
    required this.onSelectWalletFilter,
    required this.onToggleObscure,
    required this.onFillBalanceTap,
    required this.onSavingsTap,
    required this.onWalletsTap,
    required this.onInsightTap,
    required this.onTryFirstTap,
    required this.onReplanTap,
  });

  final double displayedBalance;
  final WalletModel? activeWallet;
  final List<WalletModel> wallets;
  final double totalSavings;
  final double totalSavingsTarget;
  final List<SavingsGoalModel> savingsGoals;
  final List<BudgetModel> budgets;
  final Map<String, double> spendByCategory;
  final List<BillDebtModel> billsDebts;
  final SafeToSpendSummary safeToSpendSummary;
  final double monthlyVoucherSavings;
  final bool obscureBalance;
  final ValueChanged<String?> onSelectWalletFilter;
  final VoidCallback onToggleObscure;

  /// Mengisi saldo awal, bukan mencatat pemasukan.
  final VoidCallback onFillBalanceTap;
  final VoidCallback onSavingsTap;
  final VoidCallback onWalletsTap;
  final VoidCallback onInsightTap;
  final VoidCallback onTryFirstTap;
  final VoidCallback onReplanTap;

  @override
  State<HomeHeroCarousel> createState() => _HomeHeroCarouselState();
}

class _HomeHeroCarouselState extends State<HomeHeroCarousel> {
  late final PageController _pageController;
  int _currentPage = 0;

  static const _slideLabels = [
    'Saldo',
    'Sisa Aman',
    'Tabungan',
    'Budget & Tagihan',
  ];

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToPage(int index) {
    HapticFeedback.selectionClick();
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 228,
          child: PageView(
            controller: _pageController,
            physics: const BouncingScrollPhysics(),
            onPageChanged: (index) {
              HapticFeedback.selectionClick();
              setState(() => _currentPage = index);
            },
            children: [
              _buildBalanceSlideFrame(),
              _buildSlideFrame(_buildSafeToSpendSlide()),
              _buildSlideFrame(_buildSavingsProgressSlide()),
              _buildSlideFrame(_buildBudgetBillsSlide()),
            ],
          ),
        ),
        const SizedBox(height: 2),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(_slideLabels.length, (i) {
            final isActive = i == _currentPage;
            return Tooltip(
              message: 'Lihat ${_slideLabels[i]}',
              child: GestureDetector(
                onTap: () => _goToPage(i),
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 3.5, vertical: 4),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    width: isActive ? 22 : 16,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: isActive
                          ? SakuColors.ink
                          : SakuColors.inkMuted.withValues(alpha: 0.28),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildBalanceSlideFrame() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      child: Container(
        decoration: BoxDecoration(
          color: SakuColors.surface,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: SakuColors.border, width: 1),
          boxShadow: [
            BoxShadow(
              color: SakuColors.shadow.withValues(alpha: 0.05),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(27),
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              // Luminous top-right sky glow + bottom-right mint aura (08A)
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment(0.95, -0.75),
                      radius: 1.15,
                      colors: [
                        SakuColors.glowSky,
                        SakuColors.glowSkySoft,
                        SakuColors.clear,
                      ],
                      stops: [0.0, 0.45, 1.0],
                    ),
                  ),
                ),
              ),
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment(0.85, 1.05),
                      radius: 0.85,
                      colors: [
                        SakuColors.glowWarm,
                        SakuColors.clear,
                      ],
                    ),
                  ),
                ),
              ),
              // Interactive peeking Rupi mascot placed behind the button layer so
              // Dompet/Insight always receive taps first while touching/dragging
              // Rupi in the bottom-right corner passes straight through empty space!
              Positioned(
                right: -16,
                bottom: -10,
                child: Transform.rotate(
                  angle: 0.16,
                  child: RupiInteractiveMascot(
                    width: 148,
                    height: 130,
                    isShy: widget.obscureBalance,
                    mood: widget.safeToSpendSummary.isTight
                        ? RupiMood.cautious
                        : RupiMood.happy,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                child: SizedBox.expand(child: _buildBalanceSlide()),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSlideFrame(Widget content) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
      child: GlassSurface(
        showMeshGlow: true,
        padding: const EdgeInsets.all(18),
        borderRadius: 28,
        child: SizedBox.expand(child: content),
      ),
    );
  }

  Widget _buildBalanceSlide() {
    final entrusted = widget.safeToSpendSummary.totalEntrustedHeld;
    final hasEntrusted = widget.activeWallet == null && entrusted > 0;
    final wallet = widget.activeWallet;
    final unfilled = wallet == null
        ? widget.safeToSpendSummary.unfilledWallets
        : (wallet.isBalanceKnown ? 0 : 1);
    final isUnknown = wallet == null
        ? widget.safeToSpendSummary.hasNoBalance
        : unfilled > 0;
    final needsFilling = unfilled > 0 || widget.displayedBalance <= 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => WalletPickerPage.open(
                  context,
                  title: 'Tampilkan Saldo',
                  wallets: widget.wallets,
                  selectedId: widget.activeWallet?.id,
                  includeAllOption: true,
                  onSelected: widget.onSelectWalletFilter,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        widget.activeWallet == null
                            ? 'Total saldo'
                            : 'Saldo ${widget.activeWallet!.name}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: SakuColors.inkSecondary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: SakuColors.inkMuted,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: widget.onToggleObscure,
              borderRadius: BorderRadius.circular(999),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(
                  widget.obscureBalance
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 20,
                  color: SakuColors.ink,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (isUnknown)
          const Text(
            WalletModel.unfilledLabel,
            style: TextStyle(
              color: SakuColors.ink,
              fontSize: 27,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
              height: 1.25,
            ),
          )
        else
          HeroBalanceText(
            amount: widget.displayedBalance,
            fontSize: 31,
            obscured: widget.obscureBalance,
            uniformWeight: true,
          ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.only(right: 36),
          child: GestureDetector(
            onTap: needsFilling
                ? widget.onFillBalanceTap
                : () => _goToPage(1),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 5,
              ),
              decoration: BoxDecoration(
                color: SakuColors.glowPill,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    needsFilling
                        ? Icons.add_circle_outline_rounded
                        : hasEntrusted
                            ? Icons.handshake_outlined
                            : Icons.savings_outlined,
                    size: 13.5,
                    color: SakuColors.ink,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      needsFilling
                          ? isUnknown || unfilled == 0
                                ? 'Ketuk untuk isi saldonya'
                                : '$unfilled saldo belum diisi'
                          : widget.obscureBalance
                              ? hasEntrusted
                                  ? 'Termasuk uang titipan ${SakuFormatters.hiddenRupiah}'
                                  : 'Sisa aman & tabungan ${SakuFormatters.hiddenRupiah}'
                              : hasEntrusted
                                  ? 'Titipan ${SakuFormatters.compactRupiah(entrusted)} - Milikmu ${SakuFormatters.compactRupiah(widget.safeToSpendSummary.personalBalance)}'
                                  : widget.monthlyVoucherSavings > 0
                                      ? 'Hemat voucher ${SakuFormatters.compactRupiah(widget.monthlyVoucherSavings)} bulan ini'
                                      : 'Tabungan terkumpul ${SakuFormatters.compactRupiah(widget.totalSavings)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: SakuColors.ink,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 14,
                    color: SakuColors.inkSecondary,
                  ),
                ],
              ),
            ),
          ),
        ),
        const Spacer(),
        Padding(
          padding: const EdgeInsets.only(right: 68),
          child: Row(
            children: [
              Flexible(
                child: PillButton(
                  label: 'Dompet (${widget.wallets.length})',
                  icon: Icons.account_balance_rounded,
                  variant: PillButtonVariant.light,
                  compact: true,
                  onPressed: widget.onWalletsTap,
                ),
              ),
              const SizedBox(width: 8),
              PillButton(
                label: 'Insight',
                icon: Icons.arrow_forward_rounded,
                variant: PillButtonVariant.darkSolid,
                compact: true,
                onPressed: widget.onInsightTap,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSafeToSpendSlide() {
    final s = widget.safeToSpendSummary;
    final isTight = s.isTight;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              s.isIncomplete
                  ? Icons.hourglass_empty_rounded
                  : isTight
                      ? Icons.warning_amber_rounded
                      : Icons.verified_outlined,
              size: 16,
              color: s.isIncomplete
                  ? SakuColors.rupiDeep
                  : isTight
                      ? SakuColors.danger
                      : SakuColors.positive,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Sisa Aman (${s.daysUntilAllowance} hari ke kiriman)',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: SakuColors.inkSecondary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 8),
            StatusBadge(
              label: s.isIncomplete
                  ? 'Belum lengkap'
                  : isTight
                      ? 'Perlu Atur'
                      : 'Aman',
              color: s.isIncomplete
                  ? SakuColors.rupiDeep
                  : isTight
                      ? SakuColors.danger
                      : SakuColors.positive,
            ),
          ],
        ),
        const SizedBox(height: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            widget.obscureBalance && !s.hasNoBalance
                ? SakuFormatters.hiddenRupiah
                : s.amountLabel,
            style: TextStyle(
              color: isTight ? SakuColors.danger : SakuColors.ink,
              fontSize: s.hasNoBalance ? 25 : 28,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.9,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(height: 4),
        if (s.isIncomplete)
          IncompleteBalanceNote(
            isCompact: true,
            onTap: widget.onFillBalanceTap,
            unfilled: s.unfilledWallets,
          )
        else
          Text(
            widget.obscureBalance
                ? 'Setelah dikurangi titipan, tagihan & budget'
                : 'Titipan ${SakuFormatters.compactRupiah(s.totalEntrustedHeld)} - Tagihan ${SakuFormatters.compactRupiah(s.upcomingBillsDue)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: SakuColors.inkMuted,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        const Spacer(),
        Row(
          children: [
            Expanded(
              child: PillButton(
                label: 'Coba Dulu',
                icon: Icons.science_outlined,
                variant: PillButtonVariant.lime,
                compact: true,
                expand: true,
                onPressed: widget.onTryFirstTap,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PillButton(
                label: 'Susun Ulang',
                icon: Icons.tune_rounded,
                variant: PillButtonVariant.light,
                compact: true,
                expand: true,
                onPressed: widget.onReplanTap,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSavingsProgressSlide() {
    final totalTarget = widget.totalSavingsTarget;
    final progress = totalTarget > 0
        ? (widget.totalSavings / totalTarget).clamp(0.0, 1.0)
        : 0.0;
    final pct = (progress * 100).round();

    final sortedGoals = [...widget.savingsGoals]
      ..sort((a, b) => b.progress.compareTo(a.progress));
    final topGoal = sortedGoals.isNotEmpty ? sortedGoals.first : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.savings_rounded,
              size: 16,
              color: SakuColors.ink,
            ),
            const SizedBox(width: 6),
            const Expanded(
              child: Text(
                'Progress Rencana Tabungan',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: SakuColors.inkSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 8),
            StatusBadge(
              label: '$pct% tercapai',
              color: pct >= 100 ? SakuColors.positive : SakuColors.cardBlueDeep,
            ),
          ],
        ),
        const SizedBox(height: 10),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            widget.obscureBalance
                ? SakuFormatters.hiddenRupiah
                : SakuFormatters.rupiah(widget.totalSavings),
            style: const TextStyle(
              color: SakuColors.ink,
              fontSize: 27,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.9,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          totalTarget > 0
              ? 'Target total ${widget.obscureBalance ? SakuFormatters.hiddenRupiah : SakuFormatters.rupiah(totalTarget)}'
              : 'Belum ada target tabungan aktif',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: SakuColors.inkMuted,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 10),
        _AnimatedProgressStrip(
          progress: progress,
          barColor: SakuColors.positive,
          highlightColor: SakuColors.lime,
        ),
        const Spacer(),
        Row(
          children: [
            if (topGoal != null)
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: SakuColors.softSurface,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: Image.asset(
                          topGoal.assetPath,
                          width: 18,
                          height: 18,
                          fit: BoxFit.cover,
                          filterQuality: FilterQuality.medium,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          topGoal.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: SakuColors.ink,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${(topGoal.progress * 100).round()}%',
                        style: const TextStyle(
                          color: SakuColors.positive,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (sortedGoals.length > 1) ...[
                        const SizedBox(width: 4),
                        Text(
                          '+${sortedGoals.length - 1}',
                          style: const TextStyle(
                            color: SakuColors.inkMuted,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              )
            else
              const Expanded(
                child: Text(
                  'Buat target pertamamu',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: SakuColors.inkMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            const SizedBox(width: 10),
            PillButton(
              label: topGoal != null ? 'Lihat' : 'Buat',
              icon: Icons.arrow_forward_rounded,
              variant: topGoal != null
                  ? PillButtonVariant.light
                  : PillButtonVariant.darkSolid,
              compact: true,
              onPressed: widget.onSavingsTap,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildBudgetBillsSlide() {
    final totalBudgetLimit =
        widget.budgets.fold<double>(0, (sum, b) => sum + b.limitAmount);
    final totalBudgetSpent = widget.budgets.fold<double>(
      0,
      (sum, b) => sum + (widget.spendByCategory[b.categoryId] ?? 0),
    );
    final budgetRatio = totalBudgetLimit > 0
        ? (totalBudgetSpent / totalBudgetLimit).clamp(0.0, 1.0)
        : 0.0;
    final budgetPct = totalBudgetLimit > 0
        ? ((totalBudgetSpent / totalBudgetLimit) * 100).round()
        : 0;

    final budgetColor = budgetPct >= 100
        ? SakuColors.danger
        : budgetPct >= 80
            ? SakuColors.warning
            : SakuColors.positive;

    final unpaidItems = widget.billsDebts
        .where((b) => b.status != SettlementStatus.paid)
        .toList();
    final unpaidTotal =
        unpaidItems.fold<double>(0, (sum, b) => sum + b.remainingAmount);

    final badgeLabel = budgetPct >= 100
        ? 'Budget Penuh'
        : unpaidItems.isNotEmpty
            ? '${unpaidItems.length} Aktif'
            : 'Terkendali';
    final badgeColor = budgetPct >= 100
        ? SakuColors.danger
        : unpaidItems.isNotEmpty
            ? SakuColors.warning
            : SakuColors.positive;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.pie_chart_outline_rounded,
              size: 16,
              color: SakuColors.ink,
            ),
            const SizedBox(width: 6),
            const Expanded(
              child: Text(
                'Budget & Tagihan Bulan Ini',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: SakuColors.inkSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 8),
            StatusBadge(label: badgeLabel, color: badgeColor),
          ],
        ),
        const SizedBox(height: 12),

        // Budget usage row
        Row(
          children: [
            const Text(
              'Budget Terpakai',
              style: TextStyle(
                color: SakuColors.inkMuted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                totalBudgetLimit > 0
                    ? widget.obscureBalance
                        ? '$budgetPct% (${SakuFormatters.hiddenRupiah})'
                        : '$budgetPct% (${SakuFormatters.compactRupiah(totalBudgetSpent)} / ${SakuFormatters.compactRupiah(totalBudgetLimit)})'
                    : 'Belum diatur',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: TextStyle(
                  color: totalBudgetLimit > 0
                      ? SakuColors.ink
                      : SakuColors.inkMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        _AnimatedProgressStrip(
          progress: budgetRatio,
          barColor: budgetColor,
          highlightColor: budgetPct < 80
              ? SakuColors.lime
              : budgetColor.withValues(alpha: 0.75),
        ),
        const SizedBox(height: 10),

        // Unpaid bills/debts strip
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: SakuColors.softSurface,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Icon(
                unpaidItems.isEmpty
                    ? Icons.check_circle_rounded
                    : Icons.receipt_long_rounded,
                size: 16,
                color: unpaidItems.isEmpty
                    ? SakuColors.positive
                    : SakuColors.ink,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Tagihan & Hutang',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: SakuColors.inkSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                unpaidItems.isEmpty
                    ? 'Semua lunas'
                    : widget.obscureBalance
                        ? SakuFormatters.hiddenRupiah
                        : SakuFormatters.compactRupiah(unpaidTotal),
                style: TextStyle(
                  color: unpaidItems.isEmpty
                      ? SakuColors.positive
                      : SakuColors.ink,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
        const Spacer(),
        Row(
          children: [
            Expanded(
              child: Text(
                '${widget.budgets.length} Budget, ${widget.billsDebts.length} Tagihan',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: SakuColors.inkMuted,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            PillButton(
              label: 'Buka Rencana',
              icon: Icons.arrow_forward_rounded,
              variant: PillButtonVariant.light,
              compact: true,
              onPressed: widget.onSavingsTap,
            ),
          ],
        ),
      ],
    );
  }
}

class _AnimatedProgressStrip extends StatelessWidget {
  const _AnimatedProgressStrip({
    required this.progress,
    required this.barColor,
    required this.highlightColor,
  });

  final double progress;
  final Color barColor;
  final Color highlightColor;

  @override
  Widget build(BuildContext context) {
    final clamped = progress.clamp(0.0, 1.0);
    return Container(
      height: 8,
      width: double.infinity,
      decoration: BoxDecoration(
        color: SakuColors.softSurface,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: clamped),
          duration: const Duration(milliseconds: 520),
          curve: Curves.easeOutCubic,
          builder: (_, val, _) => FractionallySizedBox(
            widthFactor: val,
            child: Container(
              height: 8,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [highlightColor, barColor],
                ),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
