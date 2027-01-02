import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sakuflow/src/lib/firebase_config.dart';
import 'package:sakuflow/src/lib/product_analytics.dart';
import 'package:uuid/uuid.dart';

import '../../data/shared_wallet_model.dart';
import '../../data/shared_wallet_store.dart';
import '../../data/transaction_model.dart';
import '../../data/wallet_model.dart';

enum SharedWalletStatus {
  /// Mode tamu. Dompet bersama butuh akun supaya tahu siapa mencatat apa.
  signedOut,
  loading,
  ready,

  /// Server menolak atau belum siap.
  unavailable,
}

/// Dompet yang dicatat bareng orang lain. Isinya tersambung langsung: catatan
/// dari satu HP muncul di HP lainnya tanpa dimuat ulang.
class SharedWalletProvider extends ChangeNotifier {
  SharedWalletProvider({SharedWalletStore? store})
    : _store = store ?? _defaultStore() {
    final source = _store;
    if (source is FirestoreSharedWalletStore) {
      source.onLateFailure = _handleLateFailure;
      source.onPendingWriteCountChanged = _handlePendingWriteCountChanged;
      _tokenSub = source.watchTokenChanges().listen(_handleTokenChanged);
    }
    _accountSub = source?.watchAccount().listen(
      _handleAccount,
      onError: (_) => _setStatus(SharedWalletStatus.unavailable),
    );
  }

  static SharedWalletStore? _defaultStore() {
    final firestore = FirebaseBootstrap.firestoreOrNull;
    final auth = FirebaseBootstrap.authOrNull;
    if (firestore == null || auth == null) return null;
    return FirestoreSharedWalletStore(firestore: firestore, auth: auth);
  }

  /// Jumlah bulan yang ikut dimuat, termasuk bulan ini.
  static const int monthsLoaded = 6;

  final SharedWalletStore? _store;
  final Uuid _uuid = const Uuid();

  String? _uid;
  SharedWalletStatus _status = SharedWalletStatus.signedOut;
  String? _notice;
  int _pendingWriteCount = 0;
  List<SharedWalletModel> _wallets = const [];
  final Map<String, List<SharedEntry>> _entries = {};
  StreamSubscription<String?>? _accountSub;
  StreamSubscription<String?>? _tokenSub;
  StreamSubscription<List<SharedWalletModel>>? _walletsSub;
  Timer? _walletsRetryTimer;
  final Map<String, StreamSubscription<List<SharedEntry>>> _entrySubs = {};
  final Map<String, Timer> _retries = {};
  (String, String?)? _me;
  final Set<(String, String, String?)> _syncedMe = {};
  bool _isDisposed = false;

  String? get uid => _uid;
  SharedWalletStatus get status => _status;
  List<SharedWalletModel> get wallets => List.unmodifiable(_wallets);

  /// Jumlah catatan dompet bersama yang masih mengantre offline.
  int get pendingWriteCount => _pendingWriteCount;
  bool get hasPendingWrites => _pendingWriteCount > 0;

  /// Kabar tentang tulisan yang ternyata ditolak setelah sempat tertunda.
  String? get notice => _notice;

  static DateTime oldestMonth([DateTime? now]) {
    final today = now ?? DateTime.now();
    return DateTime(today.year, today.month - monthsLoaded + 1);
  }

  bool owns(String? walletId) => _wallets.any((w) => w.id == walletId);

  SharedWalletModel? byId(String walletId) =>
      _wallets.where((w) => w.id == walletId).firstOrNull;

  /// Terbaru lebih dulu.
  List<SharedEntry> entriesOf(String walletId) =>
      _entries[walletId] ?? const [];

  bool isLoadingEntries(String walletId) => !_entries.containsKey(walletId);

  void _setStatus(SharedWalletStatus next) {
    if (_isDisposed) return;
    _status = next;
    notifyListeners();
  }

  void _handleLateFailure(Object error) {
    if (_isDisposed) return;
    _notice = 'Catatan terakhir tidak tersimpan. $error';
    notifyListeners();
  }

