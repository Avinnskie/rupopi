import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:sakuflow/src/lib/social_share_card_data.dart';

import '../atoms/index.dart';

/// Poster kartu bagikan sosial media Rupopi yang setia pada desain Figma
/// Bagian 08 (`08A`–`08F`): minimalist, interaktif, tidak monoton, dengan
/// warna eksplisit yang aman terhadap mode gelap/terang perangkat.
class SocialSharePoster extends StatelessWidget {
  const SocialSharePoster({
    super.key,
    required this.payload,
    required this.style,
    this.aspect = ShareCardAspect.feed4x5,
    this.hideAmounts = false,
    this.mood = RupiMood.celebrating,
    this.curvedNotchNight = false,
    this.mascotController,
  });

  final SocialSharePayload payload;
  final ShareCardStyle style;
  final ShareCardAspect aspect;
  final bool hideAmounts;
  final RupiMood mood;
  final bool curvedNotchNight;
  final RupiMascotController? mascotController;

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
    final inner = switch (style) {
      ShareCardStyle.haloKrim =>
        hideAmounts && payload.kind != ShareCardKind.streak
            ? _buildPrivacyHaloCard(size)
            : _buildHaloKrimCard(size),
      ShareCardStyle.popOutSky => _buildPopOutSkyCard(size),
      ShareCardStyle.mejaHijau => _buildMejaHijauCard(size),
      ShareCardStyle.editorialGrid => _buildEditorialGridCard(size),
      ShareCardStyle.curvedNotch =>
        curvedNotchNight
            ? _buildCurvedNotchNightCard(size)
            : _buildCurvedNotchLightCard(size),
    };

