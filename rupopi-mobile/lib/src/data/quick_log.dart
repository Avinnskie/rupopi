import 'dart:convert';

import '../lib/formatters.dart';
import '../lib/voice_transaction_parser.dart';
import 'payment_link.dart';
import 'transaction_model.dart';
import 'wallet_model.dart';

/// Satu tombol di widget Catat Cepat. Sekali sentuh, isinya langsung tercatat.
class QuickLogItem {
  const QuickLogItem({
    required this.title,
    required this.amount,
    required this.walletId,
    required this.categoryId,
  });

  final String title;
  final int amount;
  final String walletId;
  final String categoryId;

  static const maxItems = 3;
  static const _span = Duration(days: 90);

  /// Batas untuk pengeluaran yang baru sekali dicatat. Yang besar jarang
  /// berulang, dan terlalu berat akibatnya kalau tombolnya tersentuh.
  static const _smallAmount = 100000;

  /// Pengeluaran yang paling sering dicatat dari dompet di [walletIds], dengan
  /// nominal yang paling biasa. [transactions] diurutkan dari yang terbaru.
  ///
  /// Struk, titipan, dan pembayaran tagihan tidak ikut, karena nominalnya
  /// berganti-ganti atau terhubung ke catatan lain.
  static List<QuickLogItem> frequent(
    List<TransactionModel> transactions, {
    required Set<String> walletIds,
    required DateTime now,
  }) {
    final since = now.subtract(_span);
    final groups = <String, List<TransactionModel>>{};
    for (final t in transactions) {
      if (t.type != TransactionType.expense ||
          t.isEntrusted ||
          t.isFromReceipt ||
          t.amount < 1 ||
          t.occurredAt.isBefore(since) ||
          PaymentLink.isPayment(t.id) ||
          !walletIds.contains(t.walletId)) {
        continue;
      }
      final key = '${t.categoryId} ${t.title.trim().toLowerCase()}';
      (groups[key] ??= []).add(t);
    }
    final usable = [
      for (final group in groups.values)
        if (group.length > 1 || group.first.amount <= _smallAmount) group,
    ]..sort((a, b) {
        final byCount = b.length.compareTo(a.length);
        return byCount != 0
            ? byCount
            : b.first.occurredAt.compareTo(a.first.occurredAt);
      });
    return [
      for (final group in usable.take(maxItems))
        QuickLogItem(
          title: group.first.title.trim(),
          amount: _usualAmount(group),
          walletId: group.first.walletId,
          categoryId: group.first.categoryId,
        ),
    ];
  }

  /// Nominal yang paling sering. Kalau seri, yang terbaru.
  static int _usualAmount(List<TransactionModel> group) {
    final counts = <int, int>{};
    for (final t in group) {
      final amount = t.amount.round();
      counts[amount] = (counts[amount] ?? 0) + 1;
    }
    return counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;
  }

  Map<String, Object> toJson() => {
    't': title,
    'a': amount,
    'w': walletId,
    'c': categoryId,
  };
}

/// Yang dicatat dari widget dan menunggu dipindahkan ke catatan. Dari tombolnya
/// selalu pengeluaran, sedangkan dari suara bisa juga pemasukan atau top up.
class QuickLogEntry {
  const QuickLogEntry({
    required this.id,
    required this.title,
    required this.amount,
    required this.walletId,
    required this.categoryId,
    required this.at,
    this.type = TransactionType.expense,
    this.destinationWalletId,
    this.discountAmount = 0,
    this.note,
  });

  final String id;
  final String title;
  final double amount;
  final String walletId;
  final String categoryId;
  final DateTime at;
  final TransactionType type;
  final String? destinationWalletId;
  final double discountAmount;
  final String? note;

  /// Bentuk antreannya. Yang bukan bawaan saja yang ditulis, dan dibaca juga
  /// oleh `QuickLogEntry` di `RupopiQuickLogQueue.kt`.
  Map<String, Object> toJson({required DateTime now}) => {
    'id': id,
    't': title,
    'a': amount.round(),
    'w': walletId,
    'c': categoryId,
    'at': at.millisecondsSinceEpoch,
    'made': now.millisecondsSinceEpoch,
    if (type != TransactionType.expense) 'k': type.name,
    'to': ?destinationWalletId,
    if (discountAmount > 0) 'h': discountAmount.round(),
    'n': ?note,
  };

  static QuickLogEntry? _from(Object? json) => switch (json) {
    final Map<String, Object?> map && {
      'id': final String id,
      't': final String title,
      'a': final num amount,
      'w': final String walletId,
      'c': final String categoryId,
      'at': final int at,
    }
        when id.isNotEmpty && amount > 0 =>
      QuickLogEntry(
        id: id,
        title: title,
        amount: amount.toDouble(),
        walletId: walletId,
        categoryId: categoryId,
        at: DateTime.fromMillisecondsSinceEpoch(at),
        type:
            TransactionType.values.asNameMap()[map['k']] ??
            TransactionType.expense,
        destinationWalletId: _textIn(map['to']),
        discountAmount: switch (map['h']) {
          final num discount => discount.toDouble(),
          _ => 0,
        },
        note: _textIn(map['n']),
      ),
    _ => null,
  };

