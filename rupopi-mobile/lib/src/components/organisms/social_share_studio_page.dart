import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/finance_planner_engine.dart';
import 'package:sakuflow/src/lib/insight_date_filter.dart';
import 'package:sakuflow/src/lib/social_share_card_data.dart';

import '../../data/savings_goal_model.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/finance_provider.dart';

/// Studio Bagikan Progres interaktif (`08A`–`08F`):
/// - 5 gaya kartu minimalist non-monoton (Halo Krim, Langit, Meja Hijau,
///   Editorial, Notch Terang/Malam)
/// - Toggle rasio `4:5` / `9:16` Story
/// - Toggle Mode Privasi ("Sembunyikan nominal") agar user PD share tanpa spill saldo
/// - Pemilih ekspresi maskot Rupi & interaksi sentuh kartu
class SocialShareStudioPage extends StatefulWidget {
  const SocialShareStudioPage({super.key, required this.payload});

  final SocialSharePayload payload;

  static Future<void> open(
    BuildContext context, {
    required SocialSharePayload payload,
  }) => Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => SocialShareStudioPage(payload: payload),
    ),
  );

  static Future<void> openStreak(
    BuildContext context, {
    required LoggingStreakSummary streak,
  }) => open(context, payload: SocialSharePayload.fromStreak(streak));

  static Future<void> openGoalAchieved(
    BuildContext context, {
    required SavingsGoalModel goal,
  }) => open(context, payload: SocialSharePayload.fromSavingsGoal(goal));

  static Future<void> openSpendingRecap(
    BuildContext context, {
    required FinanceProvider finance,
    required InsightDateFilter filter,
  }) {
    final filtered = finance.transactions
        .where((tx) => filter.matches(tx.occurredAt))
        .toList();
    final totalBudgetLimit = finance.currentMonthBudgets.fold<double>(
      0,
      (sum, b) => sum + b.limitAmount,
    );
    final activeGoals = finance.savingsGoals;
    final onTrackGoals = activeGoals
        .where((g) => g.isCompleted || g.progress >= 0.25)
        .length;
    return open(
      context,
      payload: SocialSharePayload.fromSpendingRecap(
        filter: filter,
        transactions: filtered,
        totalBudgetLimit: totalBudgetLimit,
        streakDays: finance.loggingStreak.currentStreakDays,
        activeGoalCount: activeGoals.length,
        onTrackGoalCount: onTrackGoals,
      ),
    );
  }

  @override
  State<SocialShareStudioPage> createState() => _SocialShareStudioPageState();
}

class _SocialShareStudioPageState extends State<SocialShareStudioPage> {
  final GlobalKey _posterKey = GlobalKey();
  final GlobalKey _shareButtonKey = GlobalKey();
  final RupiMascotController _rupiController = RupiMascotController();

  late ShareCardStyle _style = widget.payload.recommendedStyle;
  ShareCardAspect _aspect = ShareCardAspect.feed4x5;
  bool _hideAmounts = false;
  bool _curvedNotchNight = false;
  RupiMood _mood = RupiMood.celebrating;
  bool _isBusy = false;

  static const _moodChoices = <(RupiMood, String)>[
    (RupiMood.celebrating, 'Berbinar'),
    (RupiMood.happy, 'Menyapa'),
    (RupiMood.proud, 'Bangga'),
    (RupiMood.wink, 'Kedip'),
  ];

  @override
  void dispose() {
    _rupiController.dispose();
    super.dispose();
  }

  void _cycleStyleOnTap() {
    HapticFeedback.lightImpact();
    _rupiController.jump();
    final values = ShareCardStyle.values;
    final next = values[(values.indexOf(_style) + 1) % values.length];
    setState(() => _style = next);
  }

  Future<void> _share() async {
    if (_isBusy) return;
    final boundary = _posterKey.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary) return;

    final btn = _shareButtonKey.currentContext?.findRenderObject();
    final origin = btn is RenderBox && btn.hasSize
        ? btn.localToGlobal(Offset.zero) & btn.size
        : null;

