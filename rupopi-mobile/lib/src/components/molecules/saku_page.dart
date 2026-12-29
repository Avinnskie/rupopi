import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/app_theme.dart';

import '../atoms/bouncy_tap.dart';

/// Kerangka halaman penuh Rupopi: tombol kembali, judul di tengah, isi yang
/// bisa digulir, dan aksi utama yang menempel di bawah.
///
/// Semua fitur dibuka lewat halaman ini, bukan panel dari bawah, supaya isian
/// punya ruang dan tombol kembali selalu bekerja dengan cara yang sama.
class SakuPage extends StatelessWidget {
  const SakuPage({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
    this.header,
    this.footer,
    this.scrollable = true,
    this.padding = const EdgeInsets.fromLTRB(20, 12, 20, 28),
  });

  final String title;
  final Widget child;

  /// Aksi kecil di kanan judul.
  final Widget? trailing;

  /// Bagian yang tetap terlihat di bawah judul saat isi digulir.
  final Widget? header;

  /// Aksi utama halaman, menempel di bawah dan naik bersama papan ketik.
  final Widget? footer;

  final bool scrollable;
  final EdgeInsets padding;

  static Future<T?> open<T>(BuildContext context, WidgetBuilder builder) =>
      Navigator.of(context).push<T>(MaterialPageRoute<T>(builder: builder));

  /// Mengganti halaman yang sedang terbuka, dipakai saat satu fitur
  /// diteruskan ke fitur lain.
  static Future<T?> replace<T>(BuildContext context, WidgetBuilder builder) =>
      Navigator.of(
        context,
      ).pushReplacement<T, void>(MaterialPageRoute<T>(builder: builder));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SakuColors.surface,
      body: SafeArea(
        bottom: false,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SakuPageHeader(title: title, trailing: trailing),
              ?header,
              Expanded(
                child: scrollable
                    ? SingleChildScrollView(
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: footer == null
                            ? padding.copyWith(
                                bottom:
                                    padding.bottom +
                                    MediaQuery.paddingOf(context).bottom,
                              )
                            : padding,
                        child: child,
                      )
                    : child,
              ),
              if (footer != null) SakuPageFooter(child: footer!),
            ],
          ),
        ),
      ),
    );
  }
}

/// Baris judul halaman. Judul tetap di tengah walau aksi kanannya lebar.
class SakuPageHeader extends StatelessWidget {
  const SakuPageHeader({
    super.key,
    required this.title,
    this.trailing,
    this.onBack,
  });

  final String title;
  final Widget? trailing;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: SizedBox(
        height: 44,
        child: NavigationToolbar(
          middleSpacing: 12,
          leading: RoundIconButton(
            icon: Icons.arrow_back_rounded,
            label: 'Kembali',
            onTap: onBack ?? () => Navigator.of(context).maybePop(),
          ),
          middle: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: SakuColors.ink,
              fontSize: 17,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
          trailing: trailing,
        ),
      ),
    );
  }
}

/// Wadah aksi utama di bawah halaman.
class SakuPageFooter extends StatelessWidget {
  const SakuPageFooter({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: SakuColors.surface,
        border: Border(top: BorderSide(color: SakuColors.border)),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 14),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: child,
        ),
      ),
    );
  }
}

/// Tombol ikon bulat 44 px di baris judul.
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: BouncyTap(
          onTap: onTap,
          scaleDown: 0.9,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: SakuColors.surface,
              shape: BoxShape.circle,
              border: Border.all(color: SakuColors.border),
            ),
            child: Icon(icon, size: 20, color: SakuColors.ink),
          ),
        ),
      ),
    );
  }
}

/// Tombol teks kecil di kanan judul, misalnya "Reset" atau "Tandai dibaca".
class HeaderTextButton extends StatelessWidget {
  const HeaderTextButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: SakuColors.inkSecondary,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        minimumSize: const Size(44, 44),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// Pembuka halaman: gambar karakter, judul, dan satu kalimat penjelas.
class PageIntro extends StatelessWidget {
  const PageIntro({
    super.key,
    this.assetPath,
    this.leading,
    required this.title,
    this.subtitle,
  });

  final String? assetPath;
  final Widget? leading;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final image =
        leading ??
        (assetPath == null
            ? null
            : ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Image.asset(
                  assetPath!,
                  width: 60,
                  height: 60,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                ),
              ));
    return Column(
      children: [
        if (image != null) ...[image, const SizedBox(height: 14)],
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: SakuColors.ink,
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            height: 1.2,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 5),
          Text(
            subtitle!,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: SakuColors.inkMuted,
              fontSize: 13.5,
              height: 1.4,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ],
    );
  }
}

/// Meminta kepastian sebelum menghapus sesuatu yang tidak bisa dikembalikan.
Future<bool> confirmDelete(
  BuildContext context, {
  required String title,
  required String message,
  String actionLabel = 'Hapus',
}) => confirmAction(
  context,
  title: title,
  message: message,
  actionLabel: actionLabel,
  isDestructive: true,
);

/// Meminta kepastian untuk satu tindakan.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String actionLabel,
  String cancelLabel = 'Batal',
  bool isDestructive = false,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
      ),
      content: Text(
        message,
        style: const TextStyle(
          color: SakuColors.inkSecondary,
          fontSize: 14.5,
          height: 1.45,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(cancelLabel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: isDestructive
                ? SakuColors.dangerFill
                : SakuColors.inkFill,
          ),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(actionLabel),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