  static String? _textIn(Object? value) =>
      value is String && value.isNotEmpty ? value : null;

  /// Antrean yang ditulis widget. Isi yang rusak dilewati.
  static List<QuickLogEntry> decodeQueue(String? raw) => [
    for (final json in _listIn(raw)) ?_from(json),
  ];
}

/// Yang dibutuhkan untuk memahami ucapan dari widget tanpa membuka catatan:
/// nama dompet dan nama belanja yang biasa. Saldonya tidak ikut.
class QuickVoiceContext {
  const QuickVoiceContext({this.wallets = const [], this.habits = const []});

  /// Dari isi yang ditulis [QuickLogState.encode].
  factory QuickVoiceContext.decode(String? raw) {
    final json = _decode(raw);
    if (json is! Map<String, Object?>) return const QuickVoiceContext();
    return QuickVoiceContext(
      wallets: [
        for (final wallet in _listOf(json['wallets']))
          if (wallet case {
            'i': final String id,
            'n': final String name,
            't': final String type,
          })
            WalletModel(
              id: id,
              name: name,
              type: WalletTypeX.fromCode(type),
              accountSuffix: WalletModel.noSuffix,
              balance: 0,
              theme: WalletCardTheme.yellow,
              isBalanceKnown: false,
            ),
      ],
      habits: [
        for (final habit in _listOf(json['habits']))
          if (habit case {'t': final String title, 'c': final String category})
            (
              title: title,
              categoryId: category,
              isIncome: habit['in'] == true,
            ),
      ],
    );
  }

  final List<WalletModel> wallets;
  final List<SpokenHabit> habits;

  static const _maxHabits = 60;

  Map<String, Object> toJson() => {
    'wallets': [
      for (final w in wallets) {'i': w.id, 'n': w.name, 't': w.type.code},
    ],
    'habits': [
      for (final h in habits.take(_maxHabits))
        {'t': h.title, 'c': h.categoryId, if (h.isIncome) 'in': true},
    ],
  };
}

/// Yang perlu diketahui widget Catat Cepat supaya bisa mencatat tanpa membuka
/// aplikasi.
///
/// Disimpan di satu kunci, jadi widget tidak pernah membaca total baru dengan
/// tanda [done] yang lama. Antreannya di kunci lain dan hanya ditulis widget.
/// Bentuknya dibaca juga oleh `RupopiQuickLogQueue.kt`.
class QuickLogState {
  const QuickLogState({
    required this.day,
    required this.todayExpense,
    required this.monthExpense,
    required this.monthIncome,
    required this.items,
    required this.done,
    this.voice = const QuickVoiceContext(),
  });

  /// [voice] berisi dompet yang boleh dipakai dari widget.
  factory QuickLogState.from({
    required List<TransactionModel> transactions,
    required QuickVoiceContext voice,
    required Set<String> done,
    required DateTime now,
  }) {
    var today = 0.0;
    var expense = 0.0;
    var income = 0.0;
    for (final t in transactions) {
      final at = t.occurredAt;
      if (at.year != now.year || at.month != now.month) continue;
      if (t.isNetOutflow) {
        expense += t.amount;
        if (at.day == now.day) today += t.amount;
      } else if (t.type == TransactionType.income && !t.isEntrusted) {
        income += t.amount;
      }
    }
    return QuickLogState(
      day:
          '${SakuFormatters.monthKey(now)}-${now.day.toString().padLeft(2, '0')}',
      todayExpense: today,
      monthExpense: expense,
      monthIncome: income,
      items: QuickLogItem.frequent(
        transactions,
        walletIds: {for (final w in voice.wallets) w.id},
        now: now,
      ),
      done: done,
      voice: voice,
    );
  }

  static const stateKey = 'rupopi_quick_state';
  static const queueKey = 'rupopi_quick_queue';

  /// Hari yang dihitung [todayExpense], misalnya "2026-12-29". Kalau harinya
  /// sudah berganti, widget mulai lagi dari nol.
  final String day;
  final double todayExpense;
  final double monthExpense;
  final double monthIncome;
  final List<QuickLogItem> items;

  /// ID di antrean yang sudah masuk ke catatan, jadi tidak dihitung lagi.
  final Set<String> done;

  final QuickVoiceContext voice;

  String encode() => jsonEncode({
    'day': day,
    'today': todayExpense.round(),
    'month': monthExpense.round(),
    'income': monthIncome.round(),
    'items': [for (final item in items) item.toJson()],
    'done': done.toList(),
    ...voice.toJson(),
  });

  static Set<String> decodeDone(String? raw) => switch (_decode(raw)) {
    {'done': final List<Object?> ids} => ids.whereType<String>().toSet(),
    _ => {},
  };
}

Object? _decode(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  try {
    return jsonDecode(raw);
  } on FormatException {
    return null;
  }
}

List<Object?> _listIn(String? raw) => _listOf(_decode(raw));

List<Object?> _listOf(Object? json) => json is List<Object?> ? json : const [];