    setState(() => _isBusy = true);
    try {
      await SocialShareService.share(
        boundary: boundary,
        kind: widget.payload.kind,
        caption: widget.payload.shareCaption(hideAmounts: _hideAmounts),
        origin: origin,
      );
    } catch (_) {
      if (!mounted) return;
      SakuToast.warning(
        context,
        title: 'Kartu belum bisa dibagikan',
        subtitle: 'Coba lagi sebentar ya',
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _save() async {
    if (_isBusy) return;
    final boundary = _posterKey.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary) return;

    setState(() => _isBusy = true);
    try {
      await SocialShareService.savePng(
        boundary: boundary,
        kind: widget.payload.kind,
      );
      if (!mounted) return;
      SakuToast.show(
        context,
        title: 'Kartu tersimpan',
        subtitle: 'Siap diunggah ke Story, WA Status, atau Threads',
        icon: Icons.check_circle_outline_rounded,
      );
    } catch (_) {
      if (!mounted) return;
      SakuToast.warning(
        context,
        title: 'Belum bisa menyimpan gambar',
        subtitle: 'Coba bagikan langsung dari tombol sebelah',
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenH = MediaQuery.sizeOf(context).height;
    final maxPreviewH = (screenH * 0.44).clamp(260.0, 420.0);

    return Scaffold(
      backgroundColor: SakuColors.softSurface,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Top bar: Close · Title · Aspect 4:5 / 9:16 toggle
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
              child: Row(
                children: [
                  RoundIconButton(
                    icon: Icons.close_rounded,
                    label: 'Tutup studio bagikan',
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const Expanded(
                    child: Text(
                      'Bagikan Progres',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: SakuColors.ink,
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: SakuColors.surface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: SakuColors.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final a in ShareCardAspect.values)
                          BouncyTap(
                            scaleDown: 0.94,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _aspect = a);
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: _aspect == a
                                    ? SakuColors.inkFill
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                a.label,
                                style: TextStyle(
                                  color: _aspect == a
                                      ? Colors.white
                                      : SakuColors.inkMuted,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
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

            // Interactive Preview Stage (tap card to poke Rupi & preview styles)
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 6,
                  ),
                  child: GestureDetector(
                    onTap: _cycleStyleOnTap,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: maxPreviewH),
                      child: FittedBox(
                        child: RepaintBoundary(
                          key: _posterKey,
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            switchInCurve: Curves.easeOutCubic,
                            child: SocialSharePoster(
                              key: ValueKey(
                                '$_style-$_aspect-$_hideAmounts-$_curvedNotchNight',
                              ),
                              payload: widget.payload,
                              style: _style,
                              aspect: _aspect,
                              hideAmounts: _hideAmounts,
                              mood: _mood,
                              curvedNotchNight: _curvedNotchNight,
                              mascotController: _rupiController,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // Interactive Controls Bottom Sheet
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                16 + MediaQuery.paddingOf(context).bottom,
              ),
              decoration: BoxDecoration(
                color: SakuColors.surface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                boxShadow: [
                  BoxShadow(
                    color: SakuColors.shadow.withValues(alpha: 0.06),
                    blurRadius: 24,
                    offset: const Offset(0, -8),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Style Swatches header + optional Siang/Malam toggle for Notch
                  Row(
                    children: [
                      const Text(
                        'Gaya kartu',
                        style: TextStyle(
                          color: SakuColors.ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (_style == ShareCardStyle.curvedNotch) ...[
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: SakuColors.softSurface,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (final (isNight, lbl) in const [
                                (false, 'Terang'),
                                (true, 'Malam'),
                              ])
                                BouncyTap(
                                  scaleDown: 0.94,
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    setState(() => _curvedNotchNight = isNight);
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 160),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _curvedNotchNight == isNight
                                          ? SakuColors.inkFill
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      lbl,
                                      style: TextStyle(
                                        color: _curvedNotchNight == isNight
                                            ? Colors.white
                                            : SakuColors.inkMuted,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ] else
                        const Expanded(
                          child: Text(
                            'Ketuk kartu untuk ganti',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              color: SakuColors.inkMuted,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final s in ShareCardStyle.values) ...[
                          BouncyTap(
                            scaleDown: 0.95,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _style = s);
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: s.chipBackground,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: _style == s
                                      ? SakuColors.ink
                                      : SakuColors.border,
                                  width: _style == s ? 1.8 : 1,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: s.chipDot,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    s.label,
                                    style: TextStyle(
                                      color: s.isDarkChip
                                          ? Colors.white
                                          : const Color(0xFF29222E),
                                      fontSize: 11.5,
                                      fontWeight: _style == s
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 7),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Rupi Expression Row
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        const Text(
                          'Rupi:',
                          style: TextStyle(
                            color: SakuColors.inkMuted,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 8),
                        for (final (m, lbl) in _moodChoices) ...[
                          ChoicePill(
                            label: lbl,
                            selected: _mood == m,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _mood = m);
                            },
                          ),
                          const SizedBox(width: 6),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Privacy Toggle Card ("Sembunyikan nominal")
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: SakuColors.softSurface,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _hideAmounts
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          size: 20,
                          color: SakuColors.ink,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _hideAmounts
                                    ? 'Nominal disembunyikan'
                                    : 'Sembunyikan nominal',
                                style: const TextStyle(
                                  color: SakuColors.ink,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const Text(
                                'Tetap PD share progres tanpa spill saldo',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: SakuColors.inkMuted,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch.adaptive(
                          value: _hideAmounts,
                          activeTrackColor: SakuColors.positiveBright,
                          onChanged: (v) {
                            HapticFeedback.selectionClick();
                            setState(() => _hideAmounts = v);
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // CTA Row: Simpan + Bagikan ke Story / WA
                  Row(
                    children: [
                      SizedBox(
                        width: 104,
                        height: 50,
                        child: OutlinedButton(
                          onPressed: _isBusy ? null : _save,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: SakuColors.ink,
                            side: const BorderSide(color: SakuColors.border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                          child: const Text(
                            'Simpan',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SizedBox(
                          key: _shareButtonKey,
                          height: 50,
                          child: ElevatedButton.icon(
                            onPressed: _isBusy ? null : _share,
                            icon: Icon(
                              Icons.ios_share_rounded,
                              size: 18,
                              color: SakuColors.lime,
                            ),
                            label: Text(
                              _isBusy
                                  ? 'Menyiapkan...'
                                  : (_hideAmounts
                                        ? 'Bagikan Tanpa Nominal'
                                        : 'Bagikan ke Story / WA'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: SakuColors.inkFill,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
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
      ),
    );
  }
}
