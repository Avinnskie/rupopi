import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/finance_planner_engine.dart';

import '../../data/home_widget_snapshot.dart';
import '../atoms/bouncy_tap.dart';
import '../atoms/rupi_rive_mascot.dart';
import '../atoms/widget_minimal_charts.dart';

/// Enam ekspresi hero Rupi pada widget homescreen 2x2 (Figma Bagian 09B).
enum RupiHeroExpression {
  active,
  atRisk,
  sleepy,
  tight,
  goalDone,
  privacy,
}

/// Widget pratinjau Hero Rupi 2x2 interaktif bergaya Fito (Figma Bagian 09A & 09B):
/// Rupi tampil besar (~70% bidang widget), latar warna ekspresif (termasuk sorot
/// lampu dramatis saat rawan putus), dan tombol mikrofon kontras di sudut kanan bawah.
class RupiHeroMoodCardPreview extends StatefulWidget {
  const RupiHeroMoodCardPreview({
    super.key,
    required this.expression,
    required this.title,
    required this.subtitle,
    this.showFlame = false,
    this.width = 166,
    this.height = 172,
    this.onTap,
  });

  final RupiHeroExpression expression;
  final String title;
  final String subtitle;
  final bool showFlame;
  final double? width;
  final double height;
  final VoidCallback? onTap;

  factory RupiHeroMoodCardPreview.fromSnapshot({
    Key? key,
    required HomeWidgetSnapshot snapshot,
    LoggingStreakStatus? statusOverride,
    RupiHeroExpression? expressionOverride,
    double? width,
    double height = 170,
    VoidCallback? onTap,
  }) {
    if (expressionOverride != null) {
      return switch (expressionOverride) {
        RupiHeroExpression.active => RupiHeroMoodCardPreview(
          key: key,
          expression: RupiHeroExpression.active,
          title: snapshot.streakDays > 0 ? snapshot.streakHeadline : '7 Hari',
          subtitle: 'Gas terus!',
          showFlame: true,
          width: width,
          height: height,
          onTap: onTap,
        ),
        RupiHeroExpression.atRisk => RupiHeroMoodCardPreview(
          key: key,
          expression: RupiHeroExpression.atRisk,
          title: snapshot.streakDays > 0 ? snapshot.streakHeadline : '3 Hari',
          subtitle: 'Jangan putus!',
          showFlame: true,
          width: width,
          height: height,
          onTap: onTap,
        ),
        RupiHeroExpression.sleepy => RupiHeroMoodCardPreview(
          key: key,
          expression: RupiHeroExpression.sleepy,
          title: '0 Hari',
          subtitle: 'Rupi kangen nih...',
          width: width,
          height: height,
          onTap: onTap,
        ),
        RupiHeroExpression.tight => RupiHeroMoodCardPreview(
          key: key,
          expression: RupiHeroExpression.tight,
          title: 'Eits, mepet!',
          subtitle: snapshot.hideBalance
              ? 'Sisa aman menipis'
              : snapshot.safeToSpendText,
          width: width,
          height: height,
          onTap: onTap,
        ),
        RupiHeroExpression.goalDone => RupiHeroMoodCardPreview(
          key: key,
          expression: RupiHeroExpression.goalDone,
          title: 'Akhirnya kebeli!',
          subtitle: 'Target 100% tercapai',
          width: width,
          height: height,
          onTap: onTap,
        ),
        RupiHeroExpression.privacy => RupiHeroMoodCardPreview(
          key: key,
          expression: RupiHeroExpression.privacy,
          title: 'Rahasia aman',
          subtitle: 'Mode privasi aktif',
          width: width,
          height: height,
          onTap: onTap,
        ),
      };
    }

    final effective = statusOverride?.name ?? snapshot.streakStatus;
    if (snapshot.hideBalance && statusOverride == null) {
      return RupiHeroMoodCardPreview(
        key: key,
        expression: RupiHeroExpression.privacy,
        title: 'Rahasia aman',
        subtitle: 'Mode privasi aktif',
        width: width,
        height: height,
        onTap: onTap,
      );
    }
    if (effective == 'atRisk') {
      return RupiHeroMoodCardPreview(
        key: key,
        expression: RupiHeroExpression.atRisk,
        title: snapshot.streakHeadline,
        subtitle: 'Jangan putus!',
        showFlame: snapshot.streakDays > 0,
        width: width,
        height: height,
        onTap: onTap,
      );
    }
    if (effective == 'broken') {
      return RupiHeroMoodCardPreview(
        key: key,
        expression: RupiHeroExpression.sleepy,
        title: snapshot.streakHeadline,
        subtitle: 'Rupi kangen nih...',
        width: width,
        height: height,
        onTap: onTap,
      );
    }
    if (snapshot.safeToSpendTight && statusOverride == null) {
      return RupiHeroMoodCardPreview(
        key: key,
        expression: RupiHeroExpression.tight,
        title: 'Eits, mepet!',
        subtitle: snapshot.safeToSpendText,
        width: width,
        height: height,
        onTap: onTap,
      );
    }
    if (snapshot.savingsProgressPct >= 100 && statusOverride == null) {
      return RupiHeroMoodCardPreview(
        key: key,
        expression: RupiHeroExpression.goalDone,
        title: 'Akhirnya kebeli!',
        subtitle: 'Target 100% tercapai',
        width: width,
        height: height,
        onTap: onTap,
      );
    }
    return RupiHeroMoodCardPreview(
      key: key,
      expression: RupiHeroExpression.active,
      title: snapshot.streakHeadline,
      subtitle: effective == 'onFire' ? 'Gas terus!' : snapshot.streakTagline,
      showFlame: snapshot.streakDays > 0 || effective == 'onFire',
      width: width,
      height: height,
      onTap: onTap,
    );
  }

