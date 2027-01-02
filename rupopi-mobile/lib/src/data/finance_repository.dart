import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'bill_debt_model.dart';
import 'budget_model.dart';
import 'cloud_sender.dart';
import 'demo_seed_data.dart';
import 'entrusted_fund_model.dart';
import 'guest_notes.dart';
import 'planned_purchase_model.dart';
import 'savings_goal_model.dart';
import 'starter_wallets.dart';
import 'transaction_model.dart';
import 'wallet_model.dart';
import 'wallet_setup_draft.dart';

class FinanceRepository {
  FinanceRepository({this._firestore, this._auth});

  static const _legacyLocalKey = 'sakuflow_local_snapshot_v2';
  static const _guestLocalKey = 'rupopi_local_snapshot_guest_v3';
  static const _manualOfflinePrefKey = 'rupopi_manual_offline_mode_v1';

  final FirebaseFirestore? _firestore;
  final FirebaseAuth? _auth;

  bool _manualOfflineMode = false;
  DateTime? _lastSyncedAt;

  bool get isManualOfflineMode => _manualOfflineMode;
  DateTime? get lastSyncedAt => _lastSyncedAt;
  int get pendingWriteCount => _sender.pendingCount;
  bool get hasPendingWrites => _sender.hasPendingWrites;

  set onPendingWriteCountChanged(void Function(int count)? report) =>
      _sender.onPendingCountChanged = report;

  String? get _activeUserId => _auth?.currentUser?.uid;

  /// Per-UID isolated local cache key so multiple SaaS accounts on one device
  /// never read or overwrite each other's offline snapshot.
  String get _scopedLocalKey =>
      _activeUserId != null ? localKeyOf(_activeUserId!) : _guestLocalKey;

  static String localKeyOf(String uid) => 'rupopi_local_snapshot_uid_$uid';

  bool get isCloudSyncActive => _firestore != null && _activeUserId != null;

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _firestore!.collection('users').doc(uid);

  DocumentReference<Map<String, dynamic>> _summaryDoc(String uid) =>
      _userDoc(uid).collection('meta').doc('summary');

  CollectionReference<Map<String, dynamic>> _walletsCol(String uid) =>
      _userDoc(uid).collection('wallets');

  CollectionReference<Map<String, dynamic>> _transactionsCol(String uid) =>
      _userDoc(uid).collection('transactions');

  CollectionReference<Map<String, dynamic>> _savingsGoalsCol(String uid) =>
      _userDoc(uid).collection('savings_goals');

  CollectionReference<Map<String, dynamic>> _budgetsCol(String uid) =>
      _userDoc(uid).collection('budgets');

  CollectionReference<Map<String, dynamic>> _billsDebtsCol(String uid) =>
      _userDoc(uid).collection('bills_debts');

  CollectionReference<Map<String, dynamic>> _entrustedFundsCol(String uid) =>
      _userDoc(uid).collection('entrusted_funds');

  CollectionReference<Map<String, dynamic>> _plannedPurchasesCol(String uid) =>
      _userDoc(uid).collection('planned_purchases');

  CollectionReference<Map<String, dynamic>> _splitBillsCol(String uid) =>
      _userDoc(uid).collection('split_bills');

