import 'package:flutter/material.dart';

import '../../data/wallet_model.dart';

/// Signature right-edge layered vertical card peek stack (Yellow, Mint, Blue)
/// directly inspired by the Pinterest fintech dashboard reference.
class WalletPeekStack extends StatelessWidget {
  const WalletPeekStack({
    super.key,
    required this.wallets,
    required this.onTap,
  });

  final List<WalletModel> wallets;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final preview = wallets.take(3).toList();
    if (preview.isEmpty) return const SizedBox.shrink();

    // Render back-to-front (rightmost card first, front/leftmost card last)
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 56,
        height: 112,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.centerRight,
          children: [
            for (var i = preview.length - 1; i >= 0; i--)
              Positioned(
                right: (preview.length - 1 - i) * 14.0 - 10,
                child: Container(
                  width: 34,
                  height: 108 - ((preview.length - 1 - i) * 4.0),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: preview[i].theme.gradient,
                    ),
                    borderRadius: const BorderRadius.horizontal(
                      left: Radius.circular(14),
                      right: Radius.circular(4),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: preview[i].theme.glowColor,
                        blurRadius: 16,
                        offset: const Offset(-3, 4),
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
}
