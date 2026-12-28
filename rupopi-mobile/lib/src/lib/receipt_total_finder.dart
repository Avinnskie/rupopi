import 'dart:math' as math;

import 'receipt_text_repair.dart';

/// Peran sebuah baris berangka di struk.
enum ReceiptLineKind {
  total,
  subtotal,

  /// "Total Item 3   62.900": jumlah barang yang diikuti nilainya.
  count,

  /// Uang yang diserahkan ke kasir.
  tendered,
  change,

  /// Pembayaran nontunai, nilainya pas dengan total.
  payment,
  tax,
  fee,
  discount,
  rounding,

  /// Sisa saldo, poin, nomor, dan angka lain yang bukan bagian hitungan.
  unrelated,
  other,
}

/// Seberapa kuat total yang ditemukan.
enum ReceiptTotalCheck {
  /// Cocok dengan uang yang diserahkan dan kembaliannya.
  matchesChange,

  /// Cocok dengan jumlah harga barangnya.
  matchesItems,

  /// Cocok dengan subtotal, pajak, dan potongannya.
  matchesBreakdown,

  /// Terbaca sama di total dan di baris pembayaran.
  matchesPayment,

  /// Ada labelnya, tapi tidak ada angka lain yang membuktikan.
  labelled,

  /// Hanya tebakan.
  guessed,
}

extension ReceiptTotalCheckX on ReceiptTotalCheck {
  bool get isProven =>
      this != ReceiptTotalCheck.labelled && this != ReceiptTotalCheck.guessed;
}

class ReceiptTotal {
  const ReceiptTotal({
    required this.amount,
    required this.check,
    required this.score,
    required this.alternatives,
  });

  final double amount;
  final ReceiptTotalCheck check;

  /// Besarnya bukti, untuk membandingkan beberapa hasil baca.
  final double score;

  /// Angka lain di struk yang mungkin totalnya, paling masuk akal lebih dulu.
  final List<double> alternatives;
}

class ReceiptFigure {
  const ReceiptFigure(this.kind, this.amount, this.line, {this.weight = 0});

  final ReceiptLineKind kind;
  final double amount;
  final int line;

  /// Tambahan untuk label yang lebih tegas, misalnya "Grand Total".
  final double weight;
}

/// Mencari total dengan membuktikan angkanya, bukan hanya mencari kata "total".
///
/// Hampir semua struk mencetak hitungan yang bisa dicocokkan: uang dikurangi
/// kembalian, jumlah harga barang, atau subtotal ditambah pajak. Angka yang
/// terbukti menang walau labelnya asing atau salah terbaca.
class ReceiptTotalFinder {
  ReceiptTotalFinder._();

  static const _smallest = 100.0;
  static const _largest = 500000000.0;

  static ReceiptLineKind kindOf(String line) =>
      _kindOfLabel(ReceiptTextRepair.label(line));

  static bool _has(String label, String pattern) =>
      RegExp('(?<![A-Z])(?:$pattern)(?![A-Z])').hasMatch(label);

