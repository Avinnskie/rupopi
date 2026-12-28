import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finance_repository.dart';
import 'wallet_setup_draft.dart';

/// Mengosongkan catatan satu akun dari HP ini setelah pemiliknya keluar.
///
/// Yang tetap disimpan hanya yang tidak ada di server dan tidak memuat uang:
/// foto profil, pengaturan notifikasi, dan pengingat buatan sendiri.
class AccountCleaner {
  AccountCleaner(this._firestore);

  static const _unsentKey = 'rupopi_unsent_accounts_v1';
  static const _patience = Duration(seconds: 4);

  final FirebaseFirestore? _firestore;

  bool _isAllSent = false;

  /// Dipanggil selagi akunnya masih masuk, karena antrean tulisan di Firestore
  /// hanya bisa ditunggu oleh pemiliknya.
  Future<void> prepare(String uid) async {
    try {
      await _firestore?.waitForPendingWrites().timeout(_patience);
      _isAllSent = true;
    } catch (_) {
      _isAllSent = false;
    }
  }

  /// Dipanggil setelah akunnya benar-benar keluar.
  Future<void> clean(String uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(FinanceRepository.localKeyOf(uid));
      await WalletSetupStore.clearAll(uid);

      // Catatan yang belum terkirim hanya ada di cache Firestore, jadi cache
      // itu dibiarkan sampai semuanya sampai di server. Tidak ada orang lain
      // yang bisa membukanya lewat aplikasi, dan saat pemiliknya masuk lagi
      // catatannya terkirim sendiri.
      final unsent = {...?prefs.getStringList(_unsentKey)};
      _isAllSent ? unsent.remove(uid) : unsent.add(uid);
      await prefs.setStringList(_unsentKey, [...unsent]);
      if (unsent.isNotEmpty) return;

      // Cache hanya bisa dihapus saat Firestore berhenti. Pemakaian berikutnya
      // menyalakannya lagi dengan pengaturan yang sama.
      await _firestore?.terminate().timeout(_patience);
      await _firestore?.clearPersistence().timeout(_patience);
    } catch (error) {
      // Keluar akun tidak boleh gagal hanya karena pembersihan ini.
      debugPrint('Data akun belum bersih: ${error.runtimeType}');
    }
  }
}
