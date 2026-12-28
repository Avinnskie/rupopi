import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';

/// Satu angka di ringkasan profil.
typedef ProfileHighlight = ({String value, String label, VoidCallback? onTap});

/// Tiga angka tentang kebiasaan mencatatmu, masing-masing membuka rinciannya.
class ProfileHighlights extends StatelessWidget {
  const ProfileHighlights({super.key, required this.items});

  final List<ProfileHighlight> items;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: SakuColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: SakuColors.border),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, item) in items.indexed) ...[
                if (i > 0)
                  const VerticalDivider(
                    width: 1,
                    indent: 16,
                    endIndent: 16,
                    color: SakuColors.border,
                  ),
                Expanded(child: _Highlight(item: item)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Highlight extends StatelessWidget {
  const _Highlight({required this.item});

  final ProfileHighlight item;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: item.onTap != null,
      label: '${item.value} ${item.label}',
      excludeSemantics: true,
      child: InkWell(
        onTap: item.onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 16, 8, 15),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  item.value,
                  maxLines: 1,
                  style: const TextStyle(
                    color: SakuColors.ink,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                item.label,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: SakuColors.inkMuted,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