  static ReceiptLineKind _kindOfLabel(String label) {
    if (_has(
          label,
          'SALDO|POIN|POINT|POINTS|STAMP|NPWP|TELP|TLP|DPP|MEMBER ID|'
          'APPROVAL|TERMINAL',
        ) ||
        RegExp(
          r'^\W*(?:NO|REF|RRN|TRX|TRACE|BATCH|HP|SHIFT|KASIR|CASHIER|BON|'
          r'NOTA|TIKET|INVOICE|FAKTUR|TABLE|MEJA)\b(?!\s*TUNAI)',
        ).hasMatch(label)) {
      if (!_has(label, 'TOTAL|KEMBALI|TUNAI')) return ReceiptLineKind.unrelated;
    }
    // "Total Incl. PPN" adalah total, "PPN included in total" adalah pajak.
    final includesTax = RegExp(
      r'(?<![A-Z])TOTAL\b.*\b(?:INCL?|INC|INCLUDED?|INCLUDES|INCLUDING|INCLUSIVE|'
      r'TERMASUK|SETELAH)\b',
    ).hasMatch(label);
    final excludesTax = _has(
      label,
      r'EXCL?|EXCLUDED?|EXCLUDING|EXCLUSIVE|SEBELUM|BEFORE|\(\s*EX\s*\)',
    );
    if (_has(label, 'KEMBALI|KEMBALIAN|CHANGE|SUSUK|SUSUKAN') ||
        RegExp(r'^\W*(?:UANG\s+)?SISA\W').hasMatch('$label ')) {
      return ReceiptLineKind.change;
    }
    if (!includesTax && _has(label, 'PPN|PB\\s?1|PAJAK|TAX|GST|SST|VAT|PJK')) {
      if (excludesTax) return ReceiptLineKind.subtotal;
      return ReceiptLineKind.tax;
    }
    if (excludesTax ||
        _has(label, 'SUB\\s?-?\\s?TOTAL|HARGA JUAL|TOTAL PEMBELIAN|NOMINAL')) {
      return ReceiptLineKind.subtotal;
    }
    if (_has(
      label,
      'DISKON|DISCOUNT|POTONGAN|HEMAT|VOUCHER|PROMO|CASHBACK|'
      'PENGHEMATAN|KUPON',
    )) {
      return ReceiptLineKind.discount;
    }
    if (_has(label, 'PEMBULATAN|ROUNDING|ROUND|ROUNDED ADJ|PEMBULATN')) {
      return _has(label, 'TOTAL|JUMLAH') && !_has(label, 'ADJ|ADJUSTMENT')
          ? ReceiptLineKind.total
          : ReceiptLineKind.rounding;
    }
    if (_has(
      label,
      'SERVICE|SERV|SVC|SC|BIAYA LAYANAN|LAYANAN|ONGKIR|'
      'BIAYA (?:ADMIN|KIRIM|PENGIRIMAN|KEMASAN|JASA)|ADMIN|PACKAGING|'
      'TAKE AWAY CHARGE|DELIVERY',
    )) {
      return ReceiptLineKind.fee;
    }
    final isTotal = _has(
      label,
      r'TOTAL|JUMLAH|GRAND|NETT?O?|TAGIHAN|DUE|PAYABLE|TARIF|'
      r'AMOUNT|(?:YANG\s)?HARUS DIBAYAR',
    );
    if (isTotal &&
        !_has(label, 'TOTAL|JUMLAH') &&
        _has(label, 'PAID|TENDER|TENDERED|RECEIVED|DITERIMA|TUNAI|CASH')) {
      return ReceiptLineKind.tendered;
    }
    if (isTotal) {
      if (_has(label, 'BELANJA|BAYAR|PEMBAYARAN|TAGIHAN|GRAND|PAYABLE')) {
        return ReceiptLineKind.total;
      }
      if (_has(label, r'ITEMS?|QTY|QUANTITY|QUANTUTY|PCS|BARANG|ITEM\(S\)')) {
        return ReceiptLineKind.count;
      }
      if (_has(label, 'NON[ -]?TUNAI|QRIS|DEBIT|KREDIT|KARTU')) {
        return ReceiptLineKind.payment;
      }
      if (_has(label, 'TUNAI|CASH')) return ReceiptLineKind.tendered;
      return ReceiptLineKind.total;
    }
    if (_has(label, r'QTY|ITEMS?\s*(?:\(S\))?\s*:|JML ITEM')) {
      return ReceiptLineKind.count;
    }
    if (_has(
      label,
      'NON[ -]?TUNAI|QRIS|DEBIT|KREDIT|CREDIT|KARTU|GOPAY|GO-?PAY|OVO|'
      'DANA|SHOPEEPAY|SHOPEE PAY|LINKAJA|ASTRAPAY|FLAZZ|E-?MONEY|E-?TOLL|'
      'BRIZZI|TAPCASH|TRANSFER|EDC|VISA|MASTERCARD|MASTER|CARD|E-?WALLET',
    )) {
      return ReceiptLineKind.payment;
    }
    if (_has(
      label,
      'TUNAI|CASH|BAYAR|DIBAYAR|UANG|DITERIMA|PAID|PAY|PAYMENT|'
      'PEMBAYARAN|TENDER|TENDERED|TENDERD',
    )) {
      return ReceiptLineKind.tendered;
    }
    if (_has(label, 'BELANJA')) return ReceiptLineKind.total;
    return ReceiptLineKind.other;
  }

