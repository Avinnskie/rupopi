import 'package:uuid/uuid.dart';

import 'demo_seed_data.dart';
import 'payment_link.dart';
import 'savings_goal_model.dart';
import 'transaction_model.dart';
import 'wallet_model.dart';

/// Catatan yang dibuat sendiri di mode tamu, tanpa contoh bawaan Rupopi.
class GuestNotes {
  const GuestNotes._(this.content);

  final FinanceSnapshot content;

  /// Memilah [guest]. Null kalau isinya hanya contoh bawaan.
  static GuestNotes? pick(FinanceSnapshot guest) {
    final demo = DemoSeedData.createInitialSnapshot();
    final demoTransactions = {for (final t in demo.transactions) t.id: t};
    final demoGoals = {for (final g in demo.savingsGoals) g.id: g};
    final demoBudgets = {for (final b in demo.budgets) b.id: b};
    final demoWallets = {for (final w in demo.wallets) w.id: w};
    final demoBills = {for (final b in demo.billsDebts) b.id};
    final demoFunds = {for (final f in demo.entrustedFunds) f.id};
    final demoPlans = {for (final p in demo.plannedPurchases) p.id};
    final demoDeposits = {
      for (final g in demo.savingsGoals)
        for (final c in g.contributions) c.id,
    };

    final transactions = [
      for (final t in guest.transactions)
        if (!demoTransactions.containsKey(t.id)) t,
    ];
    final goals = [
      for (final g in guest.savingsGoals)
        // Contoh target yang judul atau nominalnya sudah diganti berarti sudah
        // dijadikan milik sendiri.
        if (demoGoals[g.id]?.title != g.title ||
            demoGoals[g.id]?.targetAmount != g.targetAmount)
          g.copyWith(
            contributions: [
              for (final c in g.contributions)
                if (!demoDeposits.contains(c.id)) c,
            ],
          ),
    ];
    final budgets = [
      for (final b in guest.budgets)
        if (demoBudgets[b.id]?.limitAmount != b.limitAmount) b,
    ];
    final bills = [
      for (final b in guest.billsDebts)
        if (!demoBills.contains(b.id)) b,
    ];
    final funds = [
      for (final f in guest.entrustedFunds)
        if (!demoFunds.contains(f.id)) f,
    ];
    final plans = [
      for (final p in guest.plannedPurchases)
        if (!demoPlans.contains(p.id)) p,
    ];

    final used = {
      for (final t in transactions) ...[t.walletId, ?t.destinationWalletId],
      for (final f in funds) f.walletId,
      for (final g in goals)
        for (final c in g.contributions) ?c.walletId,
    };
    final wallets = <WalletModel>[];
    for (final wallet in guest.wallets) {
      final example = demoWallets[wallet.id];
      if (example == null) {
        wallets.add(wallet);
        continue;
      }
      // Saldo contoh bukan uang sungguhan. Kalau saldonya tidak pernah diatur
      // sendiri, yang ikut hanya perubahan dari catatan sendiri.
      final ownChange = _changeOf(transactions, wallet.id);
      final deletedExamples = [
        for (final t in demo.transactions)
          if (!guest.transactions.any((g) => g.id == t.id)) t,
      ];
      final untouched =
          example.balance + ownChange - _changeOf(deletedExamples, wallet.id);
      final isAdjusted = (wallet.balance - untouched).abs() > 0.5;
      if (isAdjusted) {
        wallets.add(wallet);
      } else if (used.contains(wallet.id)) {
        wallets.add(wallet.copyWith(balance: ownChange, isBalanceKnown: false));
      }
    }

    final isEmpty = [
      wallets,
      transactions,
      goals,
      budgets,
      bills,
      funds,
      plans,
    ].every((list) => list.isEmpty);
    if (isEmpty) return null;
    return GuestNotes._(
      FinanceSnapshot(
        wallets: wallets,
        transactions: transactions,
        savingsGoals: goals,
        budgets: budgets,
        billsDebts: bills,
        entrustedFunds: funds,
        plannedPurchases: plans,
      ),
    );
  }

  static double _changeOf(List<TransactionModel> list, String walletId) {
    var total = 0.0;
    for (final t in list) {
      if (t.walletId == walletId) {
        total += t.type == TransactionType.income ? t.amount : -t.amount;
      } else if (t.type == TransactionType.transfer &&
          t.destinationWalletId == walletId) {
        total += t.amount;
      }
    }
    return total;
  }

  /// Isi yang sama dengan ID khusus untuk akun [uid].
  ///
  /// ID-nya selalu sama untuk akun yang sama, jadi pemindahan yang terputus
  /// bisa diulang tanpa menggandakan catatan. Dompet contoh juga tidak bentrok
  /// dengan milik orang lain, karena ID aslinya sama di semua HP.
  FinanceSnapshot forAccount(String uid) {
    String rename(String id) => PaymentLink.rename(
      id,
      (part) => const Uuid().v5(Namespace.url.value, 'rupopi/$uid/$part'),
    );

    return FinanceSnapshot(
      wallets: [
        for (final w in content.wallets) w.copyWith(id: rename(w.id)),
      ],
      transactions: [
        for (final t in content.transactions)
          t.copyWith(
            id: rename(t.id),
            walletId: rename(t.walletId),
            destinationWalletId: t.destinationWalletId == null
                ? null
                : rename(t.destinationWalletId!),
          ),
      ],
      savingsGoals: [
        for (final g in content.savingsGoals)
          g.copyWith(
            id: rename(g.id),
            contributions: [
              for (final c in g.contributions)
                SavingsContribution(
                  id: rename(c.id),
                  goalId: rename(g.id),
                  walletId: c.walletId == null ? null : rename(c.walletId!),
                  amount: c.amount,
                  note: c.note,
                  contributedAt: c.contributedAt,
                ),
            ],
          ),
      ],
      budgets: [
        for (final b in content.budgets) b.copyWith(id: rename(b.id)),
      ],
      billsDebts: [
        for (final b in content.billsDebts) b.copyWith(id: rename(b.id)),
      ],
      entrustedFunds: [
        for (final f in content.entrustedFunds)
          f.copyWith(id: rename(f.id), walletId: rename(f.walletId)),
      ],
      plannedPurchases: [
        for (final p in content.plannedPurchases)
          p.copyWith(id: rename(p.id)),
      ],
    );
  }

  /// Misalnya "12 catatan, 2 dompet, dan 1 budget".
  String get summary {
    final parts = [
      for (final (count, name) in [
        (content.transactions.length, 'catatan'),
        (content.wallets.length, 'dompet'),
        (content.savingsGoals.length, 'target tabungan'),
        (content.budgets.length, 'budget'),
        (content.billsDebts.length, 'tagihan'),
        (content.entrustedFunds.length, 'titipan'),
        (content.plannedPurchases.length, 'rencana belanja'),
      ])
        if (count > 0) '$count $name',
    ];
    if (parts.length == 1) return parts.single;
    if (parts.length == 2) return parts.join(' dan ');
    return '${parts.take(parts.length - 1).join(', ')}, dan ${parts.last}';
  }
}
