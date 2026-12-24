import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'bill_debt_model.dart';
import 'budget_model.dart';
import 'demo_seed_data.dart';
import 'entrusted_fund_model.dart';
import 'planned_purchase_model.dart';
import 'savings_goal_model.dart';
import 'transaction_model.dart';
import 'wallet_model.dart';

class FinanceRepository {
  FinanceRepository({
    this._firestore,
    this._auth,
  });

  static const _legacyLocalKey = 'sakuflow_local_snapshot_v2';
  static const _guestLocalKey = 'rupopi_local_snapshot_guest_v3';

  final FirebaseFirestore? _firestore;
  final FirebaseAuth? _auth;

  String? get _activeUserId => _auth?.currentUser?.uid;

  /// Per-UID isolated local cache key so multiple SaaS accounts on one device
  /// never read or overwrite each other's offline snapshot.
  String get _scopedLocalKey => _activeUserId != null
      ? 'rupopi_local_snapshot_uid_${_activeUserId!}'
      : _guestLocalKey;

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

  Future<FinanceSnapshot> loadSnapshot() async {
    if (isCloudSyncActive) {
      try {
        var cloud = await _fetchFromFirestore(_activeUserId!);
        if (cloud.wallets.isEmpty) {
          final starterWallets = _buildStarterCloudWallets();
          final batch = _firestore!.batch();
          for (final w in starterWallets) {
            batch.set(_walletsCol(_activeUserId!).doc(w.id), w.toFirestore());
          }
          await batch.commit();
          cloud = FinanceSnapshot(
            wallets: starterWallets,
            transactions: cloud.transactions,
            savingsGoals: cloud.savingsGoals,
            budgets: cloud.budgets,
            billsDebts: cloud.billsDebts,
            entrustedFunds: cloud.entrustedFunds,
            plannedPurchases: cloud.plannedPurchases,
          );
        }
        await saveLocalSnapshot(cloud);
        return cloud;
      } catch (_) {
        // Fallback to local cache when offline or permissions pending
      }
    }

    final local = await _loadLocalSnapshot();
    if (local != null) return local;

    final seeded = DemoSeedData.createInitialSnapshot();
    await saveLocalSnapshot(seeded);
    return seeded;
  }

  List<WalletModel> _buildStarterCloudWallets() {
    return const [
      WalletModel(
        id: 'starter-bank',
        name: 'Rekening Utama',
        type: WalletType.bank,
        accountSuffix: '0001',
        balance: 0,
        theme: WalletCardTheme.yellow,
        sortOrder: 0,
      ),
      WalletModel(
        id: 'starter-ewallet',
        name: 'E-Wallet',
        type: WalletType.ewallet,
        accountSuffix: '0002',
        balance: 0,
        theme: WalletCardTheme.mint,
        sortOrder: 1,
      ),
      WalletModel(
        id: 'starter-cash',
        name: 'Dompet Tunai',
        type: WalletType.cash,
        accountSuffix: 'CASH',
        balance: 0,
        theme: WalletCardTheme.blue,
        sortOrder: 2,
      ),
    ];
  }

  Future<FinanceSnapshot?> _loadLocalSnapshot() async {
    final prefs = await SharedPreferences.getInstance();
    var raw = prefs.getString(_scopedLocalKey);
    // One-time migration for guest mode from legacy local key
    if ((raw == null || raw.isEmpty) && _activeUserId == null) {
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
    final prefs = await SharedPreferences.getInstance();
    if (uid != null) {
      await prefs.remove('rupopi_local_snapshot_uid_$uid');
    }
    if (!isCloudSyncActive || uid == null) return;

    Future<void> deleteCollection(
      CollectionReference<Map<String, dynamic>> col,
    ) async {
      final snap = await col.get();
      if (snap.docs.isEmpty) return;
      for (var i = 0; i < snap.docs.length; i += 400) {
        final batch = _firestore!.batch();
        final end = (i + 400).clamp(0, snap.docs.length);
        for (var j = i; j < end; j++) {
          batch.delete(snap.docs[j].reference);
        }
        await batch.commit();
      }
    }

    // Delete nested contributions under each savings goal first
    final goalsSnap = await _savingsGoalsCol(uid).get();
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
    await _userDoc(uid).delete();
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

    final wallets = results[0].docs.map(WalletModel.fromFirestore).toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

    final transactions =
        results[1].docs.map(TransactionModel.fromFirestore).toList()
          ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));