  @override
  State<RupiHeroMoodCardPreview> createState() =>
      _RupiHeroMoodCardPreviewState();
}

class _RupiHeroMoodCardPreviewState extends State<RupiHeroMoodCardPreview> {
  final RupiMascotController _mascotCtrl = RupiMascotController();

  @override
  void dispose() {
    _mascotCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = _styleFor(widget.expression);
    return BouncyTap(
      scaleDown: 0.96,
      onTap: () {
        _mascotCtrl.jump();
        widget.onTap?.call();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        width: widget.width ?? double.infinity,
        height: widget.height,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: style.gradient,
          ),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: style.border),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(25),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final cardW = constraints.maxWidth.isFinite
                  ? constraints.maxWidth
                  : (widget.width ?? 160);
              final rupiW = (cardW * 0.86).clamp(112.0, 148.0);
              final rupiH = rupiW * 0.87;
              return Stack(
                children: [
                  if (widget.expression == RupiHeroExpression.atRisk)
                    const Positioned.fill(
                      child: CustomPaint(painter: _HeroSpotlightPainter()),
                    ),
                  // Maskot Rupi besar di bagian bawah (~70% bidang widget)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: -12,
                    child: Center(
                      child: RupiInteractiveMascot(
                        width: rupiW,
                        height: rupiH,
                        mood: style.mood,
                        isShy: widget.expression == RupiHeroExpression.privacy,
                        isStarry:
                            widget.expression == RupiHeroExpression.active ||
                            widget.expression == RupiHeroExpression.goalDone,
                        controller: _mascotCtrl,
                        interactive: false,
                        enableSound: false,
                        enableAutoBlink: false,
                      ),
                    ),
                  ),
              // Header ringkas 2 baris di atas
              Positioned(
                top: 13,
                left: 10,
                right: 10,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (widget.showFlame) ...[
                          Icon(
                            Icons.local_fire_department_rounded,
                            size: 16,
                            color: widget.expression == RupiHeroExpression.atRisk
                                ? const Color(0xFFFF8A4C)
                                : const Color(0xFFFF8F1F),
                          ),
                          const SizedBox(width: 3),
                        ],
                        Flexible(
                          child: Text(
                            widget.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: style.titleColor,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: style.subtitleColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              // Tombol Voice Mic kontras gelap + border putih + ikon emas
              Positioned(
                right: 10,
                bottom: 10,
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: const Color(0xFF231F29),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.92),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF14111B).withValues(alpha: 0.28),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.mic_rounded,
                    size: 15,
                    color: SakuColors.rupi,
                  ),
                ),
              ),
            ],
          );
            },
          ),
        ),
      ),
    );
  }

  static _HeroCardPalette _styleFor(RupiHeroExpression expr) => switch (expr) {
    RupiHeroExpression.active => const _HeroCardPalette(
      gradient: [Color(0xFFFFFDF4), Color(0xFFFFF5D4)],
      border: Color(0xFFF0E3BC),
      titleColor: Color(0xFF1D1922),
      subtitleColor: Color(0xFF8A6418),
      mood: RupiMood.celebrating,
    ),
    RupiHeroExpression.atRisk => const _HeroCardPalette(
      gradient: [Color(0xFF2C1629), Color(0xFF3F152D)],
      border: Color(0xFF52233E),
      titleColor: Color(0xFFF6F1F8),
      subtitleColor: Color(0xFFF5C2C7),
      mood: RupiMood.cautious,
    ),
    RupiHeroExpression.sleepy => const _HeroCardPalette(
      gradient: [Color(0xFFF5F7FC), Color(0xFFE7EEF9)],
      border: Color(0xFFDCE4F2),
      titleColor: Color(0xFF1D1922),
      subtitleColor: Color(0xFF5B677D),
      mood: RupiMood.sleepy,
    ),
    RupiHeroExpression.tight => const _HeroCardPalette(
      gradient: [Color(0xFFFFF5F2), Color(0xFFFFE8E2)],
      border: Color(0xFFF6D5CC),
      titleColor: Color(0xFF7A1F1F),
      subtitleColor: Color(0xFFB33A3A),
      mood: RupiMood.cautious,
    ),
    RupiHeroExpression.goalDone => const _HeroCardPalette(
      gradient: [Color(0xFFEEFCF5), Color(0xFFDBF6E9)],
      border: Color(0xFFC3EBD8),
      titleColor: Color(0xFF0F5132),
      subtitleColor: Color(0xFF2A7B56),
      mood: RupiMood.celebrating,
    ),
    RupiHeroExpression.privacy => const _HeroCardPalette(
      gradient: [Color(0xFF100F15), Color(0xFF171520)],
      border: Color(0xFF262330),
      titleColor: Color(0xFFF6F1F8),
      subtitleColor: Color(0xFF8E8899),
      mood: RupiMood.shy,
    ),
  };
}

