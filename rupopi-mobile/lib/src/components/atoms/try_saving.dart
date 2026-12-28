import 'package:flutter/widgets.dart';

import '../../data/cloud_sender.dart';
import 'saku_toast.dart';

/// Menyimpan isian sebuah halaman. Hasilnya false kalau server menolak, dan
/// alasannya sudah ditampilkan, jadi halamannya jangan ditutup.
Future<bool> trySaving(
  BuildContext context,
  Future<void> Function() save,
) async {
  try {
    await save();
    return true;
  } on SaveFailure catch (failure) {
    if (context.mounted) {
      SakuToast.warning(
        context,
        title: 'Belum tersimpan',
        subtitle: failure.message,
      );
    }
    return false;
  }
}
