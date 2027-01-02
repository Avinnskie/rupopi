import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud_sender.dart';
import 'split_bill_model.dart';

/// Penyimpanan offline-first untuk fitur Split Bill.
///
/// Seluruh data selalu disimpan secara terisolasi per UID di perangkat dan
/// disinkronkan ke `/users/{uid}/split_bills/{billId}` saat sinkronisasi cloud
/// aktif.
class SplitBillRepository {
  SplitBillRepository({this._firestore, this._auth});

  static const _guestKey = 'rupopi_split_bills_guest_v1';

  final FirebaseFirestore? _firestore;
  final FirebaseAuth? _auth;

  String? get _activeUid => _auth?.currentUser?.uid;

  bool get isCloudSyncActive => _firestore != null && _activeUid != null;

  static String localKeyOf(String uid) => 'rupopi_split_bills_uid_$uid';

  String get _scopedKey =>
      _activeUid != null ? localKeyOf(_activeUid!) : _guestKey;

  CollectionReference<Map<String, dynamic>> _collection(String uid) =>
      _firestore!.collection('users').doc(uid).collection('split_bills');

  late final CloudSender _sender = CloudSender(readable: _readable);

  int get pendingWriteCount => _sender.pendingCount;

  set onLateFailure(void Function(SaveFailure failure)? report) =>
      _sender.onLateFailure = report;

  set onPendingWriteCountChanged(void Function(int count)? report) =>
      _sender.onPendingCountChanged = report;

  static SaveFailure _readable(Object error) {
    if (error is SaveFailure) return error;
    if (isOfflineError(error)) return SaveFailure.offline;
    return const SaveFailure('Gagal menyinkronkan Split Bill. Coba lagi.');
  }

  Future<List<SplitBillModel>> loadAll({bool offlineOnly = false}) async {
    final uid = _activeUid;
    if (isCloudSyncActive && uid != null && !offlineOnly) {
      try {
        final snap = await _collection(
          uid,
        ).get().timeout(const Duration(seconds: 12));
        if (!snap.metadata.isFromCache) {
          final items = snap.docs.map(SplitBillModel.fromFirestore).toList()
            ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
          await saveLocalCache(items);
          return items;
        }
      } catch (_) {
        // Fallback ke cache lokal saat offline atau server belum siap.
      }
    }
    return _loadLocalCache();
  }

  Future<void> saveBill(SplitBillModel bill) async {
    final uid = _activeUid;
    if (!isCloudSyncActive || uid == null) return;
    await _sender.send(_collection(uid).doc(bill.id).set(bill.toFirestore()));
  }

  Future<void> deleteBill(String billId) async {
    final uid = _activeUid;
    if (!isCloudSyncActive || uid == null) return;
    await _sender.send(_collection(uid).doc(billId).delete());
  }

  Future<void> saveLocalCache(List<SplitBillModel> bills) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = jsonEncode(bills.map((b) => b.toMap()).toList());
      await prefs.setString(_scopedKey, raw);
    } catch (_) {}
  }

  Future<List<SplitBillModel>> _loadLocalCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_scopedKey);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map>()
          .map((e) => SplitBillModel.fromMap(Map<String, dynamic>.from(e)))
          .toList()
        ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
    } catch (_) {
      return const [];
    }
  }

  Future<void> clearLocalCacheFor(String uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(localKeyOf(uid));
    } catch (_) {}
  }
}
