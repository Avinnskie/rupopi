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
import 'transaction_model.dart';
import 'wallet_model.dart';
import 'wallet_setup_draft.dart';

class FinanceRepository {
  FinanceRepository({
    this._firestore,
    this._auth,
  });

  static const _legacyLocalKey = 'sakuflow_local_snapshot_v2';
  static const _guestLocalKey = 'rupopi_local_snapshot_guest_v3';
  static const _starterPrefix = 'starter-';

  final FirebaseFirestore? _firestore;
  final FirebaseAuth? _auth;

  String? get _activeUserId => _auth?.currentUser?.uid;

  /// Per-UID isolated local cache key so multiple SaaS accounts on one device
  /// never read or overwrite each other's offline snapshot.
  String get _scopedLocalKey => _activeUserId != null
      ? localKeyOf(_activeUserId!)
      : _guestLocalKey;

  static String localKeyOf(String uid) => 'rupopi_local_snapshot_uid_$uid';

  bool get isCloudSyncActive => _firestore != null && _activeUserId != null;

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _firestore!.collection('users').doc(uid);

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

  /// Tanpa [withStarters], akun yang masih kosong dibiarkan kosong. Dipakai
  /// selama onboarding, karena dompetnya sedang dipilih sendiri.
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
    try {
      final (snapshot: cloud, isFromCache: isFromCache) =
          await _fetchFromFirestore(uid);
      if (cloud.wallets.isNotEmpty) {
        if (isFromCache) staleReason = SaveFailure.offline;
        await saveLocalSnapshot(cloud);
        return cloud;
      }
      // Kosong menurut HP belum tentu kosong di server. Dompet awal hanya
      // dibuat kalau server yang bilang kosong, supaya saldo lama tidak
      // tertimpa nol.
      if (isFromCache) throw SaveFailure.offline;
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
      await saveLocalSnapshot(started);
      return started;
    } catch (error) {
      staleReason = _readable(error);
      final local = await _loadLocalSnapshot();
      if (local != null) return local;
      throw staleReason!;
    }
  }

  static SaveFailure _readable(Object error) {
    if (error is SaveFailure) return error;
    if (isOfflineError(error)) return SaveFailure.offline;
    return const SaveFailure('Server belum bisa dihubungi. Coba lagi sebentar.');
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
      id: '$_starterPrefix$id',
      name: name,
      type: type,
      accountSuffix: WalletModel.noSuffix,
      balance: 0,
      isBalanceKnown: false,
      theme: theme,
      sortOrder: order,
    );

    return [
      starter('bank', 'Rekening Utama', WalletType.bank, WalletCardTheme.yellow, 0),
      starter('ewallet', 'E-Wallet', WalletType.ewallet, WalletCardTheme.mint, 1),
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
  /// Setiap kiriman ditunggu sampai diterima server. Catatan tamunya baru
  /// dihapus dari HP setelah semuanya sampai.
  Future<void> moveGuestNotes(
    GuestNotes notes, {
    required FinanceSnapshot into,
  }) async {
    final moved = notes.forAccount(_activeUserId!);
    bool isNew(String id, Iterable<String> existing) => !existing.contains(id);

    // Budget dari bulan lama masih diteruskan ke bulan ini, jadi kategori yang
    // sudah punya budget di akun dilewati, bulan berapa pun itu.
    final movedBudgetIds = {for (final b in moved.budgets) b.id};
    final budgetedCategories = {
      for (final b in into.budgets)
        if (!movedBudgetIds.contains(b.id)) b.categoryId,
    };

    final steps = <void Function(CloudChanges)>[
      for (final t in moved.transactions)
        if (isNew(t.id, into.transactions.map((e) => e.id)))
          (cloud) => cloud.saveTransaction(t),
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
    for (var i = 0; i < steps.length; i += 200) {
      await _commitConfirmed((cloud) {
        for (final step in steps.skip(i).take(200)) {
          step(cloud);
        }
      });
    }

    for (final goal in moved.savingsGoals) {
      if (!isNew(goal.id, into.savingsGoals.map((e) => e.id))) continue;
      await _commitConfirmed((cloud) {
        cloud.saveSavingsGoal(goal);
        goal.contributions.take(400).forEach(cloud.saveContribution);
      });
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
        // Dompet awal yang masih kosong tidak dibutuhkan lagi.
        for (final w in into.wallets) {
          if (w.id.startsWith(_starterPrefix) &&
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
    // One-time migration for guest mode from legacy local key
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
      final transactions = (decoded['transactions'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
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
    final prefs = await SharedPreferences.getInstance();
    final payload = {
      'wallets': snapshot.wallets.map((w) => w.toMap()).toList(),
      'transactions': snapshot.transactions.map((t) => t.toMap()).toList(),
      'savings_goals': snapshot.savingsGoals
          .map((g) => g.toMap(includeContributions: true))
          .toList(),
      'budgets': snapshot.budgets.map((b) => b.toMap()).toList(),
      'bills_debts': snapshot.billsDebts.map((b) => b.toMap()).toList(),
      'entrusted_funds':
          snapshot.entrustedFunds.map((e) => e.toMap()).toList(),
      'planned_purchases':
          snapshot.plannedPurchases.map((p) => p.toMap()).toList(),
    };
    await prefs.setString(_scopedLocalKey, jsonEncode(payload));
  }

  Future<void> resetLocalDemo() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_scopedLocalKey);
    if (_activeUserId == null) {
      await prefs.remove(_legacyLocalKey);
    }
  }

  /// Purges every Firestore document & subcollection owned by the signed-in
  /// user along with their local offline cache (used for permanent account
  /// deletion required by App Store & Google Play policies).
  Future<void> deleteAllCloudDataForCurrentUser() async {
    final uid = _activeUserId;
    if (!isCloudSyncActive || uid == null) return;

    // Daftarnya diambil dari server, bukan dari cache HP, supaya tidak ada
    // yang terlewat. Kalau sinyal putus di tengah jalan, akunnya masih ada dan
    // penghapusan bisa diulang.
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

    // Delete nested contributions under each savings goal first
    final goalsSnap =
        await _savingsGoalsCol(uid).get(fromServer).timeout(patience);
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
        debugPrint('Dokumen ${doc.id} dilewati: ${error.runtimeType}');
      }
    }
    return items;
  }

  Future<({FinanceSnapshot snapshot, bool isFromCache})> _fetchFromFirestore(
    String uid,
  ) async {
    final results = await Future.wait<QuerySnapshot<Map<String, dynamic>>>([
      _walletsCol(uid).get(),
      _transactionsCol(uid).get(),
      _savingsGoalsCol(uid).get(),
      _budgetsCol(uid).get(),
      _billsDebtsCol(uid).get(),
      _entrustedFundsCol(uid).get(),
      _plannedPurchasesCol(uid).get(),
    ]);

    final wallets = _readAll(results[0], WalletModel.fromFirestore)
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

    final transactions = _readAll(results[1], TransactionModel.fromFirestore)
      ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));

    final contributions = await Future.wait([
      for (final doc in results[2].docs)
        doc.reference.collection('contributions').get(),
    ]);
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
    final entrustedFunds = _readAll(results[5], EntrustedFundModel.fromFirestore)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final plannedPurchases =
        _readAll(results[6], PlannedPurchaseModel.fromFirestore)
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return (
      snapshot: FinanceSnapshot(
        wallets: wallets,
        transactions: transactions,
        savingsGoals: goals,
        budgets: budgets,
        billsDebts: billsDebts,
        entrustedFunds: entrustedFunds,
        plannedPurchases: plannedPurchases,
      ),
      isFromCache: results.any((snap) => snap.metadata.isFromCache),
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
  void updateWallet(String id, Map<String, Object> fields) =>
      _batch.update(_doc('wallets', id), {
        ...fields,
        'updatedAt': FieldValue.serverTimestamp(),
      });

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