  /// Sen harus memakai tanda yang berbeda dari pemisah ribuannya, kecuali
  /// ",00". Nomor seperti "64.781.15" bukan nominal.
  static final _amount = RegExp(
    r'(?<![\d.,])(?:\d{1,3}(?:[.,]\d{3})*(?:\.\d{3},\d{2}|,\d{3}\.\d{2})|'
    r'\d{1,3}(?:[.,]\d{3})+(?:[.,]00)?|\d{3,9}(?:[.,]\d{2})?(?![A-Za-z]))'
    r'(?!\d|[.,]\d|\s*%)',
  );

  static final _quantity = RegExp(
    r'(?<!\d)\d{1,3}[.,]\d{1,3}(?=\s*(?:PCS|KG|LTR|L|PC)?\s*[xX*@]\s)',
  );

  static final _dateOrTime = RegExp(
    r'\d{1,4}[/\-.]\d{1,2}[/\-.]\d{2,4}|\d{1,2}[:.]\d{2}[:.]\d{2}|\d{1,2}:\d{2}',
  );

  /// Semua nominal di satu baris, tanpa tanggal, jam, jumlah barang, persen,
  /// dan nomor panjang.
  static List<double> amountsIn(
    String line, {
    bool allowSmall = false,
    double smallest = _smallest,
  }) {
    final text = line
        .replaceAll(_dateOrTime, ' ')
        .replaceAll(_quantity, ' ')
        .replaceAll(RegExp(r'\d{10,}'), ' ');
    final result = <double>[];
    for (final match in _amount.allMatches(text)) {
      final token = match[0]!;
      final isFormatted = token.contains(RegExp(r'[.,]\d{3}'));
      if (!isFormatted) {
        if (token.startsWith('0')) continue;
        if (token.length < 4 && !allowSmall) continue;
        final before = text.substring(0, match.start);
        final isMarked = RegExp(
          r'(?:RP\.?|IDR|=|:)\s*$',
          caseSensitive: false,
        ).hasMatch(before);
        // Kode barang dan nomor struk menempel ke huruf atau tanda pagar.
        if (!isMarked && RegExp(r'[A-Za-z#/\-]$').hasMatch(before)) continue;
      }
      final value = parse(token);
      if (value != null && value >= smallest && value <= _largest) {
        result.add(value);
      }
    }
    return result;
  }

  /// Pembulatan bisa hanya beberapa rupiah, jadi dibaca terpisah.
  static final _smallAmount = RegExp(r'(?<![\d.,])(\d{1,3})(?:[.,]00)?\)?\s*$');

  static final _zero = RegExp(
    r'(?:^|[\s:=.])(?:RP\.?\s*)?(?:0(?:[.,]0{1,3})?|[.,]00)(?:\s*,-)?\W*$',
    caseSensitive: false,
  );

  static double? parse(String token) {
    var text = token;
    final cents = RegExp(r'[.,]\d{2}$');
    if (cents.hasMatch(text)) text = text.substring(0, text.length - 3);
    return double.tryParse(text.replaceAll(RegExp(r'[.,\s]'), ''));
  }

  static bool _isAmountOnly(String line) => !RegExp(r'[A-Za-z]{2,}').hasMatch(
    line.replaceAll(RegExp(r'\b(?:RP|IDR)\b\.?', caseSensitive: false), ''),
  );