/// Widget pratinjau Hero Rupi Panjang 4x2 (Figma Bagian 09A tengah & bawah):
/// Rupi besar di sisi kanan, kolom kiri lega dengan strip 5 hari terhubung,
/// info hemat di atas tombol pill `Catat Suara` tanpa saling menabrak.
class RupiHeroWidePreview extends StatefulWidget {
  const RupiHeroWidePreview({
    super.key,
    required this.snapshot,
    required this.isDark,
    required this.onToggleTheme,
    this.statusOverride,
  });

  final HomeWidgetSnapshot snapshot;
  final bool isDark;
  final VoidCallback onToggleTheme;
  final LoggingStreakStatus? statusOverride;

  @override
  State<RupiHeroWidePreview> createState() => _RupiHeroWidePreviewState();
}

class _RupiHeroWidePreviewState extends State<RupiHeroWidePreview> {
  final RupiMascotController _mascotCtrl = RupiMascotController();

  @override
  void dispose() {
    _mascotCtrl.dispose();
    super.dispose();
  }

  String get _effectiveStatus =>
      widget.statusOverride?.name ?? widget.snapshot.streakStatus;

  @override
  Widget build(BuildContext context) {
    final isRisk = _effectiveStatus == 'atRisk';
    final isBroken = _effectiveStatus == 'broken';
    final effectiveDark = widget.isDark || isRisk;
    final accent = isRisk ? const Color(0xFFFF837A) : SakuColors.rupi;
    final titleColor = isRisk
        ? const Color(0xFFF6F1F8)
        : widget.isDark
        ? SakuColors.rupi
        : const Color(0xFF1D1922);
    final muted = isRisk
        ? const Color(0xFFE6B8C2)
        : widget.isDark
        ? const Color(0xFF8E8899)
        : const Color(0xFF756E7F);
    final gradient = isRisk
        ? const [Color(0xFF2C1629), Color(0xFF3F152D)]
        : widget.isDark
        ? const [Color(0xFF0E0D11), Color(0xFF15131C)]
        : isBroken
        ? const [Color(0xFFF5F7FC), Color(0xFFE7EEF9)]
        : const [Color(0xFFFFFDF9), Color(0xFFFFF7E5)];
    final borderColor = isRisk
        ? const Color(0xFF52233E)
        : widget.isDark
        ? const Color(0xFF23202B)
        : isBroken
        ? const Color(0xFFDCE4F2)
        : const Color(0xFFEFE6D3);

    final tagline = widget.statusOverride == null
        ? (widget.snapshot.hideBalance
              ? 'Mode privasi aktif · Rupi jaga aman'
              : widget.snapshot.streakWideTagline)
        : switch (widget.statusOverride!) {
            LoggingStreakStatus.onFire => 'Rupi bangga! Gas terus',
            LoggingStreakStatus.atRisk => 'Jangan sampai putus hari ini!',
            LoggingStreakStatus.freshStart => 'Yuk mulai catat bareng Rupi',
            LoggingStreakStatus.broken => 'Rupi kangen! Yuk mulai lagi',
          };

    final mood = widget.snapshot.hideBalance && widget.statusOverride == null
        ? RupiMood.shy
        : switch (_effectiveStatus) {
            'onFire' => RupiMood.celebrating,
            'atRisk' => RupiMood.cautious,
            'broken' => RupiMood.sleepy,
            _ => RupiMood.happy,
          };

    final showVoucher =
        !widget.snapshot.hideBalance &&
        widget.snapshot.voucherSavingsText.isNotEmpty;

    return BouncyTap(
      scaleDown: 0.98,
      onTap: _mascotCtrl.jump,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 160),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: gradient,
          ),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: borderColor),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(25),
          child: Stack(
            children: [
              if (isRisk)
                const Positioned.fill(
                  child: CustomPaint(painter: _HeroSpotlightPainter()),
                ),
              // Maskot Rupi besar di kanan
              Positioned(
                right: -14,
                bottom: -14,
                child: RupiInteractiveMascot(
                  width: 152,
                  height: 132,
                  mood: mood,
                  isShy: mood == RupiMood.shy,
                  isStarry: mood == RupiMood.celebrating,
                  controller: _mascotCtrl,
                  interactive: false,
                  enableSound: false,
                  enableAutoBlink: false,
                ),
              ),
              // Konten kiri dengan padding kanan aman agar tidak pernah bertabrakan dengan Rupi
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 134, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            'STREAK CATAT',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: muted,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w500,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                        const SizedBox(width: 2),
                        GestureDetector(
                          onTap: widget.onToggleTheme,
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              effectiveDark
                                  ? Icons.wb_sunny_rounded
                                  : Icons.dark_mode_rounded,
                              size: 14,
                              color: effectiveDark ? SakuColors.rupi : muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 1),
                    Row(
                      children: [
                        if (!widget.isDark &&
                            (widget.snapshot.streakDays > 0 ||
                                _effectiveStatus == 'onFire' ||
                                isRisk)) ...[
                          Icon(
                            Icons.local_fire_department_rounded,
                            size: 18,
                            color: isRisk
                                ? const Color(0xFFFF8A4C)
                                : const Color(0xFFFF8F1F),
                          ),
                          const SizedBox(width: 4),
                        ],
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              widget.snapshot.streakHeadline,
                              style: TextStyle(
                                color: titleColor,
                                fontSize: widget.isDark ? 30 : 25,
                                fontWeight: widget.isDark
                                    ? FontWeight.w300
                                    : FontWeight.w700,
                                letterSpacing: -0.7,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      tagline,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 146),
                      child: WidgetMinimalStreakStrip(
                        mask: widget.snapshot.streakDaysMask,
                        labels: const [],
                        showLabels: false,
                        isDark: effectiveDark,
                        accent: accent,
                        showConnector: true,
                      ),
                    ),
                    if (showVoucher) ...[
                      const SizedBox(height: 5),
                      Text(
                        widget.snapshot.voucherSavingsText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: muted,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: SakuColors.rupi,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.mic_rounded,
                              size: 13,
                              color: Color(0xFF1D1922),
                            ),
                            SizedBox(width: 5),
                            Text(
                              'Catat Suara',
                              style: TextStyle(
                                color: Color(0xFF1D1922),
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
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
          ),
        ),
      ),
    );
  }
}

