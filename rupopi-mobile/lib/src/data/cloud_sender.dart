import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

/// Kegagalan menyimpan atau memuat yang sudah siap dibaca pengguna.
class SaveFailure implements Exception {
  const SaveFailure(this.message);

  final String message;

  static const offline = SaveFailure(
    'Tidak ada sambungan internet. Coba lagi sebentar.',
  );

  @override
  String toString() => message;
}

bool isOfflineError(Object error) =>
    error is TimeoutException ||
    error is FirebaseException && error.code == 'unavailable';

/// Mengirim tulisan ke Firestore tanpa membuat layar menunggu sinyal.
///
/// Tanpa sinyal, Firestore menyimpan tulisannya di HP lalu mengirimnya sendiri
/// nanti, tetapi `Future`-nya baru selesai setelah sampai di server. Jadi cukup
/// ditunggu sebentar. Kalau ternyata ditolak belakangan, [onLateFailure] yang
/// memberi tahu.
class CloudSender {
  CloudSender({
    required this.readable,
    this.onLateFailure,
    this.onPendingCountChanged,
  });

  final SaveFailure Function(Object error) readable;
  void Function(SaveFailure failure)? onLateFailure;
  void Function(int pendingCount)? onPendingCountChanged;

  int _queued = 0;

  int get pendingCount => _queued;
  bool get hasPendingWrites => _queued > 0;

  void _setQueued(int next) {
    if (_queued == next) return;
    _queued = next;
    onPendingCountChanged?.call(_queued);
  }

  Future<void> send(Future<void> write) async {
    var isWaiting = true;
    final guarded = write.then<void>(
      (_) {},
      onError: (Object error) {
        if (isWaiting) throw readable(error);
        onLateFailure?.call(readable(error));
      },
    );
    await guarded.timeout(
      // Masih ada yang mengantre berarti sinyalnya memang belum ada.
      _queued > 0
          ? const Duration(milliseconds: 300)
          : const Duration(seconds: 4),
      onTimeout: () {
        isWaiting = false;
        _setQueued(_queued + 1);
        unawaited(
          guarded.whenComplete(() {
            _setQueued(_queued > 0 ? _queued - 1 : 0);
          }),
        );
      },
    );
  }
}
