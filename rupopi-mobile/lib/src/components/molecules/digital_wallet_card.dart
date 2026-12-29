import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/wallet_model.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import '../atoms/index.dart';

/// Luminous pure-white Rupopi wallet card matching the signature Beranda card
/// design: soft themed radial aura in the right corners, big tilted expressive
/// Rupi mascot peeking from the bottom-right, crisp flush-left balance, soft
/// pastel status pill, subtle 3D press-tilt, and bottom-left quick actions.
class DigitalWalletCard extends StatefulWidget {
  const DigitalWalletCard({
    super.key,
    required this.wallet,
    this.isBalanceHidden = false,
    this.isHighlighted = false,
    this.sharePercent,
    required this.onToggleBalanceVisibility,
    required this.onToggleFreeze,
    required this.onToggleActive,
    required this.onTransferTap,
    required this.onDetailsTap,
    this.onMascotPoke,
  });

  final WalletModel wallet;
  final bool isBalanceHidden;
  final bool isHighlighted;
  final int? sharePercent;
  final VoidCallback onToggleBalanceVisibility;
  final VoidCallback onToggleFreeze;
  final ValueChanged<bool> onToggleActive;
  final VoidCallback onTransferTap;
  final VoidCallback onDetailsTap;
  final ValueChanged<RupiMood>? onMascotPoke;

  @override
  State<DigitalWalletCard> createState() => _DigitalWalletCardState();
}

class _DigitalWalletCardState extends State<DigitalWalletCard> {
  Offset _tilt = Offset.zero;
  bool _isPressed = false;
  bool _tempWink = false;
  Timer? _winkTimer;

  RupiMood get _cardMood {
    if (_tempWink && !widget.isBalanceHidden) return RupiMood.wink;
    if (widget.wallet.isFrozen) return RupiMood.chilly;
    if (!widget.wallet.isActive) return RupiMood.sleepy;
    if (widget.isBalanceHidden) return RupiMood.shy;
    if (!widget.wallet.isBalanceKnown) return RupiMood.sleepy;
    if (widget.wallet.balance <= 0) return RupiMood.cautious;
    if (widget.wallet.balance >= 10000000) return RupiMood.proud;
    return RupiMood.happy;
  }

  (Color topGlow, Color bottomGlow, Color pillTint) _cardGlowPalette(
    WalletModel wallet,
  ) {
    if (wallet.isFrozen) {
      return (
        const AdaptiveColor(0xFFCDE5FF, 0xFF22384D),
        const AdaptiveColor(0x99CBD5E1, 0x992A3440),
        const AdaptiveColor(0xFFEAF2FA, 0xFF233140),
      );
    }
    return switch (wallet.theme) {
      WalletCardTheme.yellow => (
        const AdaptiveColor(0xFFFFE3A0, 0xFF57431A),
        const AdaptiveColor(0x99FFEBC2, 0x99453615),
        const AdaptiveColor(0xFFFBF2E2, 0xFF3B2F16),
      ),
      WalletCardTheme.mint => (
        const AdaptiveColor(0xFFC4EDD9, 0xFF1F4A38),
        const AdaptiveColor(0x99DCF3E6, 0x991B3A2D),
        const AdaptiveColor(0xFFDCF3E6, 0xFF1E3B2E),
      ),
      WalletCardTheme.blue => (
        const AdaptiveColor(0xFFC7ECFF, 0xFF1B4359),
        const AdaptiveColor(0x99DFF5FE, 0x99193644),
        const AdaptiveColor(0xFFDFF5FE, 0xFF1A3848),
      ),
      WalletCardTheme.violet => (
        const AdaptiveColor(0xFFDDD1F5, 0xFF3E3163),
        const AdaptiveColor(0x99E7DFF6, 0x9932294D),
        const AdaptiveColor(0xFFE7DFF6, 0xFF362C52),
      ),
      WalletCardTheme.coral => (
        const AdaptiveColor(0xFFF9D5C2, 0xFF5A3324),
        const AdaptiveColor(0x99F7E4D4, 0x99452A1F),
        const AdaptiveColor(0xFFF7E4D4, 0xFF46291D),
      ),
    };
  }

  void _triggerCardRupiPoke() {
    _winkTimer?.cancel();
    setState(() => _tempWink = true);
    _winkTimer = Timer(const Duration(milliseconds: 1100), () {
      if (mounted) setState(() => _tempWink = false);
    });
    widget.onMascotPoke?.call(_cardMood);
  }

