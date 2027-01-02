import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:sakuflow/src/lib/social_share_card_data.dart';

import '../atoms/index.dart';

/// Poster kartu bagikan sosial media Rupopi yang setia pada desain Figma
/// Bagian 08 (`08A`–`08F`) dengan arsitektur dua lapis ala Spotify:
/// 1. Latar penuh (`backdropBoundaryKey`) — 100% opaque bersudut siku (ZERO
///    sudut hitam saat diekspor ke IG Story / WA / Galeri).
/// 2. Stiker kartu melayang (`stickerBoundaryKey`) — sudut membulat transparan
///    asli + bayangan lembut untuk `interactive_asset_uri` Instagram Stories.
class SocialSharePoster extends StatelessWidget {
  const SocialSharePoster({
    super.key,
    required this.payload,
    required this.style,
    this.aspect = ShareCardAspect.story9x16,
    this.backdropMood = ShareBackdropMood.auto,
    this.hideAmounts = false,
    this.mood = RupiMood.celebrating,
    this.curvedNotchNight = false,
    this.mascotController,
    this.backdropBoundaryKey,
    this.stickerBoundaryKey,
    this.clipOuterCorners = false,
  });

  final SocialSharePayload payload;
  final ShareCardStyle style;
  final ShareCardAspect aspect;
  final ShareBackdropMood backdropMood;
  final bool hideAmounts;
  final RupiMood mood;
  final bool curvedNotchNight;
  final RupiMascotController? mascotController;

  /// Kunci opsional untuk menangkap latar penuh 9:16 secara terpisah (IG Story).
  final GlobalKey? backdropBoundaryKey;

  /// Kunci opsional untuk menangkap stiker kartu melayang bersudut transparan (IG Story).
  final GlobalKey? stickerBoundaryKey;

  /// Selalu `false` pada ekspor agar tidak pernah muncul sudut hitam di IG/WA.
  final bool clipOuterCorners;

  static const _ink = Color(0xFF29222E);
  static const _inkSecondary = Color(0xFF574E5E);
  static const _inkMuted = Color(0xFF776E7E);
  static const _rupi = Color(0xFFFFC546);