    final goalDocs = results[2].docs;
    final goals = <SavingsGoalModel>[];
    for (final doc in goalDocs) {
      final contribSnap = await doc.reference.collection('contributions').get();
      final contribs = contribSnap.docs
          .map(SavingsContribution.fromFirestore)
          .toList()
        ..sort((a, b) => b.contributedAt.compareTo(a.contributedAt));
      goals.add(SavingsGoalModel.fromFirestore(doc, contributions: contribs));
    }

    final budgets = results[3].docs.map(BudgetModel.fromFirestore).toList();
    final billsDebts = results[4].docs.map(BillDebtModel.fromFirestore).toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
    final entrustedFunds =
        results[5].docs.map(EntrustedFundModel.fromFirestore).toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final plannedPurchases =
        results[6].docs.map(PlannedPurchaseModel.fromFirestore).toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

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

  /// Seeds initial starter wallets for a brand-new Firebase cloud user if empty.
  Future<void> seedInitialCloudWalletsIfEmpty(FinanceSnapshot fallback) async {
    if (!isCloudSyncActive) return;
    final uid = _activeUserId!;
    final existing = await _walletsCol(uid).limit(1).get();
    if (existing.docs.isNotEmpty) return;

    final batch = _firestore!.batch();
    for (final w in fallback.wallets) {
      batch.set(_walletsCol(uid).doc(w.id), w.toFirestore());
    }
    await batch.commit();
  }

  Future<void> upsertWallet(WalletModel wallet) async {
    if (!isCloudSyncActive) return;
    await _walletsCol(_activeUserId!)
        .doc(wallet.id)
        .set(wallet.toFirestore(), SetOptions(merge: true));
  }

  Future<void> deleteWallet(String walletId) async {
    if (!isCloudSyncActive) return;
    await _walletsCol(_activeUserId!).doc(walletId).delete();
  }

  Future<void> insertTransaction(TransactionModel tx) async {
    if (!isCloudSyncActive) return;
    await _transactionsCol(_activeUserId!)
        .doc(tx.id)
        .set(tx.toFirestore(), SetOptions(merge: true));
  }

  Future<void> deleteTransaction(String txId) async {
    if (!isCloudSyncActive) return;
    await _transactionsCol(_activeUserId!).doc(txId).delete();
  }

  Future<void> upsertSavingsGoal(SavingsGoalModel goal) async {
    if (!isCloudSyncActive) return;
    await _savingsGoalsCol(_activeUserId!)
        .doc(goal.id)
        .set(goal.toFirestore(), SetOptions(merge: true));
  }

  Future<void> insertSavingsContribution(SavingsContribution contribution) async {
    if (!isCloudSyncActive) return;
    await _savingsGoalsCol(_activeUserId!)
        .doc(contribution.goalId)
        .collection('contributions')
        .doc(contribution.id)
        .set(contribution.toFirestore());
  }

  Future<void> deleteSavingsGoal(String goalId) async {
    if (!isCloudSyncActive) return;
    await _savingsGoalsCol(_activeUserId!).doc(goalId).delete();
  }

  Future<void> upsertBudget(BudgetModel budget) async {
    if (!isCloudSyncActive) return;
    await _budgetsCol(_activeUserId!)
        .doc(budget.id)
        .set(budget.toFirestore(), SetOptions(merge: true));
  }

  Future<void> deleteBudget(String budgetId) async {
    if (!isCloudSyncActive) return;
    await _budgetsCol(_activeUserId!).doc(budgetId).delete();
  }

  Future<void> upsertBillDebt(BillDebtModel item) async {
    if (!isCloudSyncActive) return;
    await _billsDebtsCol(_activeUserId!)
        .doc(item.id)
        .set(item.toFirestore(), SetOptions(merge: true));
  }

  Future<void> deleteBillDebt(String id) async {
    if (!isCloudSyncActive) return;
    await _billsDebtsCol(_activeUserId!).doc(id).delete();
  }

  Future<void> upsertEntrustedFund(EntrustedFundModel fund) async {
    if (!isCloudSyncActive) return;
    await _entrustedFundsCol(_activeUserId!)
        .doc(fund.id)
        .set(fund.toFirestore(), SetOptions(merge: true));
  }

  Future<void> deleteEntrustedFund(String id) async {
    if (!isCloudSyncActive) return;
    await _entrustedFundsCol(_activeUserId!).doc(id).delete();
  }

  Future<void> upsertPlannedPurchase(PlannedPurchaseModel item) async {
    if (!isCloudSyncActive) return;
    await _plannedPurchasesCol(_activeUserId!)
        .doc(item.id)
        .set(item.toFirestore(), SetOptions(merge: true));
  }

  Future<void> deletePlannedPurchase(String id) async {
    if (!isCloudSyncActive) return;
    await _plannedPurchasesCol(_activeUserId!).doc(id).delete();
  }
}