  void _updateTilt(Offset localPosition, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final nx = ((localPosition.dx / size.width) - 0.5) * 2.0;
    final ny = ((localPosition.dy / size.height) - 0.5) * 2.0;
    setState(() {
      _isPressed = true;
      _tilt = Offset(nx.clamp(-1.0, 1.0), ny.clamp(-1.0, 1.0));
    });
  }

  void _resetTilt() {
    if (!_isPressed && _tilt == Offset.zero) return;
    setState(() {
      _isPressed = false;
      _tilt = Offset.zero;
    });
  }

  @override
  void dispose() {
    _winkTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wallet = widget.wallet;
    final isBalanceHidden = widget.isBalanceHidden;
    final mood = _cardMood;
    final (topGlow, bottomGlow, pillTint) = _cardGlowPalette(wallet);

    final statusPillText = wallet.isFrozen
        ? 'DIBEKUKAN'
        : !wallet.isActive
            ? '${wallet.type.label} - Nonaktif'
            : !wallet.isBalanceKnown
                ? 'Isi saldonya'
                : (!isBalanceHidden && widget.sharePercent != null)
                    ? '${wallet.type.label} - ${widget.sharePercent}% saldo'
                    : wallet.hasSuffix
                        ? '${wallet.type.label} - **** ${wallet.accountSuffix}'
                        : wallet.type.label;

    final tiltMatrix = Matrix4.identity()
      ..setEntry(3, 2, 0.0011)
      ..rotateX(-_tilt.dy * 0.045)
      ..rotateY(_tilt.dx * 0.055);

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 220),
      opacity: wallet.isActive ? 1.0 : 0.58,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final cardWidth = constraints.maxWidth;
          return GestureDetector(
            onTapDown: (d) =>
                _updateTilt(d.localPosition, Size(cardWidth, 204)),
            onTapUp: (_) {
              _resetTilt();
              widget.onDetailsTap();
            },
            onTapCancel: _resetTilt,
            behavior: HitTestBehavior.opaque,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 1.0, end: _isPressed ? 0.988 : 1.0),
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOutCubic,
              builder: (_, scale, child) => Transform.scale(
                scale: scale,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  transform: tiltMatrix,
                  transformAlignment: Alignment.center,
                  margin: const EdgeInsets.only(bottom: 14),
                  height: 202,
                  decoration: BoxDecoration(
                    color: SakuColors.surface,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(
                      color: widget.isHighlighted
                          ? SakuColors.ink
                          : SakuColors.border,
                      width: widget.isHighlighted ? 1.8 : 1.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: SakuColors.shadow.withValues(
                          alpha: widget.isHighlighted ? 0.10 : 0.055,
                        ),
                        blurRadius: widget.isHighlighted ? 24 : 20,
                        offset: Offset(0, _isPressed ? 3 : 6),
                      ),
                    ],
                  ),
                  child: child,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(27),
                child: Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    // Luminous top-right themed glow matching Beranda card style
                    Positioned.fill(
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: RadialGradient(
                              center: Alignment(
                                0.95 - (_tilt.dx * 0.12),
                                -0.75 - (_tilt.dy * 0.12),
                              ),
                              radius: 1.15,
                              colors: [
                                topGlow,
                                topGlow.withValues(alpha: 0.35),
                                SakuColors.clear,
                              ],
                              stops: const [0.0, 0.48, 1.0],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: RadialGradient(
                              center: const Alignment(0.85, 1.05),
                              radius: 0.88,
                              colors: [
                                bottomGlow,
                                SakuColors.clear,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),

                    // Main left-anchored editorial content
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Top row: Wallet identity + suffix | Top-right bare eye toggle
                          Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: wallet.isFrozen
                                      ? const Color(0xFF64748B)
                                      : wallet.theme.accentColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        wallet.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: SakuColors.inkSecondary,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: -0.2,
                                        ),
                                      ),
                                    ),
                                    if (wallet.hasSuffix) ...[
                                      const SizedBox(width: 6),
                                      Text(
                                        '**** ${wallet.accountSuffix}',
                                        style: const TextStyle(
                                          color: SakuColors.inkMuted,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          fontFeatures: [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              Tooltip(
                                message: isBalanceHidden
                                    ? 'Tampilkan saldo ${wallet.name}'
                                    : 'Sembunyikan saldo ${wallet.name}',
                                child: InkWell(
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    widget.onToggleBalanceVisibility();
                                  },
                                  borderRadius: BorderRadius.circular(999),
                                  child: Padding(
                                    padding: const EdgeInsets.all(4),
                                    child: Icon(
                                      isBalanceHidden
                                          ? Icons.visibility_off_rounded
                                          : Icons.visibility_rounded,
                                      size: 20,
                                      color: SakuColors.ink,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),

                          // Big crisp Hero Balance (flush-left)
                          Padding(
                            padding: const EdgeInsets.only(right: 44),
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 220),
                              switchInCurve: Curves.easeOutCubic,
                              switchOutCurve: Curves.easeInCubic,
                              layoutBuilder: (currentChild, previousChildren) =>
                                  Stack(
                                alignment: Alignment.centerLeft,
                                children: [
                                  ...previousChildren,
                                  ?currentChild,
                                ],
                              ),
                              transitionBuilder: (child, anim) =>
                                  FadeTransition(
                                opacity: anim,
                                child: ScaleTransition(
                                  scale: Tween<double>(
                                    begin: 0.96,
                                    end: 1.0,
                                  ).animate(anim),
                                  alignment: Alignment.centerLeft,
                                  child: child,
                                ),
                              ),
                              child: FittedBox(
                                key: ValueKey<String>(
                                  isBalanceHidden
                                      ? 'hidden_${wallet.id}'
                                      : 'visible_${wallet.id}_${wallet.balanceLabel}',
                                ),
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  isBalanceHidden && wallet.isBalanceKnown
                                      ? SakuFormatters.hiddenRupiah
                                      : wallet.balanceLabel,
                                  style: const TextStyle(
                                    color: SakuColors.ink,
                                    fontSize: 28,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.9,
                                    height: 1.1,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),

                          // Soft pastel status/share pill (matching Beranda voucher chip!)
                          Padding(
                            padding: const EdgeInsets.only(right: 84),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: pillTint,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    wallet.isFrozen
                                        ? Icons.ac_unit_rounded
                                        : wallet.type.icon,
                                    size: 13,
                                    color: SakuColors.ink,
                                  ),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      statusPillText,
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
                          const Spacer(),

                          // Bottom-left tactile actions (generous clearance for peeking Rupi)
                          Padding(
                            padding: const EdgeInsets.only(right: 112),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _CardCircleAction(
                                    icon: Icons.ac_unit_rounded,
                                    tooltip: wallet.isFrozen
                                        ? 'Aktifkan kembali'
                                        : 'Bekukan dompet',
                                    isActiveTint: wallet.isFrozen,
                                    onTap: () {
                                      HapticFeedback.lightImpact();
                                      widget.onToggleFreeze();
                                    },
                                  ),
                                  const SizedBox(width: 7),
                                  _CardCircleAction(
                                    icon: Icons.swap_horiz_rounded,
                                    tooltip: 'Transfer antar dompet',
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      widget.onTransferTap();
                                    },
                                  ),
                                  const SizedBox(width: 7),
                                  _CardCircleAction(
                                    icon: Icons.history_rounded,
                                    tooltip: 'Riwayat & atur saldo',
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      widget.onDetailsTap();
                                    },
                                  ),
                                  const SizedBox(width: 4),
                                  SizedBox(
                                    height: 32,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Switch.adaptive(
                                        value: wallet.isActive,
                                        onChanged: (v) {
                                          HapticFeedback.selectionClick();
                                          widget.onToggleActive(v);
                                        },
                                        activeTrackColor: SakuColors.inkFill,
                                        activeThumbColor: SakuColors.lime,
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

                    // Big tilted interactive Rupi peeking directly from bottom-right corner!
                    Positioned(
                      right: -16,
                      bottom: -14,
                      child: Tooltip(
                        message: 'Rupi ${mood.label}',
                        child: Transform.rotate(
                          angle: 0.16,
                          child: RupiInteractiveMascot(
                            width: 132,
                            height: 116,
                            mood: mood,
                            isShy: mood == RupiMood.shy,
                            isStarry: mood == RupiMood.celebrating,
                            enableAutoBlink: false,
                            onPoke: _triggerCardRupiPoke,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CardCircleAction extends StatelessWidget {
  const _CardCircleAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.isActiveTint = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool isActiveTint;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: BouncyTap(
        onTap: onTap,
        scaleDown: 0.88,
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: isActiveTint ? SakuColors.inkFill : SakuColors.surface,
            shape: BoxShape.circle,
            border: Border.all(
              color: isActiveTint ? SakuColors.ink : SakuColors.border,
            ),
          ),
          child: Icon(
            icon,
            size: 16,
            color: isActiveTint ? SakuColors.lime : SakuColors.ink,
          ),
        ),
      ),
    );
  }
}