  TextStyle _serif({
    required double size,
    required Color color,
    FontStyle fontStyle = FontStyle.normal,
    double height = 1.08,
    double letterSpacing = -0.4,
  }) {
    try {
      return GoogleFonts.instrumentSerif(
        fontSize: size,
        color: color,
        fontStyle: fontStyle,
        height: height,
        letterSpacing: letterSpacing,
      );
    } catch (_) {
      return TextStyle(
        fontFamily: 'Georgia',
        fontSize: size,
        color: color,
        fontStyle: fontStyle,
        height: height,
        letterSpacing: letterSpacing,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = aspect.canvasSize;
    final isStory = aspect == ShareCardAspect.story9x16;

    final backdropWidget = _buildBackdrop(size, isStory: isStory);
    final stickerWidget = _buildFloatingCardSticker();

    final backdropLayer = backdropBoundaryKey != null
        ? RepaintBoundary(key: backdropBoundaryKey, child: backdropWidget)
        : backdropWidget;

    final stickerInner = Padding(
      // Ruang aman di sekeliling stiker agar drop shadow & Rupi pop-out tidak
      // pernah terpotong tepi kotak saat diekspor ke Instagram Stories.
      padding: EdgeInsets.fromLTRB(
        26,
        style == ShareCardStyle.popOutSky || style == ShareCardStyle.editorialGrid
            ? 34
            : 26,
        26,
        36,
      ),
      child: stickerWidget,
    );

    final stickerLayer = stickerBoundaryKey != null
        ? RepaintBoundary(key: stickerBoundaryKey, child: stickerInner)
        : stickerInner;

    final composed = SizedBox(
      width: size.width,
      height: size.height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          backdropLayer,
          Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: stickerLayer,
            ),
          ),
        ],
      ),
    );

    if (!clipOuterCorners) return composed;
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: composed,
    );
  }

  // =========================================================================
  // Lapisan 1: Latar Penuh Story/Feed (100% Opaque, Tanpa Sudut Transparan)
  // =========================================================================
  Widget _buildBackdrop(Size size, {required bool isStory}) {
    final (top, bottom) = backdropMood.colorsFor(
      style,
      curvedNight: curvedNotchNight,
    );
    final isDark = backdropMood.isDarkFor(style, curvedNight: curvedNotchNight);
    final showEditorialGrid =
        style == ShareCardStyle.editorialGrid &&
        backdropMood == ShareBackdropMood.auto;
    final showStars =
        backdropMood == ShareBackdropMood.midnight ||
        (style == ShareCardStyle.curvedNotch &&
            curvedNotchNight &&
            backdropMood == ShareBackdropMood.auto);

    final mid = Color.lerp(top, bottom, 0.50)!;
    return Container(
      width: size.width,
      height: size.height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0.0, 0.50, 1.0],
          colors: [top, mid, bottom],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Cahaya ambient lembut penuh kanvas (tanpa kotak kecil & tanpa
          // interpolasi ke Colors.transparent agar bebas cincin/patahan)
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: _smoothGlow(
                  color: isDark ? const Color(0xFFFFC546) : Colors.white,
                  opacity: isDark ? 0.11 : 0.42,
                  center: const Alignment(-0.78, -0.74),
                  radius: 1.05,
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: _smoothGlow(
                  color: isDark
                      ? const Color(0xFF41CAFA)
                      : const Color(0xFFFFD066),
                  opacity: isDark ? 0.10 : 0.16,
                  center: const Alignment(0.84, 0.78),
                  radius: 0.95,
                ),
              ),
            ),
          ),
          if (showEditorialGrid) ...[
            Positioned.fill(
              child: CustomPaint(
                painter: _GridLinesPainter(
                  step: 34,
                  color: const Color(0xFFCBC0EE).withValues(alpha: 0.62),
                ),
              ),
            ),
            Positioned(
              left: -58,
              top: isStory ? 205 : 108,
              child: Transform.rotate(
                angle: -0.14,
                child: Container(
                  width: 108,
                  height: 210,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF4DF).withValues(alpha: 0.88),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: _ink, width: 1.2),
                  ),
                ),
              ),
            ),
            Positioned(
              right: -58,
              top: isStory ? 155 : 64,
              child: Transform.rotate(
                angle: 0.12,
                child: Container(
                  width: 108,
                  height: 210,
                  decoration: BoxDecoration(
                    color: const Color(0xFFDFF5FE).withValues(alpha: 0.88),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: _ink, width: 1.2),
                  ),
                ),
              ),
            ),
          ],
          if (showStars)
            for (final s in const [
              (38.0, 56.0, 3.0),
              (96.0, 88.0, 2.0),
              (164.0, 44.0, 2.5),
              (288.0, 72.0, 3.0),
              (318.0, 128.0, 2.0),
              (58.0, 534.0, 2.5),
              (296.0, 564.0, 2.0),
            ])
              Positioned(
                left: s.$1,
                top: s.$2,
                child: Container(
                  width: s.$3,
                  height: s.$3,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.55),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          // Subtle bottom brand watermark on full 9:16 Story canvas
          if (isStory)
            Positioned(
              left: 0,
              right: 0,
              bottom: 34,
              child: Text(
                '${payload.footerTagline}  ·  rupopi.com',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.55)
                      : _inkSecondary.withValues(alpha: 0.62),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.2,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // =========================================================================
  // Lapisan 2: Stiker Kartu Melayang (Sudut Membulat Transparan Asli)
  // =========================================================================
  Widget _buildFloatingCardSticker() => switch (style) {
    ShareCardStyle.haloKrim =>
      hideAmounts && payload.kind != ShareCardKind.streak
          ? _buildPrivacyHaloCard()
          : _buildHaloKrimCard(),
    ShareCardStyle.popOutSky => _buildPopOutSkyCard(),
    ShareCardStyle.mejaHijau => _buildMejaHijauCard(),
    ShareCardStyle.editorialGrid => _buildEditorialGridCard(),
    ShareCardStyle.curvedNotch =>
      curvedNotchNight
          ? _buildCurvedNotchNightCard()
          : _buildCurvedNotchLightCard(),
  };

  BoxShadow _cardShadow({Color? color}) => BoxShadow(
    color: (color ?? _ink).withValues(alpha: 0.11),
    blurRadius: 20,
    spreadRadius: -4,
    offset: const Offset(0, 10),
  );

  /// Gradien radial mulus satu rona hingga alpha 0 (4 stop kurva ease-out)
  /// agar tidak pernah memunculkan cincin abu-abu atau patahan tepi.
  static RadialGradient _smoothGlow({
    required Color color,
    required double opacity,
    AlignmentGeometry center = Alignment.center,
    double radius = 0.85,
  }) => RadialGradient(
    center: center,
    radius: radius,
    stops: const [0.0, 0.35, 0.70, 1.0],
    colors: [
      color.withValues(alpha: opacity),
      color.withValues(alpha: opacity * 0.52),
      color.withValues(alpha: opacity * 0.14),
      color.withValues(alpha: 0.0),
    ],
  );

  // =========================================================================
  // 08A — Halo Krim (Concentric Halo Rings + Orbiting Days + Generous Space)
  // =========================================================================
  Widget _buildHaloKrimCard() {
    const cardW = 304.0;
    const cardH = 382.0;
    const dayLabels = ['Sn', 'Sl', 'Rb', 'Km', 'Jm', 'Sb', 'Mg'];
    const anglesDeg = [-145.0, -108.0, -68.0, -22.0, 22.0, 68.0, 138.0];
    const cx = cardW / 2;
    const cy = 132.0;

    return Container(
      width: cardW,
      height: cardH,
      decoration: BoxDecoration(
        color: const Color(0xFFFFFEFC),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFFEFE9E1), width: 1.2),
        boxShadow: [_cardShadow(color: const Color(0xFF4A3615))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(27),
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: _smoothGlow(
                    color: _rupi,
                    opacity: 0.28,
                    center: const Alignment(-0.85, -0.88),
                    radius: 0.92,
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: _smoothGlow(
                    color: const Color(0xFF41CAFA),
                    opacity: 0.14,
                    center: const Alignment(0.92, 0.42),
                    radius: 0.72,
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: CustomPaint(
                painter: _ConcentricHaloPainter(center: const Offset(cx, cy)),
              ),
            ),
            for (var i = 0; i < 7; i++)
              () {
                final rad = anglesDeg[i] * math.pi / 180;
                final radius = i.isEven ? 96.0 : 72.0;
                final active = i < payload.activeWeekDays.length
                    ? payload.activeWeekDays[i]
                    : false;
                final d = active ? 29.0 : 25.0;
                return Positioned(
                  left: cx + math.cos(rad) * radius - d / 2,
                  top: cy + math.sin(rad) * radius - d / 2,
                  child: Container(
                    width: d,
                    height: d,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: active
                          ? const Color(0xFFFFF5DC)
                          : const Color(0xFFF5F2EE),
                      border: Border.all(
                        color: active ? _rupi : const Color(0xFFE5DFD8),
                        width: active ? 1.4 : 1,
                      ),
                    ),
                    child: Text(
                      dayLabels[i],
                      style: TextStyle(
                        color: active
                            ? const Color(0xFF8C5A00)
                            : const Color(0xFF9E95A6),
                        fontSize: 9.5,
                        fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                      ),
                    ),
                  ),
                );
              }(),
            Positioned(
              left: cx - 48,
              top: cy - 48,
              child: Container(
                width: 96,
                height: 96,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.96),
                  border: Border.all(
                    color: const Color(0xFFF7E9D0),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF9A6500).withValues(alpha: 0.10),
                      blurRadius: 18,
                      offset: const Offset(0, 7),
                    ),
                  ],
                ),
                child: RupiInteractiveMascot(
                  width: 72,
                  height: 62,
                  mood: mood,
                  controller: mascotController,
                  enableSound: false,
                  interactive: false,
                ),
              ),
            ),
            Positioned(
              left: 18,
              top: 16,
              child: _pillBadge(
                payload.eyebrow,
                bg: const Color(0xFFFFF4D4),
                fg: const Color(0xFF9A6500),
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            payload.displayPrimary(hideAmounts: hideAmounts),
                            style: const TextStyle(
                              color: _ink,
                              fontSize: 38,
                              fontWeight: FontWeight.w600,
                              height: 1.05,
                              letterSpacing: -1.5,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          payload.displayUnit(hideAmounts: hideAmounts),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF8B8294),
                            fontSize: 16,
                            fontWeight: FontWeight.w400,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    payload.displaySubtitle(hideAmounts: hideAmounts),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _inkMuted,
                      fontSize: 11.5,
                      height: 1.4,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'rupopi.com',
                        style: TextStyle(
                          color: Color(0xFF9C93A4),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Flexible(
                        child: Text(
                          payload.periodLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            color: Color(0xFFB2A9BA),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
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

  // =========================================================================
  // 08F — Mode Privasi Bento Card (PD Share Tanpa Spill Nominal)
  // =========================================================================
  Widget _buildPrivacyHaloCard() {
    const cardW = 304.0;
    const cardH = 368.0;
    final tiles = payload.privacyTiles.isNotEmpty
        ? payload.privacyTiles
        : const [
            (label: 'Status', value: 'Aman', tint: Color(0xFFE2F6EC)),
            (label: 'Kebiasaan', value: 'Konsisten', tint: Color(0xFFFFF5DC)),
          ];

    return Container(
      width: cardW,
      height: cardH,
      decoration: BoxDecoration(
        color: const Color(0xFFFFFEFC),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFFECE8E2), width: 1.2),
        boxShadow: [_cardShadow()],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(27),
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: _smoothGlow(
                    color: const Color(0xFF8BE8B8),
                    opacity: 0.34,
                    center: const Alignment(0.88, -0.84),
                    radius: 0.88,
                  ),
                ),
              ),
            ),
            Positioned(
              right: 16,
              top: 20,
              child: RupiInteractiveMascot(
                width: 88,
                height: 76,
                mood: mood,
                controller: mascotController,
                enableSound: false,
                interactive: false,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _pillBadge(
                    'TANPA NOMINAL',
                    bg: const Color(0xFFF2EFEA),
                    fg: _inkSecondary,
                  ),
                  const SizedBox(height: 10),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      payload.displayPrimary(hideAmounts: true),
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 42,
                        fontWeight: FontWeight.w600,
                        height: 1.04,
                        letterSpacing: -1.6,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    width: 176,
                    child: Text(
                      payload.displaySubtitle(hideAmounts: true),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _inkSecondary,
                        fontSize: 12,
                        height: 1.35,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      for (var i = 0; i < tiles.length; i++) ...[
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: tiles[i].tint,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tiles[i].label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: _inkSecondary,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  tiles[i].value,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: _ink,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (i < tiles.length - 1) const SizedBox(width: 6),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '“Progresnya boleh dipamerin, saldonya tetap rahasia.”',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: _serif(
                      size: 15.5,
                      color: _inkSecondary,
                      fontStyle: FontStyle.italic,
                      height: 1.22,
                      letterSpacing: 0,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'rupopi.com',
                        style: TextStyle(
                          color: _ink,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Flexible(
                        child: Text(
                          payload.periodLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            color: Color(0xFF9C93A4),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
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

  // =========================================================================
  // 08B — Pop-Out Sky (Rupi breaking top edge of floating sticker!)
  // =========================================================================
  Widget _buildPopOutSkyCard() {
    const cardW = 304.0;
    const dayLabels = ['Sn', 'Sl', 'Rb', 'Km', 'Jm', 'Sb', 'Mg'];
    final pct = (payload.progress * 100).round().clamp(0, 100);
    final isStreak = payload.kind == ShareCardKind.streak;

    return SizedBox(
      width: cardW,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: cardW,
            margin: const EdgeInsets.only(top: 26),
            padding: const EdgeInsets.fromLTRB(18, 42, 18, 16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFDCF0FF), Color(0xFFF6FBFF), Colors.white],
                stops: [0, 0.44, 1],
              ),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.92),
                width: 1.5,
              ),
              boxShadow: [_cardShadow(color: const Color(0xFF0F4D84))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _pillBadge(
                  payload.eyebrow,
                  bg: Colors.white.withValues(alpha: 0.92),
                  fg: const Color(0xFF0F74A3),
                ),
                const SizedBox(height: 10),
                Text(
                  payload.headline,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                    letterSpacing: -0.6,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  payload.editorialAccent,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _serif(
                    size: 22,
                    color: _inkSecondary,
                    fontStyle: FontStyle.italic,
                    height: 1.14,
                  ),
                ),
                const SizedBox(height: 14),
                if (isStreak)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (var i = 0; i < 7; i++)
                        () {
                          final active = i < payload.activeWeekDays.length
                              ? payload.activeWeekDays[i]
                              : false;
                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 28,
                                height: 28,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: active
                                      ? _rupi
                                      : const Color(0xFFE7F0F7),
                                ),
                                child: active
                                    ? const Icon(
                                        Icons.check_rounded,
                                        size: 15,
                                        color: _ink,
                                      )
                                    : Container(
                                        width: 5,
                                        height: 5,
                                        decoration: const BoxDecoration(
                                          color: Color(0xFFB4C6D6),
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                dayLabels[i],
                                style: TextStyle(
                                  color: active ? _ink : _inkMuted,
                                  fontSize: 9.5,
                                  fontWeight: active
                                      ? FontWeight.w800
                                      : FontWeight.w500,
                                ),
                              ),
                            ],
                          );
                        }(),
                    ],
                  )
                else ...[
                  LayoutBuilder(
                    builder: (context, c) {
                      final fillW = (c.maxWidth * payload.progress).clamp(
                        8.0,
                        c.maxWidth,
                      );
                      return SizedBox(
                        height: 14,
                        child: Stack(
                          alignment: Alignment.centerLeft,
                          children: [
                            Container(
                              height: 6,
                              decoration: BoxDecoration(
                                color: const Color(0xFFDCEBF7),
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                            Container(
                              width: fillW,
                              height: 6,
                              decoration: BoxDecoration(
                                color: _rupi,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                            Positioned(
                              left: (fillW - 2.5).clamp(0, c.maxWidth - 2.5),
                              child: Container(
                                width: 2.5,
                                height: 13,
                                decoration: BoxDecoration(
                                  color: _ink,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Mulai',
                        style: TextStyle(
                          color: _inkMuted,
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const Text(
                        '50%',
                        style: TextStyle(
                          color: _inkMuted,
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        '$pct% · Kamu',
                        style: const TextStyle(
                          color: _ink,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  payload.displaySubtitle(hideAmounts: hideAmounts),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _inkSecondary,
                    fontSize: 11.5,
                    height: 1.4,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (payload.highlightBadge != null)
                      _pillBadge(
                        hideAmounts && payload.highlightBadge!.contains('Rp')
                            ? 'Progres terjaga'
                            : payload.highlightBadge!,
                        bg: const Color(0xFFF3F7FB),
                        fg: _ink,
                      ),
                    if (payload.secondaryBadge != null)
                      _pillBadge(
                        payload.secondaryBadge!,
                        bg: const Color(0xFFDCF3E6),
                        fg: const Color(0xFF15803D),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                const Divider(height: 1, color: Color(0xFFEAF1F7)),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        payload.footerTagline,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _inkMuted,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'rupopi.com',
                      style: TextStyle(
                        color: _ink,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Pop-Out Rupi menembus sisi atas stiker kartu!
          Positioned(
            right: 14,
            top: -12,
            child: Transform.rotate(
              angle: -0.10,
              child: RupiInteractiveMascot(
                width: 96,
                height: 82,
                mood: mood,
                controller: mascotController,
                enableSound: false,
                interactive: false,
              ),
            ),
          ),
          const Positioned(
            right: 108,
            top: 24,
            child: _SparkleStar(size: 14, fill: _ink),
          ),
          const Positioned(
            right: 4,
            top: 42,
            child: _SparkleStar(size: 20, fill: _rupi, stroke: _ink),
          ),
        ],
      ),
    );
  }

  // =========================================================================
  // 08C — Meja Hijau (Deep Forest Cutting Mat + Die-Cut Sticker + White Foot)
  // =========================================================================
  Widget _buildMejaHijauCard() {
    const cardW = 304.0;
    const cardH = 380.0;
    final cats = payload.topCategories;
    final primaryMetricText = payload.kind == ShareCardKind.streak
        ? '${payload.displayPrimary(hideAmounts: hideAmounts)} Hari'
        : payload.displayPrimary(hideAmounts: hideAmounts);
    final metricCaption = hideAmounts
        ? 'Mode privasi aktif'
        : (payload.kind == ShareCardKind.streak
              ? 'Streak catat'
              : payload.metricUnit);

    return Container(
      width: cardW,
      height: cardH,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        boxShadow: [_cardShadow(color: const Color(0xFF0A2116))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Column(
          children: [
            Expanded(
              flex: 66,
              child: Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF12402B), Color(0xFF1A5739)],
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _GridLinesPainter(
                          step: 22,
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 118,
                      top: 18,
                      child: _deskPin(12, const Color(0xFF8E6CEF)),
                    ),
                    Positioned(
                      left: 138,
                      top: 32,
                      child: _deskPin(10, const Color(0xFF41CAFA)),
                    ),
                    Positioned(
                      left: 162,
                      top: 22,
                      child: _deskPin(11, const Color(0xFFFF9248)),
                    ),
                    Positioned(
                      right: 14,
                      bottom: 24,
                      child: Transform.rotate(
                        angle: -0.09,
                        child: Container(
                          width: 96,
                          height: 86,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.28),
                                blurRadius: 16,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: RupiInteractiveMascot(
                            width: 78,
                            height: 68,
                            mood: mood,
                            controller: mascotController,
                            enableSound: false,
                            interactive: false,
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'rupopi',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: _pillBadge(
                                  payload.periodLabel.toUpperCase(),
                                  bg: Colors.white.withValues(alpha: 0.14),
                                  fg: const Color(0xFFE6F4EC),
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                          SizedBox(
                            width: 162,
                            child: Text(
                              payload.headline,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 21,
                                fontWeight: FontWeight.w700,
                                height: 1.18,
                                letterSpacing: -0.5,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          SizedBox(
                            width: 162,
                            child: Text(
                              payload.displaySubtitle(hideAmounts: hideAmounts),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFFA9E4C5),
                                fontSize: 10.5,
                                height: 1.35,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 10,
                            runSpacing: 4,
                            children: [
                              if (cats.isNotEmpty)
                                for (final c in cats)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 5.5,
                                        height: 5.5,
                                        decoration: BoxDecoration(
                                          color: c.color,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${c.label} ${c.percent}%',
                                        style: const TextStyle(
                                          color: Color(0xFFD6EFE0),
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  )
                              else
                                Text(
                                  payload.secondaryBadge ??
                                      payload.footerTagline,
                                  style: const TextStyle(
                                    color: Color(0xFFD6EFE0),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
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
            ),
            Expanded(
              flex: 34,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                metricCaption,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: _inkMuted,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 2),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  primaryMetricText,
                                  style: const TextStyle(
                                    color: _ink,
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.6,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (payload.highlightBadge != null)
                          Flexible(
                            child: _pillBadge(
                              hideAmounts &&
                                      payload.highlightBadge!.contains('Rp')
                                  ? 'Tanpa nominal'
                                  : payload.highlightBadge!,
                              bg: const Color(0xFFDCF3E6),
                              fg: const Color(0xFF15803D),
                            ),
                          ),
                      ],
                    ),
                    const Divider(height: 1, color: Color(0xFFF0ECE7)),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            payload.footerTagline,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _inkMuted,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'app.rupopi.com',
                          style: TextStyle(
                            color: _ink,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================================
  // 08D — Editorial Grid (Crisp Bordered White Card + Top Circular Rupi Stamp)
  // =========================================================================
  Widget _buildEditorialGridCard() {
    const cardW = 290.0;
    final serifQuote = switch (payload.kind) {
      ShareCardKind.goalAchieved => 'Coba dulu,\nnabung dulu,\nakhirnya\nkebeli.',
      ShareCardKind.streak => 'Satu catatan,\nsetiap hari,\njadi kebiasaan.',
      ShareCardKind.spendingRecap => 'Tercatat rapi,\nlebih tenang,\ntetap aman.',
    };
    final pillText = hideAmounts
        ? payload.displayPrimary(hideAmounts: true)
        : (payload.highlightBadge ?? payload.metricPrimary);

    return SizedBox(
      width: cardW,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Container(
            width: cardW,
            margin: const EdgeInsets.only(top: 32),
            padding: const EdgeInsets.fromLTRB(20, 46, 20, 18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: _ink, width: 1.5),
              boxShadow: [_cardShadow(color: const Color(0xFF29223D))],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    serifQuote,
                    textAlign: TextAlign.center,
                    style: _serif(
                      size: 34,
                      color: const Color(0xFF1F1926),
                      height: 1.04,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    const Text(
                      'Progres',
                      style: TextStyle(
                        color: _ink,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Transform.rotate(
                      angle: -0.07,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE2D8FA),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          pillText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _serif(
                            size: 16.5,
                            color: _ink,
                            fontStyle: FontStyle.italic,
                            height: 1.15,
                            letterSpacing: 0,
                          ),
                        ),
                      ),
                    ),
                    const Text(
                      'bareng Rupi',
                      style: TextStyle(
                        color: _ink,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(height: 1, color: Color(0xFFEFEBF7)),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        payload.headline,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _inkMuted,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'rupopi.com',
                      style: TextStyle(
                        color: _ink,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Circular Cream Rupi Stamp overlapping top edge
          Positioned(
            top: 0,
            child: Container(
              width: 66,
              height: 66,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFFFF8E7),
                border: Border.all(color: _ink, width: 1.5),
              ),
              child: Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _ink.withValues(alpha: 0.22),
                    width: 1,
                  ),
                ),
                child: RupiInteractiveMascot(
                  width: 42,
                  height: 36,
                  mood: mood,
                  controller: mascotController,
                  enableSound: false,
                  interactive: false,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================================
  // 08E Top — Curved Notch Mode Terang (Morning Sky + Organic S-Curve Notch)
  // =========================================================================
  Widget _buildCurvedNotchLightCard() {
    const cardW = 304.0;
    const cardH = 382.0;
    final cats = payload.topCategories;

    return Container(
      width: cardW,
      height: cardH,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [_cardShadow()],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          children: [
            Positioned(
              left: 10,
              right: 10,
              top: 10,
              height: 186,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xFF4DA8F5),
                        Color(0xFFA3DEFF),
                        Color(0xFFFAF2DB),
                      ],
                      stops: [0, 0.62, 1],
                    ),
                  ),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: _smoothGlow(
                              color: const Color(0xFFFFF5D1),
                              opacity: 0.75,
                              center: const Alignment(-0.75, -0.82),
                              radius: 0.95,
                            ),
                          ),
                        ),
                      ),
                      for (final f in const [
                        (32.0, 26.0, -0.4),
                        (76.0, 44.0, 0.3),
                        (212.0, 32.0, 0.35),
                        (244.0, 62.0, -0.5),
                      ])
                        Positioned(
                          left: f.$1,
                          top: f.$2,
                          child: Transform.rotate(
                            angle: f.$3,
                            child: Container(
                              width: 7,
                              height: 4,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.8),
                                borderRadius: BorderRadius.circular(1.5),
                              ),
                            ),
                          ),
                        ),
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 26,
                        child: Center(
                          child: RupiInteractiveMascot(
                            width: 106,
                            height: 92,
                            mood: mood,
                            controller: mascotController,
                            enableSound: false,
                            interactive: false,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 224,
              child: CustomPaint(
                painter: _CurvedNotchPainter(),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 36, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${payload.periodLabel}  ·  ${payload.eyebrow}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF8B8294),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        payload.headline,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _ink,
                          fontSize: 18.5,
                          fontWeight: FontWeight.w800,
                          height: 1.2,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        payload.displaySubtitle(hideAmounts: hideAmounts),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _inkMuted,
                          fontSize: 11,
                          height: 1.38,
                        ),
                      ),
                      const Spacer(),
                      const Divider(height: 1, color: Color(0xFFF1EDE8)),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (cats.isNotEmpty)
                            SizedBox(
                              width: 104,
                              height: 30,
                              child: Stack(
                                children: [
                                  for (var i = 0; i < cats.length; i++)
                                    Positioned(
                                      left: i * 21.0,
                                      child: Container(
                                        width: 30,
                                        height: 30,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: Colors.white,
                                          border: Border.all(
                                            color: Colors.white,
                                            width: 2,
                                          ),
                                        ),
                                        child: CategoryAvatar(
                                          icon: Icons.circle,
                                          color: cats[i].color,
                                          assetPath: cats[i].assetPath,
                                          size: 26,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            )
                          else
                            Flexible(
                              child: Text(
                                payload.kind == ShareCardKind.streak
                                    ? '${payload.displayPrimary(hideAmounts: hideAmounts)} Hari'
                                    : payload.displayPrimary(
                                        hideAmounts: hideAmounts,
                                      ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: _ink,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          const SizedBox(width: 8),
                          _pillBadge(
                            'rupopi.com',
                            bg: const Color(0xFFFFF4D4),
                            fg: _ink,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              right: 16,
              bottom: 184,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: const Color(0xFFEFEAE4)),
                  boxShadow: [
                    BoxShadow(
                      color: _ink.withValues(alpha: 0.10),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Text(
                  hideAmounts
                      ? payload.displayPrimary(hideAmounts: true)
                      : (payload.secondaryBadge ?? payload.metricPrimary),
                  style: const TextStyle(
                    color: Color(0xFF9A6500),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================================
  // 08E Bottom — Twilight Frosted Night Mode
  // =========================================================================
  Widget _buildCurvedNotchNightCard() {
    const cardW = 304.0;
    const cardH = 382.0;

    return Container(
      width: cardW,
      height: cardH,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF1C214D),
            Color(0xFF35457A),
            Color(0xFF1F384F),
            Color(0xFF141A2B),
          ],
          stops: [0, 0.45, 0.72, 1],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.12),
          width: 1,
        ),
        boxShadow: [_cardShadow(color: const Color(0xFF070914))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(27),
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: _smoothGlow(
                    color: const Color(0xFFFFC270),
                    opacity: 0.32,
                    center: const Alignment(0.76, -0.22),
                    radius: 0.82,
                  ),
                ),
              ),
            ),
            for (final s in const [
              (28.0, 26.0, 3.0),
              (68.0, 44.0, 2.0),
              (108.0, 22.0, 2.5),
              (208.0, 32.0, 3.0),
              (258.0, 50.0, 2.0),
              (48.0, 80.0, 2.0),
            ])
              Positioned(
                left: s.$1,
                top: s.$2,
                child: Container(
                  width: s.$3,
                  height: s.$3,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.75),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            Positioned(
              right: 16,
              top: 16,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.22),
                  ),
                ),
                child: const Text(
                  'MALAM',
                  style: TextStyle(
                    color: Color(0xFFE9ECF8),
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 38,
              child: Center(
                child: RupiInteractiveMascot(
                  width: 108,
                  height: 94,
                  mood: mood,
                  controller: mascotController,
                  enableSound: false,
                  interactive: false,
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 218,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      const Color(0xFF141A2B).withValues(alpha: 0.05),
                      const Color(0xFF141A2B).withValues(alpha: 0.78),
                      const Color(0xFF121726).withValues(alpha: 0.96),
                    ],
                    stops: const [0, 0.35, 1],
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(20, 26, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${payload.eyebrow}  ·  ${payload.periodLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFFB8C5E2),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      payload.headline,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18.5,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      payload.displaySubtitle(hideAmounts: hideAmounts),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFFD0D9EE),
                        fontSize: 11,
                        height: 1.36,
                      ),
                    ),
                    const Spacer(),
                    Divider(
                      height: 1,
                      color: Colors.white.withValues(alpha: 0.14),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: _pillBadge(
                            payload.kind == ShareCardKind.streak
                                ? '${payload.displayPrimary(hideAmounts: hideAmounts)} Hari'
                                : payload.displayPrimary(
                                    hideAmounts: hideAmounts,
                                  ),
                            bg: Colors.white.withValues(alpha: 0.12),
                            fg: const Color(0xFFE4ECFF),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'rupopi.com',
                          style: TextStyle(
                            color: _rupi,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _pillBadge(
    String text, {
    required Color bg,
    required Color fg,
  }) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: fg,
        fontSize: 10,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.4,
      ),
    ),
  );

  static Widget _deskPin(double size, Color color) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: color,
      shape: BoxShape.circle,
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.35),
          blurRadius: 6,
          offset: const Offset(3, 4),
        ),
      ],
    ),
  );
}

class _ConcentricHaloPainter extends CustomPainter {
  const _ConcentricHaloPainter({required this.center});

  final Offset center;

  @override
  void paint(Canvas canvas, Size size) {
    final p1 = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = const Color(0xFFEAE3DB).withValues(alpha: 0.72);
    final p2 = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = const Color(0xFFEFE7DC).withValues(alpha: 0.88);
    canvas.drawCircle(center, 96, p1);
    canvas.drawCircle(center, 72, p2);
  }

  @override
  bool shouldRepaint(covariant _ConcentricHaloPainter oldDelegate) =>
      oldDelegate.center != center;
}

class _GridLinesPainter extends CustomPainter {
  const _GridLinesPainter({required this.step, required this.color});

  final double step;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.0;
    for (double x = step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _GridLinesPainter oldDelegate) =>
      oldDelegate.step != step || oldDelegate.color != color;
}

class _CurvedNotchPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final notchStart = w * 0.65;
    final notchMid1 = w * 0.70;
    final notchMid2 = w * 0.74;
    final notchEnd = w * 0.80;

    final path = Path()
      ..moveTo(0, 28)
      ..quadraticBezierTo(0, 10, 18, 10)
      ..lineTo(notchStart, 10)
      ..cubicTo(notchMid1, 10, notchMid2, 38, notchEnd, 38)
      ..lineTo(w - 18, 38)
      ..quadraticBezierTo(w, 38, w, 56)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();

    canvas.drawPath(path, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _SparkleStar extends StatelessWidget {
  const _SparkleStar({required this.size, required this.fill, this.stroke});

  final double size;
  final Color fill;
  final Color? stroke;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _SparkleStarPainter(fill: fill, stroke: stroke),
    );
  }
}

class _SparkleStarPainter extends CustomPainter {
  const _SparkleStarPainter({required this.fill, this.stroke});

  final Color fill;
  final Color? stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final r = size.width / 2;
    final path = Path()
      ..moveTo(cx, 0)
      ..quadraticBezierTo(cx, cy, size.width, cy)
      ..quadraticBezierTo(cx, cy, cx, size.height)
      ..quadraticBezierTo(cx, cy, 0, cy)
      ..quadraticBezierTo(cx, cy, cx, 0)
      ..close();
    canvas.drawPath(path, Paint()..color = fill);
    if (stroke != null) {
      canvas.drawPath(
        path,
        Paint()
          ..color = stroke!
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.14,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SparkleStarPainter oldDelegate) =>
      oldDelegate.fill != fill || oldDelegate.stroke != stroke;
}