  /// Membaca peran dan nominal tiap baris. Label dan angka yang tercecer ke
  /// baris berbeda dipasangkan kembali sesuai urutannya.
  static List<ReceiptFigure> figuresIn(List<String> lines) {
    final figures = <ReceiptFigure>[];
    final waiting = <(ReceiptLineKind, int, double)>[];

    void add(ReceiptLineKind kind, double amount, int line, double weight) =>
        figures.add(ReceiptFigure(kind, amount, line, weight: weight));

    for (var i = 0; i < lines.length; i++) {
      final label = ReceiptTextRepair.label(lines[i]);
      final kind = _kindOfLabel(label);
      final amounts = amountsIn(
        lines[i],
        allowSmall:
            kind == ReceiptLineKind.change ||
            kind == ReceiptLineKind.rounding ||
            kind == ReceiptLineKind.discount ||
            kind == ReceiptLineKind.tax,
      );
      final weight =
          _has(
            label,
            'GRAND|BAYAR|PEMBAYARAN|TAGIHAN|NETT?O?|DUE|PAYABLE|PAID|ROUNDED|'
            'PEMBULATAN|TERMASUK|INCL?|SETELAH',
          )
          ? 1.5
          : _has(label, 'BELANJA')
          ? 0.8
          : 0.0;

      if (kind == ReceiptLineKind.other) {
        if (amounts.isEmpty) {
          // Kalimat biasa memutus pasangan label dan angka.
          if (RegExp('[A-Za-z]{3}').hasMatch(lines[i])) waiting.clear();
          continue;
        }
        if (waiting.isNotEmpty && _isAmountOnly(lines[i])) {
          final (owner, line, extra) = waiting.removeAt(0);
          add(owner, amounts.last, line, extra);
          continue;
        }
        waiting.clear();
        for (final amount in amounts) {
          add(kind, amount, i, 0);
        }
        continue;
      }
      if (kind == ReceiptLineKind.unrelated) continue;
      if (amounts.isEmpty) {
        if (_zero.hasMatch(lines[i])) {
          // "Kembali 0" membuktikan uangnya pas dengan total.
          if (kind == ReceiptLineKind.change) add(kind, 0, i, 0);
        } else if (_smallAmount.firstMatch(lines[i]) case final small?
            when kind == ReceiptLineKind.rounding ||
                kind == ReceiptLineKind.change) {
          add(kind, double.parse(small[1]!), i, 0);
        } else if (kind != ReceiptLineKind.count) {
          waiting.add((kind, i, weight));
        }
        continue;
      }
      waiting.clear();
      if (kind == ReceiptLineKind.rounding && amounts.last >= 1000) {
        // "Pembulatan 42.350" mencetak hasil akhirnya, bukan selisihnya.
        add(ReceiptLineKind.total, amounts.last, i, 1);
        continue;
      }
      // "BAYAR 50.000 KEMBALI 5.000" dalam satu baris.
      final pair = RegExp(
        r'(?:TUNAI|CASH|BAYAR)\D*([\d.,]+)\D*(?:KEMBALI|KEMBALIAN|CHANGE)\D*([\d.,]+)',
      ).firstMatch(label);
      if (pair != null) {
        final paid = parse(pair[1]!);
        final back = parse(pair[2]!);
        if (paid != null && back != null && paid > back) {
          add(ReceiptLineKind.tendered, paid, i, 0);
          add(ReceiptLineKind.change, back, i, 0);
          continue;
        }
      }
      add(kind, amounts.last, i, weight);
    }
    return figures;
  }

