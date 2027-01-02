import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_platform.dart';
import 'package:sakuflow/src/lib/app_theme.dart';

/// Peringatan halus di bagian atas layar ketika versi web Rupopi tetap dibuka
/// dari browser komputer/desktop.
///
/// Menggunakan layout [Column] agar tidak menutupi tombol di pojok atas layar
/// (seperti tombol kembali atau tombol ganti tema), dan tidak memakai [Tooltip]
/// karena widget ini dipasang di `MaterialApp.builder` (di atas `Overlay`).
class DesktopBrowserNotice extends StatefulWidget {
  const DesktopBrowserNotice({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  State<DesktopBrowserNotice> createState() => _DesktopBrowserNoticeState();
}

class _DesktopBrowserNoticeState extends State<DesktopBrowserNotice> {
  bool _dismissed = false;

  @override
  Widget build(BuildContext context) {
    final showBanner = !_dismissed && AppPlatform.isDesktopBrowser;
    final device = AppPlatform.webDevice;
    final topPadding = MediaQuery.paddingOf(context).top;

    // Pertahankan struktur Column + Expanded yang konsisten agar menutup banner
    // tidak memindahkan AppLockGate / Navigator ke kedalaman tree berbeda.
    return Column(
      children: [
        if (showBanner)
          Material(
            color: SakuColors.rupiSoft,
            child: Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(16, topPadding + 10, 10, 10),
              decoration: const BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: SakuColors.border),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.smartphone_rounded,
                    size: 18,
                    color: SakuColors.rupiDeep,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Kamu membuka Rupopi di komputer (${device.label}). Aplikasi ini dibuat untuk layar HP agar tampilannya pas.',
                      style: const TextStyle(
                        color: SakuColors.ink,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Semantics(
                    button: true,
                    label: 'Tutup peringatan',
                    child: InkWell(
                      key: const Key('desktop_notice_close'),
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => setState(() => _dismissed = true),
                      child: const SizedBox(
                        width: 32,
                        height: 32,
                        child: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: SakuColors.inkSecondary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: showBanner,
            child: widget.child,
          ),
        ),
      ],
    );
  }
}
