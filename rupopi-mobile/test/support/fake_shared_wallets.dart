import 'dart:async';

import 'package:sakuflow/src/data/shared_wallet_model.dart';
import 'package:sakuflow/src/data/shared_wallet_store.dart';
import 'package:sakuflow/src/data/transaction_model.dart';
import 'package:sakuflow/src/data/wallet_model.dart';

/// Server tiruan yang dipakai beberapa HP sekaligus.
class FakeSharedServer {
  final Map<String, SharedWalletModel> wallets = {};
  final Map<String, List<SharedEntry>> entries = {};
  final Map<String, SharedInvite> invites = {};
  final _changes = StreamController<void>.broadcast(sync: true);
  int _codes = 0;

  /// Kalau diisi, semua permintaan gagal dengan pesan ini.
  String? outage;

  /// Aturan dompet bersama belum dipasang di server.
  bool isUnknown = false;

  void changed() => _changes.add(null);

  Stream<T> watch<T>(T Function() read) async* {
    yield read();
    yield* _changes.stream.map((_) => read());
  }

  void check() {
    if (outage != null) throw SharedWalletFailure(outage!);
  }
}

/// Satu HP yang masuk sebagai [uid].
class FakePhone implements SharedWalletStore {
  FakePhone(this.server, this.uid);

  final FakeSharedServer server;
  final String? uid;

  SharedWalletModel _wallet(String id) {
    server.check();
    final wallet = server.wallets[id];
    if (wallet == null || !wallet.memberIds.contains(uid)) {
      throw const SharedWalletFailure('Tidak punya akses.');
    }
    return wallet;
  }

  @override
  Stream<String?> watchAccount() => Stream.value(uid);

  @override
  Stream<List<SharedWalletModel>> watchWallets(String uid) => server.isUnknown
      ? Stream.error(const SharedWalletFailure('permission-denied'))
      : server.watch(
          () => [
            for (final w in server.wallets.values)
              if (w.memberIds.contains(uid)) w,
          ],
        );

  @override
  Stream<List<SharedEntry>> watchEntries(String walletId, DateTime since) =>
      server.watch(
        () => [
          for (final e in server.entries[walletId] ?? const <SharedEntry>[])
            if (!e.transaction.occurredAt.isBefore(since)) e,
        ],
      );

  @override
  Future<SharedWalletModel?> fetchWallet(String walletId) async {
    server.check();
    final wallet = server.wallets[walletId];
    if (wallet == null || (uid != null && !wallet.memberIds.contains(uid))) {
      return null;
    }
    return wallet;
  }

  @override
  Future<void> createWallet(SharedWalletModel wallet) async {
    server.check();
    server.wallets[wallet.id] = wallet;
    server.changed();
  }

  @override
  Future<void> updateWallet(
    String walletId, {
    required String name,
    required WalletCardTheme theme,
  }) async {
    server.wallets[walletId] = _wallet(
      walletId,
    ).copyWith(name: name, theme: theme);
    server.changed();
  }

  void _shift(String walletId, double delta) {
    final wallet = server.wallets[walletId]!;
    server.wallets[walletId] = wallet.copyWith(balance: wallet.balance + delta);
    server.changed();
  }

  @override
  Future<void> addEntry(String walletId, SharedEntry entry) async {
    _wallet(walletId);
    (server.entries[walletId] ??= []).add(entry);
    _shift(walletId, entry.balanceDelta);
  }

  @override
  Future<void> removeEntry(String walletId, SharedEntry entry) async {
    _wallet(walletId);
    server.entries[walletId]!.removeWhere(
      (e) => e.transaction.id == entry.transaction.id,
    );
    _shift(walletId, -entry.balanceDelta);
  }

  @override
  Future<SharedInvite> createInvite(
    SharedWalletModel wallet,
    String uid,
  ) async {
    server.check();
    final code = 'K7QM2XH${SharedInviteCode.alphabet[server._codes++]}';
    return server.invites[code] = SharedInvite(
      code: code,
      walletId: wallet.id,
      walletName: wallet.name,
      ownerName: wallet.member(uid).name,
      expiresAt: DateTime.now().add(SharedInvite.lifetime),
    );
  }

  @override
  Future<SharedInvite?> findInvite(String code) async {
    server.check();
    return server.invites[code];
  }

  @override
  Future<void> join(SharedInvite invite, SharedMember me) async {
    server.check();
    if (server.invites.remove(invite.code) == null) {
      throw const SharedWalletFailure('Kode ini sudah dipakai.');
    }
    final wallet = server.wallets[invite.walletId]!;
    server.wallets[wallet.id] = wallet.copyWith(
      memberIds: [...wallet.memberIds, me.id],
      members: {...wallet.members, me.id: me},
    );
    server.changed();
  }

  @override
  Future<void> leave(
    SharedWalletModel wallet,
    String uid, {
    bool forgetName = false,
  }) async {
    final rest = [...wallet.memberIds]..remove(uid);
    server.wallets[wallet.id] = _wallet(wallet.id).copyWith(
      memberIds: rest,
      ownerId: wallet.ownerId == uid ? rest.first : wallet.ownerId,
      members: {
        ...wallet.members,
        uid: SharedMember(
          id: uid,
          name: forgetName ? 'Akun dihapus' : wallet.member(uid).name,
          hasLeft: true,
        ),
      },
    );
    server.changed();
  }

  @override
  Future<void> removeMember(SharedWalletModel wallet, String memberId) =>
      leave(wallet, memberId);

  @override
  Future<void> deleteWallet(SharedWalletModel wallet) async {
    _wallet(wallet.id);
    server.wallets.remove(wallet.id);
    server.entries.remove(wallet.id);
    server.changed();
  }

  @override
  Future<void> updateMe(String walletId, SharedMember me) async {
    final wallet = _wallet(walletId);
    server.wallets[walletId] = wallet.copyWith(
      members: {...wallet.members, me.id: me},
    );
    server.changed();
  }
}

TransactionModel sharedTx(
  String id, {
  double amount = 10000,
  double discount = 0,
  String category = 'groceries',
  TransactionType type = TransactionType.expense,
  String title = 'Belanja',
  DateTime? at,
}) => TransactionModel(
  id: id,
  walletId: 'home',
  title: title,
  categoryId: category,
  type: type,
  amount: amount,
  discountAmount: discount,
  occurredAt: at ?? DateTime.now(),
);