  /// [readings] adalah beberapa hasil baca dari foto yang sama. Angka yang
  /// hilang di satu hasil bisa dibuktikan oleh hasil lainnya.
  static ReceiptTotal? find(
    List<List<ReceiptFigure>> readings, {
    List<({double sum, int count})> itemSums = const [],
  }) {
    final board = <double, _Candidate>{};
    _Candidate at(double value) =>
        board.putIfAbsent(value, () => _Candidate(value));

    Set<double> all(ReceiptLineKind kind) => {
      for (final reading in readings)
        for (final f in reading)
          if (f.kind == kind) f.amount,
    };

    for (final reading in readings) {
      final lastLine = reading.fold(1, (m, f) => math.max(m, f.line));
      // Setelah uang dan kembalian sering ada rincian pajak dengan "total"
      // sendiri. Total yang sebenarnya sudah tercetak sebelumnya.
      final settled = reading
          .where(
            (f) =>
                (f.kind == ReceiptLineKind.change ||
                    f.kind == ReceiptLineKind.tendered) &&
                reading.any(
                  (t) => t.kind == ReceiptLineKind.total && t.line < f.line,
                ),
          )
          .fold<int?>(null, (first, f) => math.min(first ?? f.line, f.line));
      for (final f in reading) {
        final base = switch (f.kind) {
          ReceiptLineKind.total => 5.0,
          ReceiptLineKind.count => 3.2,
          ReceiptLineKind.payment => 2.5,
          ReceiptLineKind.subtotal => 2.2,
          ReceiptLineKind.tendered => 1.0,
          ReceiptLineKind.other => 0.3,
          _ => null,
        };
        if (base == null) continue;
        // Baris yang lebih bawah lebih dekat ke hasil akhirnya.
        at(f.amount).label(
          f.kind,
          f.line,
          settled != null && f.line > settled
              ? base * 0.4
              : base + f.weight + 0.4 * f.line / lastLine,
        );
      }
    }
    if (board.isEmpty) return null;

    final paid = all(ReceiptLineKind.tendered);
    final back = all(ReceiptLineKind.change);
    final payments = all(ReceiptLineKind.payment);
    final totals = all(ReceiptLineKind.total);
    final subtotals = all(ReceiptLineKind.subtotal);

    // Uang dikurangi kembalian. Ini bukti terkuat, bahkan tanpa label total.
    for (final cash in {...paid, ...payments}) {
      for (final rest in back) {
        if (rest >= cash) continue;
        final value = cash - rest;
        if (value < _smallest) continue;
        final seen = board.containsKey(value);
        // Selisih yang tidak tercetak di mana pun dan tidak bulat berarti
        // salah satu angkanya salah baca.
        if (!seen && value % 50 != 0) continue;
        at(value).prove(ReceiptTotalCheck.matchesChange, seen ? 6 : 3);
        if (rest > 0) board[cash]?.score -= 5;
      }
    }
    // Label uangnya terbaca sebagai total, misalnya "TOTAL BAYAR 50.000".
    for (final cash in totals.difference({...paid, ...payments})) {
      for (final rest in back) {
        final target = rest <= 0 ? null : board[cash - rest];
        if (target == null || !target.isTotalLike) continue;
        target.prove(ReceiptTotalCheck.matchesChange, 6);
        board[cash]!.score -= 5;
      }
    }
    final hasChangeProof = board.values.any(
      (c) => c.check == ReceiptTotalCheck.matchesChange && c.isTotalLike,
    );
    // Label uang atau kembaliannya tidak terbaca, tapi urutannya khas:
    // total, uang, kembalian.
    for (final reading
        in hasChangeProof ? const <List<ReceiptFigure>>[] : readings) {
      for (var i = 0; i + 2 < reading.length; i++) {
        final total = reading[i];
        if (total.kind != ReceiptLineKind.total &&
            total.kind != ReceiptLineKind.subtotal &&
            total.kind != ReceiptLineKind.count &&
            total.kind != ReceiptLineKind.other) {
          continue;
        }
        for (var j = i + 1; j < math.min(i + 4, reading.length - 1); j++) {
          final cash = reading[j];
          final rest = reading[j + 1];
          final fits =
              total.line < cash.line &&
              cash.line < rest.line &&
              (cash.kind == ReceiptLineKind.tendered ||
                  cash.kind == ReceiptLineKind.payment ||
                  cash.kind == ReceiptLineKind.other) &&
              (rest.kind == ReceiptLineKind.change ||
                  rest.kind == ReceiptLineKind.other);
          if (!fits) continue;
          final known = [
            total.kind == ReceiptLineKind.total,
            cash.kind == ReceiptLineKind.tendered,
            rest.kind == ReceiptLineKind.change,
          ].where((k) => k).length;
          if ((cash.amount - rest.amount - total.amount).abs() < 1 &&
              cash.amount > total.amount &&
              (known >= 1 || cash.amount % 1000 == 0) &&
              known < 3) {
            at(total.amount).prove(ReceiptTotalCheck.matchesChange, 3.5);
            if (cash.kind != ReceiptLineKind.total) {
              board[cash.amount]?.score -= 3;
            }
          }
        }
      }
    }

    // Subtotal, pajak, biaya, pembulatan, dan potongan.
    final taxes = all(ReceiptLineKind.tax).followedBy([0.0]).toSet();
    final fees = all(ReceiptLineKind.fee).followedBy([0.0]).toSet();
    final cuts = all(ReceiptLineKind.discount).followedBy([0.0]).toSet();
    final rounds = {
      0.0,
      for (final r in all(ReceiptLineKind.rounding)) ...[r, -r],
    };
    for (final base in {
      ...subtotals,
      for (final items in itemSums) items.sum,
    }) {
      for (final tax in taxes.take(6)) {
        for (final fee in fees.take(5)) {
          for (final cut in cuts.take(5)) {
            for (final round in rounds.take(5)) {
              if (tax == 0 && fee == 0 && cut == 0 && round == 0) continue;
              final target = board[base + tax + fee - cut + round];
              if (target == null) continue;
              // Label totalnya tidak terbaca, tapi hitungannya pas.
              final isExplicit = subtotals.contains(base) && tax > 0;
              if (!target.isTotalLike && !isExplicit) continue;
              target.prove(
                ReceiptTotalCheck.matchesBreakdown,
                target.isTotalLike ? 3 : 5,
              );
            }
          }
        }
      }
    }

    // "TOTAL 45.450, PEMBULATAN 50, TOTAL BAYAR 45.500": yang terakhir yang
    // dibayar.
    for (final base in totals) {
      for (final tax in taxes.take(6)) {
        for (final fee in fees.take(5)) {
          for (final round in rounds.take(5)) {
            if (tax == 0 && fee == 0 && round == 0) continue;
            final target = board[base + tax + fee + round];
            if (target == null ||
                !target.kinds.contains(ReceiptLineKind.total) ||
                target.lastLine <= board[base]!.lastLine) {
              continue;
            }
            target.prove(ReceiptTotalCheck.matchesBreakdown, 4);
          }
        }
      }
    }

    for (final items in itemSums) {
      final target = _near(board, items.sum);
      if (target == null) continue;
      // Dengan satu barang saja, jumlahnya pasti sama dengan harga barang itu.
      final isConvincing =
          target.isTotalLike || (items.count > 1 && target.standsAlone);
      target.prove(ReceiptTotalCheck.matchesItems, isConvincing ? 3 : 1.5);
    }
    for (final value in {
      ...payments,
      ...paid,
    }.intersection({...totals, ...subtotals})) {
      board[value]!.prove(ReceiptTotalCheck.matchesPayment, 2);
    }
    // Nominal tanpa label yang sama persis dengan baris pembayarannya.
    for (final value in payments) {
      final target = board[value]!;
      if (target.check == null && target.standsAlone) {
        target.prove(ReceiptTotalCheck.matchesPayment, 2);
      }
    }
    for (final value in {...back, ...all(ReceiptLineKind.tax)}) {
      if (!totals.contains(value)) board[value]?.score -= 3;
    }

    final ranked = board.values.toList()
      ..sort((a, b) {
        final order = b.score.compareTo(a.score);
        return order != 0 ? order : b.value.compareTo(a.value);
      });
    void promote(_Candidate candidate) {
      candidate.score = ranked.first.score + 0.1;
      ranked
        ..remove(candidate)
        ..insert(0, candidate);
    }

    // Jumlah barang hanya membuktikan nilai sebelum pajak. Kalau setelah
    // pajaknya masih ada total yang lebih besar, itu yang dibayar.
    if (ranked.first.check == ReceiptTotalCheck.matchesItems) {
      final beforeTax = ranked.first;
      final afterTax = ranked.where(
        (c) =>
            c.kinds.contains(ReceiptLineKind.total) &&
            c.value > beforeTax.value &&
            c.value < beforeTax.value * 1.4 &&
            readings.any(
              (reading) => reading.any(
                (f) =>
                    (f.kind == ReceiptLineKind.tax ||
                        f.kind == ReceiptLineKind.fee) &&
                    f.line > beforeTax.firstLine &&
                    f.line < c.lastLine,
              ),
            ),
      );
      if (afterTax.isNotEmpty) promote(afterTax.first);
    }
    final leader = ranked.first.check;
    if (leader == null ||
        leader == ReceiptTotalCheck.matchesItems ||
        leader == ReceiptTotalCheck.matchesPayment) {
      final better = _misreadOf(ranked.first, ranked);
      if (better != null && (leader == null || better.isTotalLike)) {
        promote(better);
      }
    }
    final best = ranked.first;
    if (best.score <= 0) return null;
    return ReceiptTotal(
      amount: best.value,
      check:
          best.check ??
          (best.kinds.any(
                (k) =>
                    k == ReceiptLineKind.total ||
                    k == ReceiptLineKind.count ||
                    k == ReceiptLineKind.payment,
              )
              ? ReceiptTotalCheck.labelled
              : ReceiptTotalCheck.guessed),
      score: best.score,
      alternatives: [
        for (final other in ranked.skip(1))
          if (other.value >= 500 && other.isPlausible) other.value,
      ].take(4).toList(),
    );
  }

