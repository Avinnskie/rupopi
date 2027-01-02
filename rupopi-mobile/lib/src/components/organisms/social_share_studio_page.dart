import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/finance_planner_engine.dart';
import 'package:sakuflow/src/lib/insight_date_filter.dart';
import 'package:sakuflow/src/lib/product_analytics.dart';
import 'package:sakuflow/src/lib/social_share_card_data.dart';

import '../../data/savings_goal_model.dart';
import '../atoms/index.dart';
import '../molecules/index.dart';
import '../providers/finance_provider.dart';

typedef _PosterKeys = ({
  GlobalKey combined,
  GlobalKey backdrop,
  GlobalKey sticker,
});

/// Studio Bagikan Progres interaktif ala Spotify (`08A`–`08F`):
/// - Karusel geser horizontal (`PageView`) untuk 5 gaya kartu dengan kartu
///   sebelah mengintip
/// - 4 bulatan warna latar Story (Sesuai, Sage, Krim, Malam)
/// - Toggle rasio `9:16` Story (default) / `4:5` Feed
/// - Toggle Mode Privasi ("Sembunyikan nominal") agar user PD share tanpa spill saldo
/// - Tombol langsung **IG Story** (stiker melayang transparan bebas sudut hitam
///   + latar penuh via native `ADD_TO_STORY`), **WhatsApp**, **Simpan**, & **Lainnya**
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
  final GlobalKey _shareDockKey = GlobalKey();
  final RupiMascotController _rupiController = RupiMascotController();
  late final Map<ShareCardStyle, _PosterKeys> _posterKeys = {
    for (final s in ShareCardStyle.values)
      s: (
        combined: GlobalKey(),
        backdrop: GlobalKey(),
        sticker: GlobalKey(),
      ),
  };

  late ShareCardStyle _style = widget.payload.recommendedStyle;
  late final PageController _pageController = PageController(
    initialPage: ShareCardStyle.values.indexOf(widget.payload.recommendedStyle),
    viewportFraction: 0.70,
  );
  ShareCardAspect _aspect = ShareCardAspect.story9x16;
  ShareBackdropMood _backdropMood = ShareBackdropMood.auto;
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
    _pageController.dispose();
    _rupiController.dispose();
    super.dispose();
  }

  _PosterKeys get _activeKeys => _posterKeys[_style]!;

  Rect? _shareOrigin() {
    final btn = _shareDockKey.currentContext?.findRenderObject();
    return btn is RenderBox && btn.hasSize
        ? btn.localToGlobal(Offset.zero) & btn.size
        : null;
  }

  void _selectStyle(ShareCardStyle style) {
    final idx = ShareCardStyle.values.indexOf(style);
    HapticFeedback.selectionClick();
    setState(() => _style = style);
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        idx,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _shareToInstagramStory() async {
    if (_isBusy) return;
    final keys = _activeKeys;
    final sticker = keys.sticker.currentContext?.findRenderObject();
    final combined = keys.combined.currentContext?.findRenderObject();
    final backdrop = keys.backdrop.currentContext?.findRenderObject();
    if (sticker is! RenderRepaintBoundary ||
        combined is! RenderRepaintBoundary) {
      return;
    }

    final (top, bottom) = _backdropMood.colorsFor(
      _style,
      curvedNight: _curvedNotchNight,
    );
    setState(() => _isBusy = true);
    try {
      await SocialShareService.shareToInstagramStory(
        stickerBoundary: sticker,
        backgroundBoundary:
            _aspect == ShareCardAspect.story9x16 &&
                backdrop is RenderRepaintBoundary
            ? backdrop
            : null,
        fallbackCombinedBoundary: combined,
        kind: widget.payload.kind,
        caption: widget.payload.shareCaption(hideAmounts: _hideAmounts),
        topColorHex: ShareBackdropMoodX.toHex(top),
        bottomColorHex: ShareBackdropMoodX.toHex(bottom),
        origin: _shareOrigin(),
      );
      ProductAnalytics.instance.log(
        ProductEvent.shareCardShared(channel: 'ig_story'),
      );
    } catch (_) {
      if (mounted) {
        SakuToast.warning(
          context,
          title: 'Gagal membuka IG Story',
          subtitle: 'Coba simpan gambar atau gunakan tombol Lainnya.',
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _shareToWhatsApp() async {
    if (_isBusy) return;
    final combined = _activeKeys.combined.currentContext?.findRenderObject();
    if (combined is! RenderRepaintBoundary) return;

    setState(() => _isBusy = true);
    try {
      await SocialShareService.shareToWhatsApp(
        combinedBoundary: combined,
        kind: widget.payload.kind,
        caption: widget.payload.shareCaption(hideAmounts: _hideAmounts),
        origin: _shareOrigin(),
      );
      ProductAnalytics.instance.log(
        ProductEvent.shareCardShared(channel: 'whatsapp'),
      );
    } catch (_) {
      if (mounted) {
        SakuToast.warning(
          context,
          title: 'Gagal membagikan ke WhatsApp',
          subtitle: 'Coba lagi sebentar ya.',
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _shareSystem() async {
    if (_isBusy) return;
    final combined = _activeKeys.combined.currentContext?.findRenderObject();
    if (combined is! RenderRepaintBoundary) return;

    setState(() => _isBusy = true);
    try {
      await SocialShareService.share(
        boundary: combined,
        kind: widget.payload.kind,
        caption: widget.payload.shareCaption(hideAmounts: _hideAmounts),
        origin: _shareOrigin(),
      );
      ProductAnalytics.instance.log(
        ProductEvent.shareCardShared(channel: 'system'),
      );
    } catch (_) {
      if (mounted) {
        SakuToast.warning(
          context,
          title: 'Belum bisa membagikan gambar',
          subtitle: 'Coba lagi sebentar ya.',
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _save() async {
    if (_isBusy) return;
    final combined = _activeKeys.combined.currentContext?.findRenderObject();
    if (combined is! RenderRepaintBoundary) return;

    setState(() => _isBusy = true);
    try {
      final path = await SocialShareService.savePng(
        boundary: combined,
        kind: widget.payload.kind,
      );
      ProductAnalytics.instance.log(
        ProductEvent.shareCardShared(channel: 'save'),
      );
      if (!mounted) return;
      SakuToast.show(
        context,
        title: 'Kartu Tersimpan',
        subtitle: path != null
            ? 'PNG penuh bebas sudut hitam siap diunggah.'
            : 'Siap dibagikan atau diunduh.',
        icon: Icons.check_circle_outline_rounded,
      );
    } catch (_) {
      if (mounted) {
        SakuToast.warning(
          context,
          title: 'Belum bisa menyimpan kartu',
          subtitle: 'Coba gunakan tombol bagikan langsung.',
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SakuColors.canvas,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Top Bar: Back + Title + 9:16 / 4:5 Ratio Switcher
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Row(
                children: [
                  RoundIconButton(
                    icon: Icons.arrow_back_rounded,
                    label: 'Kembali',
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                  const Expanded(
                    child: Text(
                      'Bagikan Progres',
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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

            // Swipeable Spotify-Style Story Preview Carousel
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                clipBehavior: Clip.none,
                itemCount: ShareCardStyle.values.length,
                onPageChanged: (index) {
                  HapticFeedback.selectionClick();
                  setState(() => _style = ShareCardStyle.values[index]);
                },
                itemBuilder: (context, index) {
                  final cardStyle = ShareCardStyle.values[index];
                  final isActive = cardStyle == _style;
                  final keys = _posterKeys[cardStyle]!;
                  return AnimatedScale(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    scale: isActive ? 1.0 : 0.91,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 200),
                      opacity: isActive ? 1.0 : 0.72,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(8, 10, 8, 22),
                          child: GestureDetector(
                            onTap: () {
                              if (!isActive) {
                                _selectStyle(cardStyle);
                              } else {
                                HapticFeedback.lightImpact();
                                _rupiController.jump();
                              }
                            },
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(
                                  color: SakuColors.border.withValues(
                                    alpha: isActive ? 0.8 : 0.4,
                                  ),
                                  width: 1,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: SakuColors.shadow.withValues(
                                      alpha: isActive ? 0.10 : 0.04,
                                    ),
                                    blurRadius: isActive ? 16 : 8,
                                    spreadRadius: -4,
                                    offset: const Offset(0, 8),
                                  ),
                                ],
                              ),
                              // ClipRRect hanya untuk tampilan pratinjau UI di
                              // luar RepaintBoundary, jadi PNG hasil ekspor
                              // tetap penuh tanpa sudut hitam!
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(24),
                                child: FittedBox(
                                  fit: BoxFit.contain,
                                  child: RepaintBoundary(
                                    key: keys.combined,
                                    child: SocialSharePoster(
                                      payload: widget.payload,
                                      style: cardStyle,
                                      aspect: _aspect,
                                      backdropMood: _backdropMood,
                                      hideAmounts: _hideAmounts,
                                      mood: _mood,
                                      curvedNotchNight: _curvedNotchNight,
                                      mascotController: isActive
                                          ? _rupiController
                                          : null,
                                      backdropBoundaryKey: keys.backdrop,
                                      stickerBoundaryKey: keys.sticker,
                                      clipOuterCorners: false,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            // 4 Spotify-Style Backdrop Color Circles right below carousel
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final moodOpt in ShareBackdropMood.values) ...[
                    BouncyTap(
                      scaleDown: 0.9,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _backdropMood = moodOpt);
                      },
                      child: Tooltip(
                        message: 'Latar ${moodOpt.label}',
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          width: 30,
                          height: 30,
                          padding: const EdgeInsets.all(2.5),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _backdropMood == moodOpt
                                  ? SakuColors.ink
                                  : SakuColors.border,
                              width: _backdropMood == moodOpt ? 2 : 1,
                            ),
                          ),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: moodOpt.swatchGradient(
                                  _style,
                                  curvedNight: _curvedNotchNight,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (moodOpt != ShareBackdropMood.values.last)
                      const SizedBox(width: 12),
                  ],
                ],
              ),
            ),

            // Interactive Controls Sheet + Direct Share Target Row
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(
                18,
                14,
                18,
                14 + MediaQuery.paddingOf(context).bottom,
              ),
              decoration: BoxDecoration(
                color: SakuColors.surface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                border: Border(
                  top: BorderSide(
                    color: SakuColors.border.withValues(alpha: 0.7),
                    width: 1,
                  ),
                ),
                boxShadow: [
                  BoxShadow(
                    color: SakuColors.shadow.withValues(alpha: 0.03),
                    blurRadius: 12,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Style header + Notch Terang/Malam toggle
                  Row(
                    children: [
                      const Text(
                        'Gaya kartu',
                        style: TextStyle(
                          color: SakuColors.ink,
                          fontSize: 12.5,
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
                                      vertical: 3,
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
                            'Geser kartu atau pilih gaya',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              color: SakuColors.inkMuted,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // 5 Style Chips synced with carousel
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final s in ShareCardStyle.values) ...[
                          BouncyTap(
                            scaleDown: 0.95,
                            onTap: () => _selectStyle(s),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 7,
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
                                    width: 7.5,
                                    height: 7.5,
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
                  const SizedBox(height: 8),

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
                  const SizedBox(height: 10),

                  // Privacy Mode Toggle Row ("Sembunyikan nominal")
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: SakuColors.softSurface,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _hideAmounts
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          size: 18,
                          color: SakuColors.ink,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _hideAmounts
                                ? 'Nominal disembunyikan'
                                : 'Sembunyikan nominal',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: SakuColors.ink,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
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
                  const SizedBox(height: 12),

                  // Spotify-Style Direct Share Target Row
                  Row(
                    key: _shareDockKey,
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _ShareTargetTile(
                        label: _isBusy ? 'Siapkan...' : 'IG Story',
                        gradient: const LinearGradient(
                          begin: Alignment.bottomLeft,
                          end: Alignment.topRight,
                          colors: [
                            Color(0xFFFEDA75),
                            Color(0xFFFA7E1E),
                            Color(0xFFD62976),
                            Color(0xFF962FBF),
                          ],
                        ),
                        icon: Icons.auto_awesome_rounded,
                        iconColor: Colors.white,
                        onTap: _isBusy ? null : _shareToInstagramStory,
                      ),
                      _ShareTargetTile(
                        label: 'WhatsApp',
                        color: const Color(0xFF25D366),
                        icon: Icons.chat_bubble_rounded,
                        iconColor: Colors.white,
                        onTap: _isBusy ? null : _shareToWhatsApp,
                      ),
                      _ShareTargetTile(
                        label: 'Simpan',
                        color: SakuColors.softSurface,
                        icon: Icons.download_rounded,
                        iconColor: SakuColors.ink,
                        onTap: _isBusy ? null : _save,
                      ),
                      _ShareTargetTile(
                        label: 'Lainnya',
                        color: SakuColors.inkFill,
                        icon: Icons.ios_share_rounded,
                        iconColor: SakuColors.lime,
                        onTap: _isBusy ? null : _shareSystem,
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

class _ShareTargetTile extends StatelessWidget {
  const _ShareTargetTile({
    required this.label,
    required this.icon,
    required this.iconColor,
    required this.onTap,
    this.color,
    this.gradient,
  });

  final String label;
  final IconData icon;
  final Color iconColor;
  final VoidCallback? onTap;
  final Color? color;
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) {
    return BouncyTap(
      scaleDown: 0.93,
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 50,
            height: 50,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: gradient == null ? color : null,
              gradient: gradient,
            ),
            child: Icon(icon, size: 22, color: iconColor),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: SakuColors.ink,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
