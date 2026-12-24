import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:sakuflow/src/lib/purchase_verdict.dart';
import 'package:sakuflow/src/lib/verdict_share_service.dart';

import '../atoms/index.dart';
import '../molecules/purchase_verdict_card.dart';

/// Pratinjau gambar "Boleh beli nggak?" sebelum dibagikan.
class ShareVerdictSheet extends StatefulWidget {
  const ShareVerdictSheet({
    super.key,
    required this.advice,
    required this.itemTitle,
    required this.itemPrice,
  });

  final PurchaseAdvice advice;
  final String itemTitle;
  final double itemPrice;

  static Future<void> show(
    BuildContext context, {
    required PurchaseAdvice advice,
    required String itemTitle,
    required double itemPrice,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SakuColors.surface,
      builder: (_) => ShareVerdictSheet(
        advice: advice,
        itemTitle: itemTitle,
        itemPrice: itemPrice,
      ),
    );
  }

  @override
  State<ShareVerdictSheet> createState() => _ShareVerdictSheetState();
}

class _ShareVerdictSheetState extends State<ShareVerdictSheet> {
  final GlobalKey _posterKey = GlobalKey();
  final GlobalKey _buttonKey = GlobalKey();
  bool _showPrice = true;
  bool _sharing = false;

  Future<void> _share() async {
    if (_sharing) return;
    final boundary = _posterKey.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary) return;

    final button = _buttonKey.currentContext?.findRenderObject();
    final origin = button is RenderBox
        ? button.localToGlobal(Offset.zero) & button.size
        : null;

    setState(() => _sharing = true);
    try {
      await VerdictShareService.share(
        boundary: boundary,
        caption: 'Kata Rupi: ${widget.advice.line}',
        origin: origin,
      );
    } catch (_) {
      if (!mounted) return;
      SakuToast.show(
        context,
        title: 'Gambarnya belum bisa dibagikan',
        subtitle: 'Coba sekali lagi',
        icon: Icons.refresh_rounded,
        isWarning: true,
      );
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxPoster = MediaQuery.sizeOf(context).height * 0.5;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SheetHandle(),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxPoster),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: FittedBox(
                  child: RepaintBoundary(
                    key: _posterKey,
                    child: PurchaseVerdictPoster(
                      verdict: widget.advice.verdict,
                      line: widget.advice.line,
                      itemTitle: widget.itemTitle,
                      price: _showPrice ? widget.itemPrice : null,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Tampilkan harga barang',
                    style: TextStyle(
                      color: SakuColors.ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Switch.adaptive(
                  value: _showPrice,
                  activeTrackColor: SakuColors.ink,
                  onChanged: (value) => setState(() => _showPrice = value),
                ),
              ],
            ),
            const Row(
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  size: 15,
                  color: SakuColors.inkMuted,
                ),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Saldo dan sisa amanmu tidak ikut di gambar.',
                    style: TextStyle(
                      color: SakuColors.inkMuted,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              key: _buttonKey,
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _sharing ? null : _share,
                child: Text(
                  _sharing ? 'Menyiapkan gambar' : 'Bagikan gambar',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
