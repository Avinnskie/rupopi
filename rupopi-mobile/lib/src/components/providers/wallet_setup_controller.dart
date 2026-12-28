import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sakuflow/src/lib/product_analytics.dart';

import '../../data/wallet_model.dart';
import '../../data/wallet_preset.dart';
import '../../data/wallet_setup_draft.dart';

/// Isi pengaturan beberapa dompet, dipakai saat onboarding dan saat menambah
/// dompet dari tab Dompet. Setiap perubahan langsung disimpan di HP.
class WalletSetupController extends ChangeNotifier {
  WalletSetupController._(
    this._store,
    this.source,
    this._takenNames,
    this._draft,
  );

  /// Melanjutkan yang belum selesai, atau memulai dari awal.
  static Future<WalletSetupController> resume(
    WalletSetupStore store, {
    required WalletSetupSource source,
    Iterable<String> takenNames = const [],
  }) async {
    final saved = await store.load();
    if (saved == null) {
      ProductAnalytics.instance.log(ProductEvent.walletSetupStarted(source));
    }
    return WalletSetupController._(
      store,
      source,
      takenNames.toList(),
      saved ?? WalletSetupDraft(startedAt: DateTime.now()),
    );
  }

  final WalletSetupStore _store;
  final WalletSetupSource source;

  /// Nama dompet yang sudah ada di akun.
  final List<String> _takenNames;

  WalletSetupDraft _draft;
  WalletSetupDraft get draft => _draft;

  /// Pilihan yang baru dibatalkan. Kalau dipilih lagi, saldonya yang sudah
  /// diketik ikut kembali.
  final Map<WalletPreset, List<WalletDraft>> _removed = {};

  Future<void> _writes = Future.value();

  void _change(WalletSetupDraft next) {
    if (identical(next, _draft)) return;
    _draft = next;
    notifyListeners();
    _writes = _writes.then((_) => _store.save(next));
  }

  /// False kalau jumlahnya sudah mentok.
  bool add(WalletPreset preset, {String? name}) {
    if (_draft.isFull) return false;
    final restored = name == null && (_removed[preset]?.isNotEmpty ?? false)
        ? _removed[preset]!.removeLast()
        : null;
    _change(
      _draft.add(
        restored ??
            WalletDraft.create(
              preset,
              name: name ?? _draft.nameFor(preset, taken: _takenNames),
            ),
      ),
    );
    return true;
  }

  void remove(WalletDraft wallet) {
    if (!wallet.preset.needsName) {
      _removed.putIfAbsent(wallet.preset, () => []).add(wallet);
    }
    _change(_draft.remove(wallet.id));
  }

  void rename(WalletDraft wallet, String name) =>
      _change(_draft.replace(wallet.rename(name)));

  /// Null berarti belum diisi.
  void setBalance(String id, double? balance) {
    final wallet = _draft.wallets.where((w) => w.id == id).firstOrNull;
    if (wallet == null || wallet.balance == balance) return;
    _change(_draft.replace(wallet.withBalance(balance)));
  }

  void goTo(WalletSetupStep step) => _change(_draft.copyWith(step: step.index));

  void setPayday(int day) => _change(_draft.copyWith(payday: day));

  void toggleGoal(String id) {
    final goals = {..._draft.goals};
    if (!goals.remove(id)) goals.add(id);
    _change(_draft.copyWith(goals: goals));
  }

  void markWalletsSaved() => _change(_draft.copyWith(areWalletsSaved: true));

  List<WalletModel> get wallets => [
    for (final w in _draft.wallets) w.toWallet(),
  ];

  /// Dipanggil setelah semuanya tersimpan. Aman walau halamannya sudah tutup.
  Future<void> finish() async {
    ProductAnalytics.instance.log(
      ProductEvent.walletSetupCompleted(
        source: source,
        walletCount: _draft.wallets.length,
        filledCount: _draft.filled.length,
        elapsed: DateTime.now().difference(_draft.startedAt),
      ),
    );
    await _writes;
    await _store.clear();
  }

  /// Membuang isian yang belum disimpan.
  Future<void> discard() async {
    await _writes;
    await _store.clear();
  }
}
