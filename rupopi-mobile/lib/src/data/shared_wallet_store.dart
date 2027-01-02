import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'cloud_sender.dart';
import 'shared_wallet_model.dart';
import 'wallet_model.dart';

/// Kegagalan dompet bersama yang sudah siap dibaca pengguna.
class SharedWalletFailure extends SaveFailure {
  const SharedWalletFailure(super.message);
}

/// Tempat dompet bersama disimpan. Dipisah dari Firestore supaya alurnya bisa
/// diuji tanpa jaringan.
abstract class SharedWalletStore {
  /// ID akun yang sedang masuk, atau null di mode tamu.
  Stream<String?> watchAccount();

  Stream<List<SharedWalletModel>> watchWallets(String uid);

  Stream<List<SharedEntry>> watchEntries(String walletId, DateTime since);

  /// Mengambil satu dokumen dompet bersama terbaru dari server (fallback cache
  /// saat offline), dipakai segera setelah gabung dari perangkat lain agar
  /// layar tidak menunggu stream pertama selesai.
  Future<SharedWalletModel?> fetchWallet(String walletId);

  Future<void> createWallet(SharedWalletModel wallet);

  Future<void> updateWallet(
    String walletId, {
    required String name,
    required WalletCardTheme theme,
  });

  /// Menyimpan catatan sekaligus menggeser saldonya. Saldo digeser di server,
  /// bukan ditimpa, supaya dua orang yang mencatat bersamaan tidak saling
  /// menghapus.
  Future<void> addEntry(String walletId, SharedEntry entry);

  Future<void> removeEntry(String walletId, SharedEntry entry);

  Future<SharedInvite> createInvite(SharedWalletModel wallet, String uid);

  /// Null kalau kodenya tidak ada, misalnya karena sudah dipakai.
  Future<SharedInvite?> findInvite(String code);

  Future<void> join(SharedInvite invite, SharedMember me);

  /// Keluar dari dompet. Kalau pemiliknya yang keluar, kepemilikan pindah ke
  /// anggota yang paling lama ikut.
  Future<void> leave(
    SharedWalletModel wallet,
    String uid, {
    bool forgetName = false,
  });

  Future<void> removeMember(SharedWalletModel wallet, String memberId);

  /// Hanya bisa kalau tinggal pemiliknya yang tersisa.
  Future<void> deleteWallet(SharedWalletModel wallet);

  /// Memperbarui nama dan foto sendiri yang dilihat anggota lain.
  Future<void> updateMe(String walletId, SharedMember me);
}

class SharedInviteCode {
  SharedInviteCode._();

  /// Tanpa huruf dan angka yang mirip: I, L, O, 0, dan 1.
  static const String alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  static const int length = 8;

  static String random([Random? source]) {
    final random = source ?? Random.secure();
    return [
      for (var i = 0; i < length; i++)
        alphabet[random.nextInt(alphabet.length)],
    ].join();
  }

  /// Merapikan kode yang diketik atau ditempel. Null kalau bukan kode.
  static String? parse(String input) {
    final text = input.toUpperCase();
    // Di dalam pesan undangan, kodenya selalu bertanda hubung.
    final inMessage = RegExp(
      '(?<![A-Z0-9])([$alphabet]{4})-([$alphabet]{4})(?![A-Z0-9])',
    ).firstMatch(text);
    if (inMessage != null) return '${inMessage[1]}${inMessage[2]}';
    final typed = text.replaceAll(RegExp(r'[\s-]'), '');
    return RegExp('^[$alphabet]{$length}\$').hasMatch(typed) ? typed : null;
  }
}

class FirestoreSharedWalletStore implements SharedWalletStore {
  FirestoreSharedWalletStore({
    required FirebaseFirestore firestore,
    required FirebaseAuth auth,
  }) : _db = firestore,
       _auth = auth;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;
  late final CloudSender _sender = CloudSender(readable: _readable);

  /// Dipanggil kalau tulisan yang sempat tertunda akhirnya ditolak server.
  set onLateFailure(void Function(SaveFailure failure) report) =>
      _sender.onLateFailure = report;

  /// Jumlah tulisan dompet bersama yang masih mengantre offline.
  int get pendingWriteCount => _sender.pendingCount;

  set onPendingWriteCountChanged(void Function(int count)? report) =>
      _sender.onPendingCountChanged = report;

  /// Emisi setiap kali ID token diperbarui (mis. sesudah `signInWithCustomToken`
  /// pada gerbang closed beta) agar listener dompet bersama yang sempat ditolak
  /// langsung tersambung otomatis di perangkat baru.
  Stream<String?> watchTokenChanges() =>
      _auth.idTokenChanges().map((user) => user?.uid);

