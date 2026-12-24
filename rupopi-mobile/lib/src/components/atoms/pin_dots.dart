import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';

/// Titik penanda jumlah angka PIN yang sudah diketik. Bergetar ke samping
/// setiap kali [errorTick] bertambah.
class PinDots extends StatefulWidget {
  const PinDots({
    super.key,
    required this.length,
    required this.filled,
    this.errorTick = 0,
    this.isError = false,
  });

  final int length;
  final int filled;
  final int errorTick;
  final bool isError;

  @override
  State<PinDots> createState() => _PinDotsState();
}

class _PinDotsState extends State<PinDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  @override
  void didUpdateWidget(PinDots oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.errorTick != oldWidget.errorTick &&
        !MediaQuery.disableAnimationsOf(context)) {
      _shake.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filledColor = widget.isError ? SakuColors.danger : SakuColors.ink;
    return Semantics(
      label: '${widget.filled} dari ${widget.length} angka terisi',
      child: AnimatedBuilder(
        animation: _shake,
        builder: (context, child) {
          final t = _shake.value;
          final dx = math.sin(t * math.pi * 6) * 9 * (1 - t);
          return Transform.translate(offset: Offset(dx, 0), child: child);
        },
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < widget.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                curve: Curves.easeOut,
                margin: const EdgeInsets.symmetric(horizontal: 8),
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < widget.filled || widget.isError
                      ? filledColor
                      : SakuColors.border,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