    return SizedBox(
      width: size.width,
      height: size.height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: inner,
      ),
    );
  }

  // =========================================================================
  // 08A — Halo Krim (Concentric Halo Rings + Orbiting Days + Generous Space)
  // =========================================================================
  Widget _buildHaloKrimCard(Size size) {
    final isStory = aspect == ShareCardAspect.story9x16;
    final card = _haloCoreSurface(isStory: isStory);
    if (!isStory) return card;

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFAF6EE), Color(0xFFF3F5F8)],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(16, 48, 16, 36),
      child: Column(
        children: [
          _pillBadge(
            'RUPOPI · ${payload.eyebrow}',
            bg: Colors.white.withValues(alpha: 0.85),
            fg: _inkSecondary,
          ),
          const Spacer(),
          card,
          const Spacer(),
          const Text(
            'Catat bareng Rupi · rupopi.com',
            style: TextStyle(
              color: _inkMuted,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _haloCoreSurface({required bool isStory}) {
    final cardHeight = isStory ? 396.0 : 405.0;
    const dayLabels = ['Sn', 'Sl', 'Rb', 'Km', 'Jm', 'Sb', 'Mg'];
    const anglesDeg = [-145.0, -108.0, -68.0, -22.0, 22.0, 68.0, 138.0];
    final cx = isStory ? 146.0 : 162.0;
    const cy = 138.0;

    return Container(
      height: cardHeight,
      decoration: BoxDecoration(
        color: const Color(0xFFFFFEFC),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFFEFE9E1), width: 1.2),
        boxShadow: isStory
            ? [
                BoxShadow(
                  color: _ink.withValues(alpha: 0.08),
                  blurRadius: 30,
                  offset: const Offset(0, 14),
                ),
              ]
            : null,
      ),
      child: Stack(
        children: [
          // Top-left warm apricot/rupi aura
          Positioned(
            left: -70,
            top: -76,
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    _rupi.withValues(alpha: 0.42),
                    const Color(0xFFFFF1CF).withValues(alpha: 0.22),
                    Colors.white.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          // Bottom-right soft sky aura
          Positioned(
            right: -60,
            bottom: 40,
            child: Container(
              width: 190,
              height: 190,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFF41CAFA).withValues(alpha: 0.18),
                    Colors.white.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          // Concentric halo rings
          Positioned.fill(
            child: CustomPaint(
              painter: _ConcentricHaloPainter(center: Offset(cx, cy)),
            ),
          ),
          // Orbiting 7-day dots
          for (var i = 0; i < 7; i++)
            () {
              final rad = anglesDeg[i] * math.pi / 180;
              final radius = i.isEven ? 104.0 : 78.0;
              final active = i < payload.activeWeekDays.length
                  ? payload.activeWeekDays[i]
                  : i < 5;
              final d = active ? 30.0 : 26.0;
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
          // Central white halo + Rupi mascot
          Positioned(
            left: cx - 52,
            top: cy - 52,
            child: Container(
              width: 104,
              height: 104,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.96),
                border: Border.all(color: const Color(0xFFF7E9D0), width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF9A6500).withValues(alpha: 0.10),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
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
          // Eyebrow pill top-left
          Positioned(
            left: 20,
            top: 18,
            child: _pillBadge(
              payload.eyebrow,
              bg: const Color(0xFFFFF4D4),
              fg: const Color(0xFF9A6500),
            ),
          ),
          // Bottom metric + editorial subtitle + brand footer
          Positioned(
            left: 22,
            right: 22,
            bottom: 18,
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
                            fontSize: 40,
                            fontWeight: FontWeight.w600,
                            height: 1.05,
                            letterSpacing: -1.6,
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
                          fontSize: 17,
                          fontWeight: FontWeight.w400,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  payload.displaySubtitle(hideAmounts: hideAmounts),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _inkMuted,
                    fontSize: 11.5,
                    height: 1.45,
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
                    Text(
                      payload.periodLabel,
                      style: const TextStyle(
                        color: Color(0xFFB2A9BA),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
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

  // =========================================================================
  // 08F — Mode Privasi Bento Card (PD Share Tanpa Spill Nominal)
  // =========================================================================
  Widget _buildPrivacyHaloCard(Size size) {
    final isStory = aspect == ShareCardAspect.story9x16;
    final tiles = payload.privacyTiles.isNotEmpty
        ? payload.privacyTiles
        : const [
            (label: 'Status', value: 'Aman', tint: Color(0xFFE2F6EC)),
            (label: 'Kebiasaan', value: 'Konsisten', tint: Color(0xFFFFF5DC)),
          ];

    final card = Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFFFEFC),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFFECE8E2), width: 1.2),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -50,
            top: -58,
            child: Container(
              width: 220,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFFC7F5DE).withValues(alpha: 0.72),
                    const Color(0xFFFFEDBF).withValues(alpha: 0.30),
                    Colors.white.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            right: 16,
            top: 22,
            child: RupiInteractiveMascot(
              width: 92,
              height: 80,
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
                      fontSize: 44,
                      fontWeight: FontWeight.w600,
                      height: 1.04,
                      letterSpacing: -1.6,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                SizedBox(
                  width: 186,
                  child: Text(
                    payload.displaySubtitle(hideAmounts: true),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _inkSecondary,
                      fontSize: 12.5,
                      height: 1.34,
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
                            borderRadius: BorderRadius.circular(15),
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
                                  fontSize: 12,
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
                const SizedBox(height: 10),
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
                const SizedBox(height: 10),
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
    );

    if (!isStory) return card;
    return Container(
      color: const Color(0xFFF5F3EF),
      padding: const EdgeInsets.fromLTRB(16, 36, 16, 28),
      child: Column(
        children: [
          _pillBadge(
            'MODE PRIVASI · AMAN',
            bg: const Color(0xFFDCF3E6),
            fg: const Color(0xFF15803D),
          ),
          const Spacer(),
          SizedBox(height: 400, child: card),
          const Spacer(),
          const Text(
            'rupopi.com  ·  @rupopi.id',
            style: TextStyle(
              color: _inkMuted,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================================
  // 08B — Pop-Out Sky (Rupi breaking top edge + Milestone Progress Tick)
  // =========================================================================
  Widget _buildPopOutSkyCard(Size size) {
    final isStory = aspect == ShareCardAspect.story9x16;
    final pct = (payload.progress * 100).round().clamp(0, 100);
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFE3F2FF), Color(0xFFF2F9FF), Color(0xFFFFFAEE)],
        ),
      ),
      child: Stack(
        children: [
          // Soft sky radial burst
          Positioned(
            left: -40,
            top: isStory ? 44 : 10,
            child: Container(
              width: 380,
              height: 340,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    Colors.white.withValues(alpha: 0.92),
                    const Color(0xFFC4E8FF).withValues(alpha: 0.35),
                    const Color(0xFFE3F2FF).withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              isStory ? 18 : 14,
              isStory ? 34 : 12,
              isStory ? 18 : 14,
              isStory ? 24 : 10,
            ),
            child: Column(
              children: [
                if (isStory) ...[
                  _pillBadge(
                    'IG STORY · 9:16',
                    bg: Colors.white.withValues(alpha: 0.78),
                    fg: const Color(0xFF0F74A3),
                  ),
                  const Spacer(),
                ],
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      margin: EdgeInsets.only(top: isStory ? 52 : 26),
                      padding: EdgeInsets.fromLTRB(
                        isStory ? 20 : 18,
                        isStory ? 62 : 42,
                        isStory ? 20 : 18,
                        isStory ? 18 : 12,
                      ),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0xFFDCF0FF),
                            Color(0xFFF5FBFF),
                            Colors.white,
                          ],
                          stops: [0, 0.42, 1],
                        ),
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.9),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF0F4D84).withValues(alpha: 0.10),
                            blurRadius: 30,
                            offset: const Offset(0, 14),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _pillBadge(
                            payload.eyebrow,
                            bg: Colors.white.withValues(alpha: 0.9),
                            fg: const Color(0xFF0F74A3),
                          ),
                          SizedBox(height: isStory ? 10 : 7),
                          Text(
                            payload.headline,
                            maxLines: isStory ? 2 : 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: _ink,
                              fontSize: isStory ? 21 : 19,
                              fontWeight: FontWeight.w800,
                              height: 1.15,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            payload.editorialAccent,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _serif(
                              size: isStory ? 23 : 20,
                              color: _inkSecondary,
                              fontStyle: FontStyle.italic,
                              height: 1.12,
                            ),
                          ),
                          SizedBox(height: isStory ? 12 : 8),
                          // Milestone Progress Track + Vertical Tick
                          LayoutBuilder(
                            builder: (context, c) {
                              final fillW = (c.maxWidth * payload.progress)
                                  .clamp(8.0, c.maxWidth);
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
                          SizedBox(height: isStory ? 10 : 7),
                          Text(
                            payload.displaySubtitle(hideAmounts: hideAmounts),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _inkSecondary,
                              fontSize: 11,
                              height: 1.36,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          SizedBox(height: isStory ? 12 : 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              if (payload.highlightBadge != null)
                                _pillBadge(
                                  hideAmounts &&
                                          payload.highlightBadge!.contains('Rp')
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
                        ],
                      ),
                    ),
                    // Pop-Out Rupi breaking top edge of the card!
                    Positioned(
                      right: 12,
                      top: isStory ? -6 : -10,
                      child: Transform.rotate(
                        angle: -0.12,
                        child: RupiInteractiveMascot(
                          width: isStory ? 114 : 90,
                          height: isStory ? 98 : 76,
                          mood: mood,
                          controller: mascotController,
                          enableSound: false,
                          interactive: false,
                        ),
                      ),
                    ),
                    // Crisp sparkle accents beside Rupi
                    Positioned(
                      right: isStory ? 124 : 102,
                      top: isStory ? 42 : 22,
                      child: const _SparkleStar(size: 14, fill: _ink),
                    ),
                    Positioned(
                      right: 4,
                      top: isStory ? 60 : 38,
                      child: const _SparkleStar(
                        size: 20,
                        fill: _rupi,
                        stroke: _ink,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                const Text(
                  'Nabung bareng Rupi · rupopi.com',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _inkSecondary,
                    fontSize: 10.5,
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

  // =========================================================================
  // 08C — Meja Hijau (Deep Forest Cutting Mat + Die-Cut Sticker + White Foot)
  // =========================================================================
  Widget _buildMejaHijauCard(Size size) {
    final isStory = aspect == ShareCardAspect.story9x16;
    final cats = payload.topCategories;

    final card = Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        boxShadow: isStory
            ? [
                BoxShadow(
                  color: const Color(0xFF143824).withValues(alpha: 0.14),
                  blurRadius: 34,
                  offset: const Offset(0, 16),
                ),
              ]
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // Top 68% Deep Forest Green Desk Mat
          Expanded(
            flex: 68,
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
                  // Subtle desk pins
                  Positioned(
                    left: 124,
                    top: 18,
                    child: _deskPin(13, const Color(0xFF8E6CEF)),
                  ),
                  Positioned(
                    left: 146,
                    top: 34,
                    child: _deskPin(11, const Color(0xFF41CAFA)),
                  ),
                  Positioned(
                    left: 172,
                    top: 24,
                    child: _deskPin(12, const Color(0xFFFF9248)),
                  ),
                  // Die-cut white sticker Rupi on right
                  Positioned(
                    right: 16,
                    bottom: 38,
                    child: Transform.rotate(
                      angle: -0.10,
                      child: Container(
                        width: 102,
                        height: 92,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(26),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.28),
                              blurRadius: 16,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: RupiInteractiveMascot(
                          width: 82,
                          height: 72,
                          mood: mood,
                          controller: mascotController,
                          enableSound: false,
                          interactive: false,
                        ),
                      ),
                    ),
                  ),
                  // Copy & Header inside green mat
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 17,
                                  height: 13,
                                  decoration: BoxDecoration(
                                    color: _rupi,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Text(
                                  'rupopi',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                              ],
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
                          width: 164,
                          child: Text(
                            payload.headline,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 21,
                              fontWeight: FontWeight.w600,
                              height: 1.22,
                              letterSpacing: -0.6,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        SizedBox(
                          width: 164,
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
                        const SizedBox(height: 14),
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
                                payload.secondaryBadge ?? 'Terkendali bareng Rupi',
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
          // Bottom 32% Crisp Pure White Footer Strip
          Expanded(
            flex: 32,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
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
                              hideAmounts
                                  ? 'Mode privasi aktif'
                                  : payload.metricUnit,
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
                                payload.displayPrimary(
                                  hideAmounts: hideAmounts,
                                ),
                                style: const TextStyle(
                                  color: _ink,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.5,
                                  fontFeatures: [FontFeature.tabularFigures()],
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
                            hideAmounts && payload.highlightBadge!.contains('Rp')
                                ? 'Tanpa nominal'
                                : payload.highlightBadge!,
                            bg: const Color(0xFFDCF3E6),
                            fg: const Color(0xFF15803D),
                          ),
                        ),
                    ],
                  ),
                  const Divider(height: 1, color: Color(0xFFF0ECE7)),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          'Dicatat rutin di Rupopi',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: _inkMuted,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      SizedBox(width: 8),
                      Text(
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
    );

    if (!isStory) return card;
    return Container(
      color: const Color(0xFFF2F1EC),
      padding: const EdgeInsets.fromLTRB(16, 46, 16, 36),
      child: Column(
        children: [
          _pillBadge(
            'REKAP · MEJA HIJAU',
            bg: Colors.white.withValues(alpha: 0.85),
            fg: const Color(0xFF14452F),
          ),
          const Spacer(),
          SizedBox(height: 400, child: card),
          const Spacer(),
          _pillBadge(
            hideAmounts
                ? 'Mode Privasi aktif · angka disembunyikan'
                : 'Dicatat konsisten bareng Rupi',
            bg: Colors.white.withValues(alpha: 0.78),
            fg: _inkSecondary,
          ),
        ],
      ),
    );
  }

  // =========================================================================
  // 08D — Editorial Grid (Lilac Grid + Tilted Side Cards + Rupi Top Stamp)
  // =========================================================================
  Widget _buildEditorialGridCard(Size size) {
    final isStory = aspect == ShareCardAspect.story9x16;
    final serifQuote = switch (payload.kind) {
      ShareCardKind.goalAchieved => 'Coba dulu,\nnabung dulu,\nakhirnya\nkebeli.',
      ShareCardKind.streak => 'Satu catatan,\nsetiap hari,\njadi kebiasaan.',
      ShareCardKind.spendingRecap => 'Tercatat rapi,\nlebih tenang,\ntetap aman.',
    };
    final pillText = hideAmounts
        ? payload.displayPrimary(hideAmounts: true)
        : (payload.highlightBadge ?? payload.metricPrimary);

    return Container(
      color: const Color(0xFFEAE5FB),
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _GridLinesPainter(
                step: 34,
                color: const Color(0xFFCBC0EE).withValues(alpha: 0.7),
              ),
            ),
          ),
          // Tilted left & right decorative cards peeking
          Positioned(
            left: -58,
            top: isStory ? 185 : 102,
            child: Transform.rotate(
              angle: -0.14,
              child: Container(
                width: 112,
                height: 220,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF4DF).withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: _ink, width: 1.2),
                ),
              ),
            ),
          ),
          Positioned(
            right: -58,
            top: isStory ? 140 : 62,
            child: Transform.rotate(
              angle: 0.12,
              child: Container(
                width: 112,
                height: 220,
                decoration: BoxDecoration(
                  color: const Color(0xFFDFF5FE).withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: _ink, width: 1.2),
                ),
              ),
            ),
          ),
          // Centered Editorial White Card + Top Overlapping Rupi Stamp
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.topCenter,
                children: [
                  Container(
                    width: double.infinity,
                    margin: EdgeInsets.only(top: isStory ? 32 : 28),
                    padding: EdgeInsets.fromLTRB(
                      18,
                      isStory ? 48 : 40,
                      18,
                      isStory ? 18 : 14,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: _ink, width: 1.5),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF29223D).withValues(alpha: 0.08),
                          blurRadius: 28,
                          offset: const Offset(0, 14),
                        ),
                      ],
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
                              size: isStory ? 36 : 30,
                              color: const Color(0xFF1F1926),
                              height: 1.04,
                              letterSpacing: -0.5,
                            ),
                          ),
                        ),
                        SizedBox(height: isStory ? 16 : 12),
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
                                    size: 16,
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
                        SizedBox(height: isStory ? 18 : 12),
                        const Divider(height: 1, color: Color(0xFFEFEBF7)),
                        const SizedBox(height: 10),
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
                  // Overlapping Circular Cream Rupi Stamp
                  Positioned(
                    top: 0,
                    child: Container(
                      width: 68,
                      height: 68,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFFFFF8E7),
                        border: Border.all(color: _ink, width: 1.5),
                      ),
                      child: Container(
                        width: 58,
                        height: 58,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _ink.withValues(alpha: 0.22),
                            width: 1,
                          ),
                        ),
                        child: RupiInteractiveMascot(
                          width: 44,
                          height: 38,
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
            ),
          ),
          if (isStory)
            const Positioned(
              left: 0,
              right: 0,
              bottom: 34,
              child: Text(
                'RUPOPI · TEMAN KEUANGANMU',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _inkSecondary,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.4,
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
  Widget _buildCurvedNotchLightCard(Size size) {
    final isStory = aspect == ShareCardAspect.story9x16;
    final cats = payload.topCategories;

    final card = Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: isStory
            ? [
                BoxShadow(
                  color: _ink.withValues(alpha: 0.08),
                  blurRadius: 30,
                  offset: const Offset(0, 14),
                ),
              ]
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // Top atmospheric sky artwork inset
          Positioned(
            left: 10,
            right: 10,
            top: 10,
            height: 196,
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
                    Positioned(
                      left: -24,
                      top: -28,
                      child: Container(
                        width: 160,
                        height: 130,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              const Color(0xFFFFF5D1).withValues(alpha: 0.85),
                              const Color(0xFFFFF5D1).withValues(alpha: 0),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // Subtle floating confetti flecks
                    for (final f in const [
                      (36.0, 28.0, -0.4),
                      (84.0, 48.0, 0.3),
                      (230.0, 34.0, 0.35),
                      (262.0, 66.0, -0.5),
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
                      left: 86,
                      top: 30,
                      child: RupiInteractiveMascot(
                        width: 112,
                        height: 96,
                        mood: mood,
                        controller: mascotController,
                        enableSound: false,
                        interactive: false,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Organic Curved Notch White Lower Panel
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 238,
            child: CustomPaint(
              painter: _CurvedNotchPainter(),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 40, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${payload.periodLabel}  ·  ${payload.eyebrow}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF8B8294),
                        fontSize: 11,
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
                    const SizedBox(height: 6),
                    Text(
                      payload.displaySubtitle(hideAmounts: hideAmounts),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _inkMuted,
                        fontSize: 11.5,
                        height: 1.38,
                      ),
                    ),
                    const Spacer(),
                    const Divider(height: 1, color: Color(0xFFF1EDE8)),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (cats.isNotEmpty)
                          SizedBox(
                            width: 110,
                            height: 32,
                            child: Stack(
                              children: [
                                for (var i = 0; i < cats.length; i++)
                                  Positioned(
                                    left: i * 22.0,
                                    child: Container(
                                      width: 32,
                                      height: 32,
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
                                        size: 28,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          )
                        else
                          Flexible(
                            child: Text(
                              payload.displayPrimary(hideAmounts: hideAmounts),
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
          // Floating Pill nestled cleanly inside right notch dip
          Positioned(
            right: 18,
            bottom: 196,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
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
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (!isStory) return card;
    return Container(
      color: const Color(0xFFF5F5F7),
      padding: const EdgeInsets.fromLTRB(14, 38, 14, 30),
      child: Column(
        children: [
          _pillBadge(
            'RUPOPI · MODE TERANG',
            bg: Colors.white,
            fg: _inkSecondary,
          ),
          const Spacer(),
          SizedBox(height: 392, child: card),
          const Spacer(),
          const Text(
            'rupopi.com',
            style: TextStyle(
              color: _inkMuted,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================================
  // 08E Bottom — Twilight Frosted Night Mode (Ref 5 right twin!)
  // =========================================================================
  Widget _buildCurvedNotchNightCard(Size size) {
    final isStory = aspect == ShareCardAspect.story9x16;

    final card = Container(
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
        boxShadow: isStory
            ? [
                BoxShadow(
                  color: const Color(0xFF171A38).withValues(alpha: 0.28),
                  blurRadius: 32,
                  offset: const Offset(0, 16),
                ),
              ]
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // Warm sunset glow along twilight horizon
          Positioned(
            right: -30,
            top: 100,
            child: Container(
              width: 240,
              height: 110,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFFFFC270).withValues(alpha: 0.40),
                    const Color(0xFFFFC270).withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          // Twinkling stars
          for (final s in const [
            (32.0, 28.0, 3.0),
            (72.0, 48.0, 2.0),
            (114.0, 24.0, 2.5),
            (218.0, 34.0, 3.0),
            (272.0, 52.0, 2.0),
            (52.0, 84.0, 2.0),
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
          // Top-right frosted MALAM badge
          Positioned(
            right: 18,
            top: 18,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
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
          // Floating Rupi in twilight sky
          Positioned(
            left: 0,
            right: 0,
            top: 44,
            child: Center(
              child: RupiInteractiveMascot(
                width: 116,
                height: 100,
                mood: mood,
                controller: mascotController,
                enableSound: false,
                interactive: false,
              ),
            ),
          ),
          // Dark frosted glass lower veil
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 228,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    const Color(0xFF141A2B).withValues(alpha: 0.05),
                    const Color(0xFF141A2B).withValues(alpha: 0.76),
                    const Color(0xFF121726).withValues(alpha: 0.94),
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
                      fontSize: 11,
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
                  Divider(height: 1, color: Colors.white.withValues(alpha: 0.14)),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: _pillBadge(
                          payload.displayPrimary(hideAmounts: hideAmounts),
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
    );

    if (!isStory) return card;
    return Container(
      color: const Color(0xFF101322),
      padding: const EdgeInsets.fromLTRB(14, 38, 14, 30),
      child: Column(
        children: [
          _pillBadge(
            'RUPOPI · MODE MALAM',
            bg: Colors.white.withValues(alpha: 0.12),
            fg: const Color(0xFFE4ECFF),
          ),
          const Spacer(),
          SizedBox(height: 392, child: card),
          const Spacer(),
          const Text(
            'rupopi.com',
            style: TextStyle(
              color: _rupi,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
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
        letterSpacing: 0.5,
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
    canvas.drawCircle(center, 104, p1);
    canvas.drawCircle(center, 78, p2);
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
    final r = size.width * 0.45;
    final inner = r * 0.24;
    final path = Path()
      ..moveTo(cx, cy - r)
      ..lineTo(cx + inner, cy - inner)
      ..lineTo(cx + r, cy)
      ..lineTo(cx + inner, cy + inner)
      ..lineTo(cx, cy + r)
      ..lineTo(cx - inner, cy + inner)
      ..lineTo(cx - r, cy)
      ..lineTo(cx - inner, cy - inner)
      ..close();
    canvas.drawPath(path, Paint()..color = fill);
    if (stroke != null) {
      canvas.drawPath(
        path,
        Paint()
          ..color = stroke!
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SparkleStarPainter oldDelegate) =>
      oldDelegate.fill != fill || oldDelegate.stroke != stroke;
}