  /// Angka lain yang tampaknya bacaan yang lebih utuh dari [value]: digit
  /// depannya terpotong ("12.000" dari "412.000"), atau satu digit salah baca
  /// ("35.080" dari "35.000").
  static _Candidate? _misreadOf(_Candidate value, List<_Candidate> others) {
    final digits = value.value.round().toString();
    for (final other in others) {
      if (other == value ||
          other.kinds.contains(ReceiptLineKind.change) ||
          other.kinds.contains(ReceiptLineKind.tendered)) {
        continue;
      }
      final full = other.value.round().toString();
      if (full.length == digits.length + 1 &&
          full.endsWith(digits) &&
          other.sightings >= 2) {
        return other;
      }
      if (full.length == digits.length &&
          value.value % 50 != 0 &&
          other.value % 50 == 0) {
        var differences = 0;
        for (var i = 0; i < full.length; i++) {
          if (full[i] != digits[i]) differences++;
        }
        if (differences == 1) return other;
      }
    }
    return null;
  }

  static _Candidate? _near(Map<double, _Candidate> board, double value) {
    if (board[value] case final exact?) return exact;
    for (final candidate in board.values) {
      if ((candidate.value - value).abs() <= 1) return candidate;
    }
    return null;
  }
}

class _Candidate {
  _Candidate(this.value);