  CollectionReference<Map<String, dynamic>> get _wallets =>
      _db.collection('shared_wallets');

  CollectionReference<Map<String, dynamic>> get _invites =>
      _db.collection('wallet_invites');

  CollectionReference<Map<String, dynamic>> _entries(String walletId) =>
      _wallets.doc(walletId).collection('entries');

  @override
  Stream<String?> watchAccount() =>
      _auth.authStateChanges().map((user) => user?.uid).distinct();

  @override
  Stream<List<SharedWalletModel>> watchWallets(String uid) => _wallets
      .where('memberIds', arrayContains: uid)
      .snapshots(includeMetadataChanges: true)
      .map((snap) => snap.docs.map(SharedWalletModel.fromFirestore).toList());

  @override
  Stream<List<SharedEntry>> watchEntries(String walletId, DateTime since) {
    var seenServer = false;
    return _entries(walletId)
        .where(
          'occurredAt',
          isGreaterThanOrEqualTo: Timestamp.fromDate(since),
        )
        .orderBy('occurredAt', descending: true)
        .snapshots(includeMetadataChanges: true)
        .where((snap) {
          if (!snap.metadata.isFromCache) {
            seenServer = true;
            return true;
          }
          // Jangan menampilkan laporan kosong palsu dari cache dingin sebelum
          // server menjawab, tetapi tetap tampilkan catatan yang sudah ada di
          // cache atau baru dicatat saat perangkat offline.
          return seenServer ||
              snap.metadata.hasPendingWrites ||
              snap.docs.isNotEmpty;
        })
        .map((snap) => snap.docs.map(SharedEntry.fromFirestore).toList());
  }

  @override
  Future<SharedWalletModel?> fetchWallet(String walletId) async {
    try {
      final doc = await _online(
        _wallets.doc(walletId).get(const GetOptions(source: Source.server)),
      );
      if (!doc.exists || doc.data() == null) return null;
      return SharedWalletModel.fromFirestore(doc);
    } catch (_) {
      try {
        final cached = await _wallets
            .doc(walletId)
            .get(const GetOptions(source: Source.cache));
        if (!cached.exists || cached.data() == null) return null;
        return SharedWalletModel.fromFirestore(cached);
      } catch (_) {
        return null;
      }
    }
  }

  Future<void> _send(Future<void> write) => _sender.send(write);

  /// Untuk hal yang harus dipastikan server saat itu juga.
  Future<T> _online<T>(Future<T> request) async {
    try {
      return await request.timeout(const Duration(seconds: 15));
    } catch (error) {
      throw _readable(error);
    }
  }

  SharedWalletFailure _readable(Object error) {
    if (error is SharedWalletFailure) return error;
    if (isOfflineError(error)) {
      return SharedWalletFailure(SaveFailure.offline.message);
    }
    if (error is FirebaseException && error.code == 'permission-denied') {
      return const SharedWalletFailure(
        'Kamu tidak punya akses ke dompet bersama ini.',
      );
    }
    return const SharedWalletFailure('Belum berhasil. Coba lagi sebentar.');
  }

  Map<String, dynamic> _memberData(SharedMember me) => {
    'name': me.name,
    if (me.photoUrl?.startsWith('https://') ?? false) 'photoUrl': me.photoUrl,
    'joinedAt': FieldValue.serverTimestamp(),
  };

  @override
  Future<void> createWallet(SharedWalletModel wallet) => _online(
    _wallets.doc(wallet.id).set({
      'id': wallet.id,
      'name': wallet.name,
      'themeKey': wallet.theme.code,
      'balance': wallet.balance,
      'ownerId': wallet.ownerId,
      'memberIds': wallet.memberIds,
      'members': {
        for (final member in wallet.activeMembers)
          member.id: _memberData(member),
      },
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }),
  );

  @override
  Future<void> updateWallet(
    String walletId, {
    required String name,
    required WalletCardTheme theme,
  }) => _send(
    _wallets.doc(walletId).update({
      'name': name,
      'themeKey': theme.code,
      'updatedAt': FieldValue.serverTimestamp(),
    }),
  );

  Map<String, dynamic> _shift(double delta) => {
    'balance': FieldValue.increment(delta),
    'updatedAt': FieldValue.serverTimestamp(),
  };

