import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';

/// Strip ringkas yang muncul saat perangkat sedang dalam Mode Offline atau
/// masih memiliki antrean perubahan yang menunggu tersinkron ke cloud.
class OfflineSyncBanner extends StatelessWidget {
  const OfflineSyncBanner({
    super.key,
    required this.isOffline,
    required this.isManualOffline,
    required this.pendingCount,
    this.isSyncing = false,
    this.onSyncTap,
    this.onDisableOfflineTap,
    this.margin = const EdgeInsets.fromLTRB(20, 10, 20, 4),
  });

  final bool isOffline;
  final bool isManualOffline;
  final int pendingCount;
  final bool isSyncing;
  final VoidCallback? onSyncTap;
  final VoidCallback? onDisableOfflineTap;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    if (!isOffline && pendingCount <= 0) return const SizedBox.shrink();

    final title = isManualOffline
        ? 'Mode offline aktif'
        : isOffline
        ? 'Sedang offline'
        : 'Menunggu sinkronisasi';

    final subtitle = pendingCount > 0
        ? '$pendingCount perubahan tersimpan aman di perangkat'
        : isManualOffline
        ? 'Catatan tetap aman di perangkat hingga mode online dinyalakan'
        : 'Menampilkan catatan lengkap terakhir dari perangkat';

    final actionLabel = isSyncing
        ? 'Menyinkron...'
        : isManualOffline
        ? 'Onlinekan'
        : 'Sinkronkan';
    final onAction = isSyncing
        ? null
        : isManualOffline
        ? (onDisableOfflineTap ?? onSyncTap)
        : onSyncTap;

    return Padding(
      padding: margin,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: SakuColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isOffline
                ? SakuColors.rupi.withValues(alpha: 0.7)
                : SakuColors.border,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: isOffline ? SakuColors.rupiSoft : SakuColors.pastelSky,
                shape: BoxShape.circle,
              ),
              child: Icon(
                isOffline
                    ? Icons.cloud_off_rounded
                    : Icons.cloud_upload_outlined,
                size: 18,
                color: SakuColors.ink,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: SakuColors.ink,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: SakuColors.inkMuted,
                      fontSize: 12,
                      height: 1.3,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            if (onAction != null) ...[
              const SizedBox(width: 8),
              TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  minimumSize: const Size(0, 34),
                  backgroundColor: SakuColors.inkFill,
                  foregroundColor: SakuColors.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                child: Text(
                  actionLabel,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