/// Galeri 2×3 bento 6 ekspresi otomatis Rupi (Figma Bagian 09B).
class RupiMoodGalleryStrip extends StatelessWidget {
  const RupiMoodGalleryStrip({
    super.key,
    this.selectedExpression,
    this.onSelectExpression,
  });

  final RupiHeroExpression? selectedExpression;
  final ValueChanged<RupiHeroExpression>? onSelectExpression;

  @override
  Widget build(BuildContext context) {
    const items = [
      (
        expr: RupiHeroExpression.active,
        title: 'Gas terus!',
        subtitle: '7 hari aktif',
      ),
      (
        expr: RupiHeroExpression.atRisk,
        title: 'Jangan putus!',
        subtitle: '3 hari · rawan',
      ),
      (
        expr: RupiHeroExpression.sleepy,
        title: 'Rupi kangen...',
        subtitle: 'Belum catat 2 hr',
      ),
      (
        expr: RupiHeroExpression.tight,
        title: 'Eits, mepet!',
        subtitle: 'Sisa aman tipis',
      ),
      (
        expr: RupiHeroExpression.goalDone,
        title: 'Akhirnya kebeli!',
        subtitle: 'Target 100%',
      ),
      (
        expr: RupiHeroExpression.privacy,
        title: 'Rahasia aman',
        subtitle: 'Mode privasi aktif',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Ekspresi Rupi di Homescreen',
          style: TextStyle(
            color: SakuColors.ink,
            fontSize: 15,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.25,
          ),
        ),
        const SizedBox(height: 2),
        const Text(
          'Berubah otomatis mengikuti kebiasaanmu · ketuk kartu untuk mencoba ekspresi Rupi',
          style: TextStyle(
            color: SakuColors.inkMuted,
            fontSize: 12,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 12),
        for (var row = 0; row < 3; row++) ...[
          if (row > 0) const SizedBox(height: 10),
          Row(
            children: [
              for (var col = 0; col < 2; col++) ...[
                if (col > 0) const SizedBox(width: 10),
                Expanded(
                  child: _buildMoodCell(items[row * 2 + col]),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildMoodCell(
    ({RupiHeroExpression expr, String title, String subtitle}) item,
  ) {
    final isSelected = selectedExpression == item.expr;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: EdgeInsets.all(isSelected ? 2 : 0),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        border: isSelected
            ? Border.all(color: SakuColors.ink, width: 2)
            : null,
      ),
      child: RupiHeroMoodCardPreview(
        expression: item.expr,
        title: item.title,
        subtitle: item.subtitle,
        height: 164,
        onTap: () => onSelectExpression?.call(item.expr),
      ),
    );
  }
}

class _HeroCardPalette {
  const _HeroCardPalette({
    required this.gradient,
    required this.border,
    required this.titleColor,
    required this.subtitleColor,
    required this.mood,
  });

  final List<Color> gradient;
  final Color border;
  final Color titleColor;
  final Color subtitleColor;
  final RupiMood mood;
}

class _HeroSpotlightPainter extends CustomPainter {
  const _HeroSpotlightPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * 0.06, size.height * 0.28)
      ..lineTo(size.width * 0.94, size.height * 0.28)
      ..lineTo(size.width * 0.80, size.height)
      ..lineTo(size.width * 0.20, size.height)
      ..close();

    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          SakuColors.rupi.withValues(alpha: 0.24),
          SakuColors.rupi.withValues(alpha: 0.08),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