  void _handlePendingWriteCountChanged(int count) {
    if (_isDisposed) return;
    _pendingWriteCount = count;
    notifyListeners();
  }

  void _handleTokenChanged(String? uid) {
    if (_isDisposed || uid == null) return;
    // Ketika sesi diperbarui (mis. sesudah redeem/pindah perangkat memakai
    // customToken), listener dompet bersama yang sempat gagal permission-denied
    // harus langsung tersambung ulang tanpa menunggu ketukan manual.
    if (uid == _uid &&
        (_status == SharedWalletStatus.unavailable || _walletsSub == null)) {
      reconnect();
    }
  }

  void clearNotice() {
    if (_notice == null) return;
    _notice = null;
    notifyListeners();
  }

  void _handleAccount(String? uid) {
    if (uid == _uid && uid != null) return;
    _stopListening();
    _uid = uid;
    _wallets = const [];
    _entries.clear();
    if (uid == null) {
      _setStatus(SharedWalletStatus.signedOut);
      return;
    }
    _setStatus(SharedWalletStatus.loading);
    _listenWallets(uid);
  }

  void _stopListening() {
    _walletsRetryTimer?.cancel();
    _walletsRetryTimer = null;
    unawaited(_walletsSub?.cancel());
    _walletsSub = null;
    for (final sub in _entrySubs.values) {
      unawaited(sub.cancel());
    }
    _entrySubs.clear();
    for (final timer in _retries.values) {
      timer.cancel();
    }
    _retries.clear();
  }

  void _listenWallets(String uid, {int attempt = 0}) {
    _walletsRetryTimer?.cancel();
    unawaited(_walletsSub?.cancel());
    _walletsSub = _store!.watchWallets(uid).listen(
      (wallets) {
        _walletsRetryTimer?.cancel();
        _wallets = [...wallets]
          ..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
        final ids = {for (final w in _wallets) w.id};
        for (final id in _entrySubs.keys.toList()) {
          if (ids.contains(id)) continue;
          unawaited(_entrySubs.remove(id)!.cancel());
          _entries.remove(id);
        }
        for (final id in ids) {
          if (!_entrySubs.containsKey(id)) _listenEntries(id);
        }
        _syncMe();
        _setStatus(SharedWalletStatus.ready);
      },
      onError: (_) {
        _walletsSub = null;
        _setStatus(SharedWalletStatus.unavailable);
        // Coba sambung ulang otomatis dengan backoff bila kegagalan terjadi
        // sesaat saat token beta sedang disegarkan atau sinyal berpindah.
        if (_isDisposed || _uid != uid || attempt >= 4) return;
        _walletsRetryTimer?.cancel();
        _walletsRetryTimer = Timer(
          Duration(seconds: 1 << attempt),
          () {
            if (_isDisposed || _uid != uid) return;
            _listenWallets(uid, attempt: attempt + 1);
          },
        );
      },
    );
  }

  void _listenEntries(String walletId, {int attempt = 0}) {
    final oldest = oldestMonth();
    _entrySubs[walletId] = _store!
        // Perbandingan bulan terlama memerlukan satu bulan tambahan.
        .watchEntries(walletId, DateTime(oldest.year, oldest.month - 1))
        .listen(
          (entries) {
            _entries[walletId] = [...entries]
              ..sort(
                (a, b) => b.transaction.occurredAt.compareTo(
                  a.transaction.occurredAt,
                ),
              );
            notifyListeners();
          },
          onError: (_) {
            // Dompet yang baru dibuat sempat terlihat di HP sebelum sampai di
            // server, jadi izin membaca catatannya bisa ditolak sesaat.
            if (_isDisposed || !owns(walletId) || attempt >= 4) return;
            _retries[walletId]?.cancel();
            _retries[walletId] = Timer(
              Duration(seconds: 1 << attempt),
              () => _listenEntries(walletId, attempt: attempt + 1),
            );
          },
        );
  }