  final double value;
  final kinds = <ReceiptLineKind>{};
  double score = 0;
  double _bestLabel = 0;
  int firstLine = 1 << 30;
  int lastLine = -1;
  int sightings = 0;
  ReceiptTotalCheck? check;

  bool get isTotalLike =>
      kinds.contains(ReceiptLineKind.total) ||
      kinds.contains(ReceiptLineKind.count) ||
      kinds.contains(ReceiptLineKind.payment) ||
      kinds.contains(ReceiptLineKind.tendered);

  bool get isPlausible => kinds.isNotEmpty || check != null;

  /// Pernah muncul tanpa label, selain di baris berlabelnya.
  bool get standsAlone => kinds.contains(ReceiptLineKind.other);

  /// Label terkuat dihitung penuh; pengulangannya hanya menambah sedikit.
  void label(ReceiptLineKind kind, int line, double weight) {
    kinds.add(kind);
    sightings++;
    firstLine = math.min(firstLine, line);
    lastLine = math.max(lastLine, line);
    if (weight > _bestLabel) {
      score += weight - _bestLabel + (_bestLabel > 0 ? 0.3 : 0);
      _bestLabel = weight;
    } else {
      score += 0.3;
    }
  }

  void prove(ReceiptTotalCheck by, double weight) {
    if (check == by) return;
    score += weight;
    if (check == null || by.index < check!.index) check = by;
  }
}
