import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/sound_feedback_service.dart';

/// Lively animated top-floating toast that always renders in the root Overlay
/// (safely above every page) for confirmations and required-field
/// validation alerts.
class SakuToast {
  SakuToast._();

  static OverlayEntry? _activeEntry;

  static void dismissCurrent() {
    final current = _activeEntry;
    _activeEntry = null;
    if (current != null && current.mounted) {
      current.remove();
    }
  }

  static void show(
    BuildContext context, {
    required String title,
    String? subtitle,
    IconData icon = Icons.check_rounded,
    bool playSound = true,
    bool isWarning = false,
  }) {
    if (isWarning) {
      HapticFeedback.mediumImpact();
    } else if (playSound) {
      SoundFeedbackService.playPop();
    }

    final overlay = Overlay.maybeOf(context, rootOverlay: true) ??
        Overlay.maybeOf(context);
    if (overlay == null) return;

    dismissCurrent();

    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _AnimatedToastOverlay(
        title: title,
        subtitle: subtitle,
        icon: icon,
        isWarning: isWarning,
        onDismissed: () {
          if (_activeEntry == entry) {
            _activeEntry = null;
          }
          if (entry.mounted) entry.remove();
        },
      ),
    );
    _activeEntry = entry;
    overlay.insert(entry);
  }

  /// Crisp top-floating validation alert for missing or invalid required inputs.
  static void warning(
    BuildContext context, {
    required String title,
    String? subtitle,
    IconData icon = Icons.error_outline_rounded,
  }) {
    show(
      context,
      title: title,
      subtitle: subtitle,
      icon: icon,
      playSound: false,
      isWarning: true,
    );
  }
}

class _AnimatedToastOverlay extends StatefulWidget {
  const _AnimatedToastOverlay({
    required this.title,
    this.subtitle,
    required this.icon,
    required this.isWarning,
    required this.onDismissed,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final bool isWarning;
  final VoidCallback onDismissed;

  @override
  State<_AnimatedToastOverlay> createState() => _AnimatedToastOverlayState();
}

class _AnimatedToastOverlayState extends State<_AnimatedToastOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<Offset> _slide;
  late final Animation<double> _fade;
  late final Animation<double> _scale;
  Timer? _dismissTimer;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
      reverseDuration: const Duration(milliseconds: 220),
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, -1.1),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutBack));
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    _scale = Tween<double>(begin: 0.92, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeOutBack),
    );

    _ctrl.forward();
    _dismissTimer = Timer(const Duration(milliseconds: 2400), () async {
      if (!mounted) return;
      await _ctrl.reverse();
      if (mounted) widget.onDismissed();
    });
  }

  @override
  void dispose() {
    _dismissTimer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final badgeBg = widget.isWarning
        ? SakuColors.dangerFill
        : SakuColors.lime;
    final badgeIconColor = widget.isWarning
        ? Colors.white
        : SakuColors.onRupi;

    return Positioned(
      // Di bawah kepala halaman, supaya tombol kembali tetap bisa ditekan.
      top: MediaQuery.of(context).padding.top + 64,
      left: 20,
      right: 20,
      child: Material(
        color: Colors.transparent,
        child: FadeTransition(
          opacity: _fade,
          child: SlideTransition(
            position: _slide,
            child: ScaleTransition(
              scale: _scale,
              child: GestureDetector(
                onTap: () {
                  _dismissTimer?.cancel();
                  widget.onDismissed();
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: SakuColors.inkFill,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: SakuColors.shadow.withValues(alpha: 0.22),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: badgeBg,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          widget.icon,
                          size: 19,
                          color: badgeIconColor,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (widget.subtitle != null &&
                                widget.subtitle!.isNotEmpty) ...[
                              const SizedBox(height: 1),
                              Text(
                                widget.subtitle!,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.74),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