  /// Memuat preferensi Mode Offline manual dan menyinkronkan status jaringan
  /// Firestore sebelum snapshot pertama diambil.
  Future<bool> loadManualOfflinePreference() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getBool(_manualOfflinePrefKey) ?? false;
      _manualOfflineMode = saved;
      if (saved && _firestore != null) {
        try {
          await _firestore.disableNetwork();
        } catch (_) {
          // Tidak semua platform/mock mendukung disableNetwork.
        }
      }
      return saved;
    } catch (_) {
      return _manualOfflineMode;
    }
  }

  /// Mengaktifkan atau mematikan Mode Offline secara sadar (misalnya saat
  /// hemat kuota atau tanpa sinyal) menggunakan `disableNetwork`/`enableNetwork`.
  Future<void> setManualOfflineMode(bool enabled) async {
    _manualOfflineMode = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_manualOfflinePrefKey, enabled);
    } catch (_) {
      // Non-fatal jika SharedPreferences tidak tersedia.
    }
    final db = _firestore;
    if (db == null) return;
    try {
      if (enabled) {
        await db.disableNetwork();
      } else {
        await db.enableNetwork();
      }
    } catch (_) {
      // Abaikan jika platform tidak mendukung toggle jaringan eksplisit.
    }
  }

  /// Menunggu antrean tulis offline terkirim saat kembali online (maksimal 8 dtk).
  Future<void> flushPendingWrites() async {
    final db = _firestore;
    if (!isCloudSyncActive || db == null || _manualOfflineMode) return;
    try {
      await db.waitForPendingWrites().timeout(const Duration(seconds: 8));
    } catch (_) {
      // Jika jaringan belum stabil, Firestore akan melanjutkan di latar.
    }
  }

  /// Tanpa [withStarters], akun yang masih kosong dibiarkan kosong. Dipakai
  /// selama onboarding, karena dompetnya sedang dipilih sendiri.
  ///
  /// Satu snapshot transaksi lengkap menjadi dasar semua laporan. Cache
  /// Firestore dapat terpotong karena eviksi, jadi hanya salinan lokal
  /// bertanda lengkap yang boleh dipakai saat offline.
  Future<FinanceSnapshot> loadSnapshot({bool withStarters = true}) async {
    if (isCloudSyncActive) {
      return _loadCloudSnapshot(_activeUserId!, withStarters: withStarters);
    }
    final local = await _loadLocalSnapshot();
    if (local != null) return local;
    final seeded = DemoSeedData.createInitialSnapshot();
    await saveLocalSnapshot(seeded);
    return seeded;
  }

  /// Alasan data yang terakhir dimuat bukan yang terbaru dari server. Null
  /// kalau memang yang terbaru.
  SaveFailure? staleReason;

  /// Data contoh hanya untuk mode tamu. Kalau catatan akun belum bisa dimuat,
  /// lebih baik gagal dengan jujur daripada menampilkan saldo karangan.
  Future<FinanceSnapshot> _loadCloudSnapshot(
    String uid, {
    required bool withStarters,
  }) async {
    staleReason = null;
    if (_manualOfflineMode) {
      staleReason = const SaveFailure(
        'Mode offline aktif. Menampilkan catatan yang tersimpan di perangkat.',
      );
      final local = await _loadLocalSnapshot();
      if (local != null) return local;
      throw staleReason!;
    }
    try {
      final cloud = await _fetchFromFirestore(uid);
      if (uid != _activeUserId) throw SaveFailure.offline;
      _lastSyncedAt = DateTime.now();
      if (cloud.wallets.isNotEmpty) return cloud;
      // Kosong menurut HP belum tentu kosong di server. Dompet awal hanya
      // dibuat kalau server yang bilang kosong, supaya saldo lama tidak
      // tertimpa nol.
      if (!withStarters) return cloud;

      final starterWallets = _buildStarterCloudWallets();
      await commit((changes) => starterWallets.forEach(changes.saveWallet));
      final started = FinanceSnapshot(
        wallets: starterWallets,
        transactions: cloud.transactions,
        savingsGoals: cloud.savingsGoals,
        budgets: cloud.budgets,
        billsDebts: cloud.billsDebts,
        entrustedFunds: cloud.entrustedFunds,
        plannedPurchases: cloud.plannedPurchases,
      );
      return started;
    } catch (error) {
      staleReason = _readable(error);
      if (error is FirebaseException && error.code == 'permission-denied') {
        throw const SaveFailure(
          'Akses ditolak. Masuk ulang untuk memeriksa sesi.',
        );
      }
      if (uid != _activeUserId) throw staleReason!;
      final local = await _loadLocalSnapshot();
      if (local != null) return local;
      throw staleReason!;
    }
  }

  static SaveFailure _readable(Object error) {
    if (error is SaveFailure) return error;
    if (isOfflineError(error)) return SaveFailure.offline;
    if (error is FormatException) {
      return const SaveFailure(
        'Riwayat transaksi belum lengkap. Coba sinkronkan lagi.',
      );
    }
    return const SaveFailure(
      'Server belum bisa dihubungi. Coba lagi sebentar.',
    );
  }

  late final CloudSender _sender = CloudSender(readable: _readable);

  /// Dipanggil kalau tulisan yang sempat tertunda akhirnya ditolak server.
  set onLateFailure(void Function(SaveFailure failure)? report) =>
      _sender.onLateFailure = report;

  /// Mengirim beberapa perubahan sekaligus. Semuanya sampai, atau tidak sama
  /// sekali, jadi saldo tidak pernah berubah tanpa catatannya.
  Future<void> commit(void Function(CloudChanges changes) build) async {
    if (!isCloudSyncActive) return;
    final batch = _firestore!.batch();
    build(CloudChanges._(_userDoc(_activeUserId!), batch));
    await _sender.send(batch.commit());
  }

  /// Dompet awal untuk yang melewati pengaturan dompet. Saldonya belum
  /// diketahui, bukan nol.
  List<WalletModel> _buildStarterCloudWallets() {
    WalletModel starter(
      String id,
      String name,
      WalletType type,
      WalletCardTheme theme,
      int order,
    ) => WalletModel(
      id: '${StarterWallets.idPrefix}$id',
      name: name,
      type: type,
      accountSuffix: WalletModel.noSuffix,
      balance: 0,
      isBalanceKnown: false,
      theme: theme,
      sortOrder: order,
    );

    return [
      starter(
        'bank',
        'Rekening Utama',
        WalletType.bank,
        WalletCardTheme.yellow,
        0,
      ),
      starter(
        'ewallet',
        'E-Wallet',
        WalletType.ewallet,
        WalletCardTheme.mint,
        1,
      ),
      starter('cash', 'Dompet Tunai', WalletType.cash, WalletCardTheme.blue, 2),
    ];
  }

  // ---------------------------------------------------------------------------
  // Catatan mode tamu
  // ---------------------------------------------------------------------------

  /// Catatan buatan sendiri yang tertinggal di mode tamu. Null kalau tidak ada,
  /// atau kalau sekarang memang sedang di mode tamu.
  Future<GuestNotes?> loadGuestNotes() async {
    if (!isCloudSyncActive) return null;
    final guest = await _loadLocalSnapshot(ofGuest: true);
    return guest == null ? null : GuestNotes.pick(guest);
  }

  /// Memindahkan [notes] ke akun yang sekarang berisi [into]. Yang sudah ada di
  /// akun tidak pernah ditimpa.
  ///
  /// Setiap kiriman ditunggu sampai diterima server.
  Future<void> moveGuestNotes(
    GuestNotes notes, {
    required FinanceSnapshot into,
  }) async {
    final moved = notes.forAccount(_activeUserId!);
    bool isNew(String id, Iterable<String> existing) => !existing.contains(id);

    final movedBudgetIds = {for (final b in moved.budgets) b.id};
    final budgetedCategories = {
      for (final b in into.budgets)
        if (!movedBudgetIds.contains(b.id)) b.categoryId,
    };

    final existingTxIds = {for (final t in into.transactions) t.id};
    final newTransactions = [
      for (final t in moved.transactions)
        if (!existingTxIds.contains(t.id)) t,
    ];

    for (var i = 0; i < newTransactions.length; i += 200) {
      final chunk = newTransactions.skip(i).take(200);
      await _commitConfirmed((cloud) => chunk.forEach(cloud.saveTransaction));
    }

    final otherSteps = <void Function(CloudChanges)>[
      for (final b in moved.budgets)
        if (!budgetedCategories.contains(b.categoryId) &&
            isNew(b.id, into.budgets.map((e) => e.id)))
          (cloud) => cloud.saveBudget(b),
      for (final b in moved.billsDebts)
        if (isNew(b.id, into.billsDebts.map((e) => e.id)))
          (cloud) => cloud.saveBillDebt(b),
      for (final f in moved.entrustedFunds)
        if (isNew(f.id, into.entrustedFunds.map((e) => e.id)))
          (cloud) => cloud.saveEntrustedFund(f),
      for (final p in moved.plannedPurchases)
        if (isNew(p.id, into.plannedPurchases.map((e) => e.id)))
          (cloud) => cloud.savePlannedPurchase(p),
    ];
    for (var i = 0; i < otherSteps.length; i += 200) {
      await _commitConfirmed((cloud) {
        for (final step in otherSteps.skip(i).take(200)) {
          step(cloud);
        }
      });
    }

    for (final goal in moved.savingsGoals) {
      if (!isNew(goal.id, into.savingsGoals.map((e) => e.id))) continue;
      final firstChunk = goal.contributions.take(350).toList();
      await _commitConfirmed((cloud) {
        cloud.saveSavingsGoal(goal);
        firstChunk.forEach(cloud.saveContribution);
      });
      for (var i = 350; i < goal.contributions.length; i += 350) {
        final chunk = goal.contributions.skip(i).take(350);
        await _commitConfirmed((cloud) {
          chunk.forEach(cloud.saveContribution);
        });
      }
    }

    // Dompet dikirim terakhir. Kalau pemindahannya terputus dan diulang, saldo
    // yang sudah dipakai mencatat lagi tidak ikut tertimpa.
    final wallets = [
      for (final w in moved.wallets)
        if (isNew(w.id, into.wallets.map((e) => e.id))) w,
    ];
    if (wallets.isNotEmpty) {
      final usedIds = {
        for (final t in into.transactions) ...[
          t.walletId,
          ?t.destinationWalletId,
        ],
        for (final f in into.entrustedFunds) f.walletId,
      };
      await _commitConfirmed((cloud) {
        for (final (i, w) in wallets.indexed) {
          cloud.saveWallet(w.copyWith(sortOrder: into.wallets.length + i));
        }
        for (final w in into.wallets) {
          if (StarterWallets.isStarter(w) &&
              w.balance == 0 &&
              !usedIds.contains(w.id)) {
            cloud.removeWallet(w.id);
          }
        }
      });
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_guestLocalKey);
    await prefs.remove(_legacyLocalKey);
  }

  Future<void> _commitConfirmed(
    void Function(CloudChanges changes) build,
  ) async {
    final batch = _firestore!.batch();
    build(CloudChanges._(_userDoc(_activeUserId!), batch));
    try {
      await batch.commit().timeout(const Duration(seconds: 20));
    } catch (error) {
      throw error is TimeoutException ? SaveFailure.offline : _readable(error);
    }
  }

  Future<FinanceSnapshot?> _loadLocalSnapshot({bool ofGuest = false}) async {
    final prefs = await SharedPreferences.getInstance();
    var raw = prefs.getString(ofGuest ? _guestLocalKey : _scopedLocalKey);
    if ((raw == null || raw.isEmpty) && (ofGuest || _activeUserId == null)) {
      raw = prefs.getString(_legacyLocalKey);
    }
    if (raw == null || raw.isEmpty) return null;

    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final wallets = (decoded['wallets'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(WalletModel.fromMap)
          .toList();
      if (!ofGuest && isCloudSyncActive && decoded['completeLedger'] != true) {
        return null;
      }
      final transactions = (decoded['transactions'] as List)
          .cast<Map<String, dynamic>>()
          .map(TransactionModel.fromMap)
          .toList();
      final goals = (decoded['savings_goals'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(SavingsGoalModel.fromMap)
          .toList();
      final budgets = (decoded['budgets'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(BudgetModel.fromMap)
          .toList();
      final bills = (decoded['bills_debts'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(BillDebtModel.fromMap)
          .toList();
      final entrusted = (decoded['entrusted_funds'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(EntrustedFundModel.fromMap)
          .toList();
      final planned = (decoded['planned_purchases'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(PlannedPurchaseModel.fromMap)
          .toList();
      return FinanceSnapshot(
        wallets: wallets,
        transactions: transactions,
        savingsGoals: goals,
        budgets: budgets,
        billsDebts: bills,
        entrustedFunds: entrusted,
        plannedPurchases: planned,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> saveLocalSnapshot(FinanceSnapshot snapshot) async {
    final key = _scopedLocalKey;
    final prefs = await SharedPreferences.getInstance();
    final payload = {
      'wallets': snapshot.wallets.map((w) => w.toMap()).toList(),
      'transactions': snapshot.transactions.map((t) => t.toMap()).toList(),
      'savings_goals': snapshot.savingsGoals
          .map((g) => g.toMap(includeContributions: true))
          .toList(),
      'budgets': snapshot.budgets.map((b) => b.toMap()).toList(),
      'bills_debts': snapshot.billsDebts.map((b) => b.toMap()).toList(),
      'entrusted_funds': snapshot.entrustedFunds.map((e) => e.toMap()).toList(),
      'planned_purchases': snapshot.plannedPurchases
          .map((p) => p.toMap())
          .toList(),
      'completeLedger': true,
    };
    await prefs.setString(key, jsonEncode(payload));
  }

  Future<void> resetLocalDemo() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_scopedLocalKey);
    if (_activeUserId == null) {
      await prefs.remove(_legacyLocalKey);
    }
  }

  /// Purges every Firestore document & subcollection owned by the signed-in
  /// user (including `/users/{uid}/meta/summary`) along with their local
  /// offline cache (required by App Store & Google Play policies).
  Future<void> deleteAllCloudDataForCurrentUser() async {
    final uid = _activeUserId;
    if (!isCloudSyncActive || uid == null) return;

    const fromServer = GetOptions(source: Source.server);
    const patience = Duration(seconds: 30);

    Future<void> deleteCollection(
      CollectionReference<Map<String, dynamic>> col,
    ) async {
      final snap = await col.get(fromServer).timeout(patience);
      if (snap.docs.isEmpty) return;
      for (var i = 0; i < snap.docs.length; i += 400) {
        final batch = _firestore!.batch();
        final end = (i + 400).clamp(0, snap.docs.length);
        for (var j = i; j < end; j++) {
          batch.delete(snap.docs[j].reference);
        }
        await batch.commit().timeout(patience);
      }
    }

    final goalsSnap = await _savingsGoalsCol(
      uid,
    ).get(fromServer).timeout(patience);
    for (final goalDoc in goalsSnap.docs) {
      await deleteCollection(goalDoc.reference.collection('contributions'));
    }

    await deleteCollection(_savingsGoalsCol(uid));
    await deleteCollection(_walletsCol(uid));
    await deleteCollection(_transactionsCol(uid));
    await deleteCollection(_budgetsCol(uid));
    await deleteCollection(_billsDebtsCol(uid));
    await deleteCollection(_entrustedFundsCol(uid));
    await deleteCollection(_plannedPurchasesCol(uid));
    await deleteCollection(_splitBillsCol(uid));

    // Hapus juga ringkasan agregat `/users/{uid}/meta/summary` secara eksplisit
    // karena aturan keamanan hanya membuka `docId == 'summary'` (bukan `list`).
    try {
      await _summaryDoc(uid).delete().timeout(patience);
    } on FirebaseException catch (e) {
      if (e.code != 'not-found') rethrow;
    }

    await _userDoc(uid).delete().timeout(patience);

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(localKeyOf(uid));
    await WalletSetupStore.clearAll(uid);
  }

  /// Satu dokumen yang rusak dilewati, bukan menggagalkan semuanya.
  static List<T> _readAll<T>(
    QuerySnapshot<Map<String, dynamic>> snap,
    T Function(DocumentSnapshot<Map<String, dynamic>> doc) read,
  ) {
    final items = <T>[];
    for (final doc in snap.docs) {
      try {
        items.add(read(doc));
      } catch (error) {
        if (kDebugMode) {
          debugPrint('Dokumen ${doc.id} dilewati: ${error.runtimeType}');
        }
      }
    }
    return items;
  }

  /// Menghapus target tabungan beserta setorannya secara bertahap (<= 350 per
  /// batch) agar target dengan >= 499 setoran tidak gagal melewati batas batch.
  Future<void> deleteSavingsGoalChunked(SavingsGoalModel goal) async {
    if (!isCloudSyncActive) return;
    final goalDoc = _savingsGoalsCol(_activeUserId!).doc(goal.id);
    final contributions = goal.contributions;
    if (contributions.length <= 350) {
      await commit((cloud) => cloud.removeSavingsGoal(goal));
      return;
    }
    for (var i = 0; i < contributions.length; i += 350) {
      final chunk = contributions.skip(i).take(350);
      final batch = _firestore!.batch();
      for (final c in chunk) {
        batch.delete(goalDoc.collection('contributions').doc(c.id));
      }
      await _sender.send(batch.commit());
    }
    await commit((cloud) => cloud.removeSavingsGoalDocOnly(goal.id));
  }

  Future<FinanceSnapshot> _fetchFromFirestore(String uid) async {
    final results = await Future.wait<QuerySnapshot<Map<String, dynamic>>>([
      _walletsCol(uid).get(),
      _transactionsCol(uid).get(),
      _savingsGoalsCol(uid).get(),
      _budgetsCol(uid).get(),
      _billsDebtsCol(uid).get(),
      _entrustedFundsCol(uid).get(),
      _plannedPurchasesCol(uid).get(),
    ]);
    if (results.any((snap) => snap.metadata.isFromCache)) {
      throw SaveFailure.offline;
    }

    // Jangan melewati transaksi yang gagal dibaca atau memfilter dokumen
    // tanpa occurredAt lewat orderBy. Riwayat yang rusak harus gagal utuh.
    final transactions =
        results[1].docs.map(TransactionModel.fromFirestore).toList()
          ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));

    final wallets = _readAll(results[0], WalletModel.fromFirestore)
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

    final contributions = await Future.wait([
      for (final doc in results[2].docs)
        doc.reference.collection('contributions').get(),
    ]);
    if (contributions.any((snap) => snap.metadata.isFromCache)) {
      throw SaveFailure.offline;
    }
    final contributionsByGoal = {
      for (final (i, doc) in results[2].docs.indexed)
        doc.id: _readAll(contributions[i], SavingsContribution.fromFirestore)
          ..sort((a, b) => b.contributedAt.compareTo(a.contributedAt)),
    };
    final goals = _readAll(
      results[2],
      (doc) => SavingsGoalModel.fromFirestore(
        doc,
        contributions: contributionsByGoal[doc.id]!,
      ),
    );

    final budgets = _readAll(results[3], BudgetModel.fromFirestore);
    final billsDebts = _readAll(results[4], BillDebtModel.fromFirestore)
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
    final entrustedFunds = _readAll(
      results[5],
      EntrustedFundModel.fromFirestore,
    )..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final plannedPurchases = _readAll(
      results[6],
      PlannedPurchaseModel.fromFirestore,
    )..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return FinanceSnapshot(
      wallets: wallets,
      transactions: transactions,
      savingsGoals: goals,
      budgets: budgets,
      billsDebts: billsDebts,
      entrustedFunds: entrustedFunds,
      plannedPurchases: plannedPurchases,
    );
  }
}

/// Perubahan milik satu akun yang dikirim bersama lewat
/// [FinanceRepository.commit].
class CloudChanges {
  CloudChanges._(this._user, this._batch);

  final DocumentReference<Map<String, dynamic>> _user;
  final WriteBatch _batch;

  DocumentReference<Map<String, dynamic>> _doc(String collection, String id) =>
      _user.collection(collection).doc(id);

  void _save(String collection, String id, Map<String, dynamic> data) =>
      _batch.set(_doc(collection, id), data, SetOptions(merge: true));

  void saveWallet(WalletModel wallet) =>
      _save('wallets', wallet.id, wallet.toFirestore());

  void removeWallet(String id) => _batch.delete(_doc('wallets', id));

  /// Mengubah sebagian isi dompet saja, supaya HP yang datanya belum terbaru
  /// tidak ikut menimpa saldo.
  void updateWallet(String id, Map<String, Object> fields) => _batch.update(
    _doc('wallets', id),
    {...fields, 'updatedAt': FieldValue.serverTimestamp()},
  );

  /// Saldo digeser di server, bukan ditimpa. Dua HP yang mencatat bersamaan
  /// jadi sama-sama terhitung.
  void shiftBalance(String walletId, double delta) =>
      updateWallet(walletId, {'balance': FieldValue.increment(delta)});

  void saveTransaction(TransactionModel tx) =>
      _batch.set(_doc('transactions', tx.id), tx.toFirestore());

  void removeTransaction(String id) => _batch.delete(_doc('transactions', id));

  void saveSavingsGoal(SavingsGoalModel goal) =>
      _save('savings_goals', goal.id, goal.toFirestore());

  void addContribution(SavingsContribution contribution) {
    _batch.update(_doc('savings_goals', contribution.goalId), {
      'currentAmount': FieldValue.increment(contribution.amount),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    saveContribution(contribution);
  }

  /// Hanya riwayatnya, tanpa menambah jumlah yang terkumpul.
  void saveContribution(SavingsContribution contribution) => _batch.set(
    _doc(
      'savings_goals',
      contribution.goalId,
    ).collection('contributions').doc(contribution.id),
    contribution.toFirestore(),
  );

  /// Menarik kembali satu setoran. [taken] bisa lebih kecil dari setorannya
  /// kalau jumlah terkumpulnya pernah diubah sendiri.
  void removeContribution(SavingsContribution contribution, double taken) {
    final goal = _doc('savings_goals', contribution.goalId);
    _batch
      ..update(goal, {
        'currentAmount': FieldValue.increment(-taken),
        'updatedAt': FieldValue.serverTimestamp(),
      })
      ..delete(goal.collection('contributions').doc(contribution.id));
  }

  /// Firestore tidak ikut menghapus isi di bawah sebuah dokumen, jadi riwayat
  /// setorannya dihapus satu per satu.
  void removeSavingsGoal(SavingsGoalModel goal) {
    final doc = _doc('savings_goals', goal.id);
    for (final contribution in goal.contributions) {
      _batch.delete(doc.collection('contributions').doc(contribution.id));
    }
    _batch.delete(doc);
  }

  void removeSavingsGoalDocOnly(String goalId) {
    _batch.delete(_doc('savings_goals', goalId));
  }

  void saveBudget(BudgetModel budget) =>
      _save('budgets', budget.id, budget.toFirestore());

  void removeBudget(String id) => _batch.delete(_doc('budgets', id));

  void saveBillDebt(BillDebtModel item) =>
      _save('bills_debts', item.id, item.toFirestore());

  void removeBillDebt(String id) => _batch.delete(_doc('bills_debts', id));

  void saveEntrustedFund(EntrustedFundModel fund) =>
      _save('entrusted_funds', fund.id, fund.toFirestore());

  void removeEntrustedFund(String id) =>
      _batch.delete(_doc('entrusted_funds', id));

  void savePlannedPurchase(PlannedPurchaseModel item) =>
      _save('planned_purchases', item.id, item.toFirestore());

  void removePlannedPurchase(String id) =>
      _batch.delete(_doc('planned_purchases', id));
}