  @override
  Future<void> addEntry(String walletId, SharedEntry entry) {
    final batch = _db.batch()
      ..set(_entries(walletId).doc(entry.transaction.id), entry.toFirestore())
      ..update(_wallets.doc(walletId), _shift(entry.balanceDelta));
    return _send(batch.commit());
  }

  @override
  Future<void> removeEntry(String walletId, SharedEntry entry) {
    final batch = _db.batch()
      ..delete(_entries(walletId).doc(entry.transaction.id))
      ..update(_wallets.doc(walletId), _shift(-entry.balanceDelta));
    return _send(batch.commit());
  }

  @override
  Future<SharedInvite> createInvite(
    SharedWalletModel wallet,
    String uid,
  ) async {
    final invite = SharedInvite(
      code: SharedInviteCode.random(),
      walletId: wallet.id,
      walletName: wallet.name,
      ownerName: wallet.member(uid).name,
      expiresAt: DateTime.now().add(SharedInvite.lifetime),
    );
    await _online(
      _invites.doc(invite.code).set({
        'walletId': invite.walletId,
        'walletName': invite.walletName,
        'ownerName': invite.ownerName,
        'createdBy': uid,
        'createdAt': FieldValue.serverTimestamp(),
        'expiresAt': Timestamp.fromDate(invite.expiresAt),
      }),
    );
    return invite;
  }

  @override
  Future<SharedInvite?> findInvite(String code) async {
    final doc = await _online(
      _invites.doc(code).get(const GetOptions(source: Source.server)),
    );
    final data = doc.data();
    if (data == null) return null;
    return SharedInvite(
      code: code,
      walletId: data['walletId'] as String,
      walletName: data['walletName'] as String? ?? 'Dompet Bersama',
      ownerName: data['ownerName'] as String? ?? 'Pemilik dompet',
      expiresAt: (data['expiresAt'] as Timestamp).toDate(),
    );
  }

  @override
  Future<void> join(SharedInvite invite, SharedMember me) async {
    // Kodenya ikut dihapus di langkah yang sama, jadi hanya bisa dipakai
    // sekali walau dua orang menekan Gabung bersamaan.
    final batch = _db.batch()
      ..update(_wallets.doc(invite.walletId), {
        'memberIds': FieldValue.arrayUnion([me.id]),
        'members.${me.id}': _memberData(me),
        'joinCode': invite.code,
        'updatedAt': FieldValue.serverTimestamp(),
      })
      ..delete(_invites.doc(invite.code));
    try {
      await batch.commit().timeout(const Duration(seconds: 15));
    } on FirebaseException catch (error) {
      if (error.code == 'permission-denied' || error.code == 'not-found') {
        throw const SharedWalletFailure(
          'Kode ini sudah dipakai, sudah lewat 24 jam, atau dompetnya penuh. '
          'Minta kode baru ke pemiliknya.',
        );
      }
      throw _readable(error);
    } catch (error) {
      throw _readable(error);
    }
  }

  @override
  Future<void> leave(
    SharedWalletModel wallet,
    String uid, {
    bool forgetName = false,
  }) => _online(
    _wallets.doc(wallet.id).update({
      'memberIds': FieldValue.arrayRemove([uid]),
      'members.$uid.leftAt': FieldValue.serverTimestamp(),
      if (forgetName) ...{
        'members.$uid.name': 'Akun dihapus',
        'members.$uid.photoUrl': FieldValue.delete(),
      },
      if (wallet.ownerId == uid)
        'ownerId': wallet.memberIds.firstWhere((id) => id != uid),
      'updatedAt': FieldValue.serverTimestamp(),
    }),
  );

  @override
  Future<void> removeMember(SharedWalletModel wallet, String memberId) =>
      _online(
        _wallets.doc(wallet.id).update({
          'memberIds': FieldValue.arrayRemove([memberId]),
          'members.$memberId.leftAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        }),
      );

  @override
  Future<void> deleteWallet(SharedWalletModel wallet) => _online(() async {
    // Catatannya dulu, karena izinnya dibaca dari dompetnya.
    while (true) {
      final page = await _entries(wallet.id).limit(400).get();
      if (page.docs.isEmpty) break;
      final batch = _db.batch();
      for (final doc in page.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    }
    await _wallets.doc(wallet.id).delete();
  }());

  @override
  Future<void> updateMe(String walletId, SharedMember me) => _send(
    _wallets.doc(walletId).update({
      'members.${me.id}.name': me.name,
      'members.${me.id}.photoUrl':
          (me.photoUrl?.startsWith('https://') ?? false)
          ? me.photoUrl
          : FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
    }),
  );
}