  /// Menyambung ulang, dipakai saat halaman ditarik ke bawah.
  void reconnect() {
    final uid = _uid;
    if (uid == null) return;
    _stopListening();
    if (_status == SharedWalletStatus.unavailable) {
      _setStatus(SharedWalletStatus.loading);
    }
    _listenWallets(uid);
  }

  /// Menyambung ulang hanya bila listener sempat putus/ditolak (mis. sesudah
  /// login/redeem beta atau aplikasi kembali aktif dari latar belakang).
  void reconnectIfNeeded() {
    final uid = _uid;
    if (uid == null) return;
    if (_status == SharedWalletStatus.unavailable || _walletsSub == null) {
      reconnect();
    }
  }

  (SharedWalletStore, String) _ready() {
    final store = _store;
    final uid = _uid;
    if (store == null || uid == null) {
      throw const SharedWalletFailure(
        'Masuk ke akunmu dulu untuk memakai dompet bersama.',
      );
    }
    return (store, uid);
  }

  Future<SharedWalletModel> create({
    required String name,
    required WalletCardTheme theme,
    required double balance,
    required String myName,
    String? myPhotoUrl,
  }) async {
    final (store, uid) = _ready();
    final wallet = SharedWalletModel(
      id: _uuid.v4(),
      name: name.trim(),
      theme: theme,
      balance: balance,
      ownerId: uid,
      memberIds: [uid],
      members: {uid: SharedMember(id: uid, name: myName, photoUrl: myPhotoUrl)},
    );
    await store.createWallet(wallet);
    ProductAnalytics.instance.log(ProductEvent.sharedWalletCreated());
    if (!owns(wallet.id)) {
      _wallets = [..._wallets, wallet]
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      if (!_entrySubs.containsKey(wallet.id)) {
        _listenEntries(wallet.id);
      }
      notifyListeners();
    }
    return wallet;
  }

  Future<void> update(
    String walletId, {
    required String name,
    required WalletCardTheme theme,
  }) {
    final (store, _) = _ready();
    return store.updateWallet(walletId, name: name.trim(), theme: theme);
  }

  Future<void> record(String walletId, TransactionModel transaction) {
    final (store, uid) = _ready();
    return store.addEntry(
      walletId,
      SharedEntry(createdBy: uid, transaction: transaction),
    );
  }

  /// Hanya pencatatnya yang boleh menghapus. Kalau orangnya sudah keluar,
  /// pemilik dompet yang boleh.
  bool canRemove(String walletId, SharedEntry entry) {
    final wallet = byId(walletId);
    if (wallet == null || _uid == null) return false;
    return entry.createdBy == _uid ||
        wallet.ownerId == _uid && !wallet.memberIds.contains(entry.createdBy);
  }

  Future<void> removeEntry(String walletId, String entryId) async {
    final (store, _) = _ready();
    final entry = entriesOf(
      walletId,
    ).where((e) => e.transaction.id == entryId).firstOrNull;
    if (entry == null || !canRemove(walletId, entry)) return;
    await store.removeEntry(walletId, entry);
  }

  Future<SharedInvite> invite(String walletId) {
    final (store, uid) = _ready();
    final wallet = byId(walletId);
    if (wallet == null || wallet.ownerId != uid) {
      throw const SharedWalletFailure(
        'Hanya pemilik dompet yang bisa mengundang.',
      );
    }
    if (wallet.isFull) {
      throw const SharedWalletFailure(
        'Dompet ini sudah berisi ${SharedWalletModel.maxMembers} orang.',
      );
    }
    return store.createInvite(wallet, uid);
  }

  Future<SharedInvite> lookUp(String input) async {
    final (store, _) = _ready();
    final code = SharedInviteCode.parse(input);
    if (code == null) {
      throw const SharedWalletFailure(
        'Kodenya 8 huruf dan angka, contohnya K7QM-2XHD.',
      );
    }
    final invite = await store.findInvite(code);
    if (invite == null) {
      throw const SharedWalletFailure(
        'Kode ini tidak ditemukan atau sudah dipakai.',
      );
    }
    if (invite.isExpired) {
      throw const SharedWalletFailure(
        'Kode ini sudah lewat 24 jam. Minta kode baru ke pemiliknya.',
      );
    }
    if (owns(invite.walletId)) {
      throw SharedWalletFailure(
        'Kamu sudah ada di dompet ${invite.walletName}.',
      );
    }
    return invite;
  }

