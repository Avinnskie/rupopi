import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../components/atoms/index.dart';
import '../components/molecules/index.dart';
import '../components/providers/index.dart';
import '../data/cloud_sender.dart';

/// Menawarkan catatan mode tamu untuk dibawa ke akun yang baru masuk.
class GuestNotesPrompt {
  GuestNotesPrompt._();

  static const _askedKeyPrefix = 'rupopi_guest_move_asked_v1_';

  /// Hanya sekali per akun. Setelah itu tawarannya ada di Profil.
  static Future<void> askOnce(BuildContext context, String uid) async {
    if (context.read<FinanceProvider>().guestNotes == null) return;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('$_askedKeyPrefix$uid') ?? false) return;
    await prefs.setBool('$_askedKeyPrefix$uid', true);
    if (context.mounted) await open(context);
  }

  static Future<void> open(BuildContext context) async {
    final finance = context.read<FinanceProvider>();
    final notes = finance.guestNotes;
    if (notes == null) return;
    final moves = await confirmAction(
      context,
      title: 'Bawa catatan dari mode tamu?',
      message:
          'Ada ${notes.summary} yang dibuat sebelum masuk. Semuanya bisa '
          'dipindahkan ke akun ini. Contoh bawaan Rupopi tidak ikut.',
      actionLabel: 'Pindahkan',
      cancelLabel: 'Nanti',
    );
    if (!moves || !context.mounted) return;

    String? problem;
    final navigator = Navigator.of(context, rootNavigator: true);
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const _MovingDialog(),
      ),
    );
    try {
      await finance.moveGuestNotes();
    } on SaveFailure catch (failure) {
      problem = failure.message;
    } finally {
      if (navigator.mounted) navigator.pop();
    }
    if (!context.mounted) return;
    if (problem == null) {
      SakuToast.show(
        context,
        title: 'Catatanmu sudah pindah',
        subtitle: '${notes.summary} sekarang ada di akunmu',
        icon: Icons.check_circle_rounded,
      );
    } else {
      SakuToast.warning(
        context,
        title: 'Belum semuanya pindah',
        subtitle:
            '$problem Catatan tamunya masih ada, coba lagi lewat Profil.',
      );
    }
  }
}

class _MovingDialog extends StatelessWidget {
  const _MovingDialog();

  @override
  Widget build(BuildContext context) {
    return const PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: [
            SizedBox.square(
              dimension: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.6,
                color: SakuColors.ink,
              ),
            ),
            SizedBox(width: 18),
            Expanded(
              child: Text(
                'Memindahkan catatanmu...',
                style: TextStyle(
                  color: SakuColors.ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
