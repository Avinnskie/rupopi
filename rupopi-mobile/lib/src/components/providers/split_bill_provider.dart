import 'package:flutter/foundation.dart';

import '../../data/split_bill_model.dart';
import '../../data/split_bill_repository.dart';
import 'package:sakuflow/src/lib/firebase_config.dart';
import 'package:sakuflow/src/lib/product_analytics.dart';
import 'package:sakuflow/src/lib/split_bill_engine.dart';

/// State environment untuk fitur Split Bill (siap dihubungkan ke UI kalkulator,
/// hasil AI Scan Struk, dan Dompet Bersama).
class SplitBillProvider extends ChangeNotifier {
  SplitBillProvider({SplitBillRepository? repository})
    : _repository =
          repository ??
          SplitBillRepository(
            firestore: FirebaseBootstrap.firestoreOrNull,
            auth: FirebaseBootstrap.authOrNull,
          ) {
    _repository.onPendingWriteCountChanged = _handlePendingChanged;
  }

  final SplitBillRepository _repository;
  bool _isDisposed = false;

  List<SplitBillModel> _bills = const [];
  bool _isLoading = false;
  int _pendingWriteCount = 0;

  List<SplitBillModel> get bills => List.unmodifiable(_bills);
  bool get isLoading => _isLoading;
  int get pendingWriteCount => _pendingWriteCount;

  List<SplitBillModel> get openBills => _bills
      .where((b) => b.status == SplitBillStatus.open && !b.isFullySettled)
      .toList(growable: false);

  List<SplitBillModel> get settledBills => _bills
      .where((b) => b.status == SplitBillStatus.settled || b.isFullySettled)
      .toList(growable: false);

  /// Total tagihan patungan yang belum dikembalikan teman pada tagihan terbuka.
  double totalReceivableFor(String participantId) {
    var total = 0.0;
    for (final bill in openBills) {
      final breakdown = SplitBillEngine.calculate(bill);
      for (final transfer in breakdown.transfers) {
        if (transfer.toParticipantId == participantId) {
          total += transfer.amount;
        }
      }
    }
    return total;
  }

  void _handlePendingChanged(int count) {
    if (_isDisposed) return;
    _pendingWriteCount = count;
    notifyListeners();
  }

  Future<void> initialize({bool offlineOnly = false}) async {
    _isLoading = true;
    notifyListeners();
    try {
      _bills = await _repository.loadAll(offlineOnly: offlineOnly);
    } finally {
      _isLoading = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  Future<SplitBillModel> saveBill(SplitBillModel bill) async {
    final normalized = bill.copyWith(
      status: bill.isFullySettled && bill.status == SplitBillStatus.open
          ? SplitBillStatus.settled
          : bill.status,
      updatedAt: DateTime.now(),
    );
    final isNew = !_bills.any((b) => b.id == normalized.id);
    final before = _bills;
    _bills = [
      normalized,
      for (final item in _bills)
        if (item.id != normalized.id) item,
    ]..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
    notifyListeners();
    try {
      await _repository.saveLocalCache(_bills);
      await _repository.saveBill(normalized);
      if (isNew) {
        ProductAnalytics.instance.log(ProductEvent.splitBillCreated());
      }
      return normalized;
    } catch (_) {
      _bills = before;
      await _repository.saveLocalCache(before);
      if (!_isDisposed) notifyListeners();
      rethrow;
    }
  }

  Future<SplitBillModel?> markParticipantSettled(
    String billId,
    String participantId, {
    required bool isSettled,
  }) async {
    final idx = _bills.indexWhere((b) => b.id == billId);
    if (idx == -1) return null;
    final current = _bills[idx];
    final now = DateTime.now();
    final updatedParticipants = [
      for (final p in current.participants)
        p.id == participantId
            ? p.copyWith(
                isSettled: isSettled,
                settledAt: isSettled ? now : null,
                clearSettledAt: !isSettled,
              )
            : p,
    ];
    final allSettled = updatedParticipants.every(
      (p) => p.isPayer || p.isSettled,
    );
    final next = current.copyWith(
      participants: updatedParticipants,
      status: allSettled ? SplitBillStatus.settled : SplitBillStatus.open,
      updatedAt: now,
    );
    return saveBill(next);
  }

  Future<void> deleteBill(String billId) async {
    final before = _bills;
    _bills = _bills.where((b) => b.id != billId).toList();
    notifyListeners();
    try {
      await _repository.saveLocalCache(_bills);
      await _repository.deleteBill(billId);
    } catch (_) {
      _bills = before;
      await _repository.saveLocalCache(before);
      if (!_isDisposed) notifyListeners();
      rethrow;
    }
  }

  void clearSessionState() {
    _bills = const [];
    _pendingWriteCount = 0;
    _isLoading = false;
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