  Future<void> join(
    SharedInvite invite, {
    required String myName,
    String? myPhotoUrl,
  }) async {
    final (store, uid) = _ready();
    final me = SharedMember(id: uid, name: myName, photoUrl: myPhotoUrl);
    await store.join(invite, me);
    // Ambil dokumen dompet terbaru segera setelah bergabung dari perangkat lain
    // agar layar SharedWalletPage tidak sempat menampilkan "sudah tidak ada"
    // sebelum stream realtime mengirimkan pembaruan pertama.
    final joined = await store.fetchWallet(invite.walletId);
    if (!_isDisposed && joined != null) {
      _wallets = [
        for (final w in _wallets)
          if (w.id != joined.id) w,
        joined,
      ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      if (!_entrySubs.containsKey(joined.id)) {
        _listenEntries(joined.id);
      }
      _setStatus(SharedWalletStatus.ready);
    } else if (!_isDisposed && _status == SharedWalletStatus.unavailable) {
      reconnect();
    }
  }

  Future<void> leave(String walletId) async {
    final (store, uid) = _ready();
    final wallet = byId(walletId);
    if (wallet == null) return;
    if (wallet.memberIds.length <= 1) {
      await store.deleteWallet(wallet);
    } else {
      await store.leave(wallet, uid);
    }
    _forget(walletId);
  }

  void _forget(String walletId) {
    _wallets = [
      for (final w in _wallets)
        if (w.id != walletId) w,
    ];
    unawaited(_entrySubs.remove(walletId)?.cancel());
    _entries.remove(walletId);
    if (!_isDisposed) notifyListeners();
  }

  Future<void> removeMember(String walletId, String memberId) async {
    final (store, uid) = _ready();
    final wallet = byId(walletId);
    if (wallet == null || wallet.ownerId != uid || memberId == uid) return;
    await store.removeMember(wallet, memberId);
  }

  /// Nama dan foto dari profil, supaya yang dilihat anggota lain selalu sama.
  void setMe({required String name, String? photoUrl}) {
    final photo = (photoUrl?.startsWith('https://') ?? false) ? photoUrl : null;
    if (name.trim().isEmpty || (name, photo) == _me) return;
    _me = (name, photo);
    _syncMe();
  }

  void _syncMe() {
    final uid = _uid;
    final (name, photo) = _me ?? (null, null);
    if (uid == null || name == null) return;
    for (final wallet in _wallets) {
      final me = wallet.members[uid];
      if (me == null || me.name == name && me.photoUrl == photo) continue;
      // Sekali saja per perubahan. Kalau ditolak server, jangan diulang terus.
      if (!_syncedMe.add((wallet.id, name, photo))) continue;
      unawaited(
        _store!
            .updateMe(
              wallet.id,
              SharedMember(id: uid, name: name, photoUrl: photo),
            )
            .catchError((Object _) {}),
      );
    }
  }

  /// Dipanggil sebelum akun dihapus: keluar dari semua dompet, dan namanya
  /// ikut dihapus dari catatan anggota lain.
  Future<void> leaveAllForAccountDeletion() async {
    final store = _store;
    final uid = _uid;
    if (store == null || uid == null) return;
    // Server belum mengenal dompet bersama, jadi tidak ada yang ditinggalkan.
    // Penghapusan akunnya sendiri tidak boleh ikut gagal.
    if (_status == SharedWalletStatus.unavailable) return;
    final joined = await store.watchWallets(uid).first;
    for (final wallet in joined) {
      if (wallet.memberIds.length <= 1) {
        await store.deleteWallet(wallet);
      } else {
        await store.leave(wallet, uid, forgetName: true);
      }
      _forget(wallet.id);
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _stopListening();
    unawaited(_tokenSub?.cancel());
    unawaited(_accountSub?.cancel());
    super.dispose();
  }
}
