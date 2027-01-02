import 'dart:math';

import '../data/split_bill_model.dart';
import '../data/transaction_model.dart';
import 'formatters.dart';

/// Rincian porsi satu peserta dalam sebuah Split Bill.
class ParticipantShare {
  const ParticipantShare({
    required this.participantId,
    required this.participantName,
    required this.itemSubtotal,
    required this.taxShare,
    required this.serviceChargeShare,
    required this.discountShare,
    required this.netShare,
    required this.paidAmount,
    required this.isSettled,
  });

  final String participantId;
  final String participantName;
  final double itemSubtotal;
  final double taxShare;
  final double serviceChargeShare;
  final double discountShare;

  /// Porsi bersih yang wajib ditanggung peserta ini (dalam Rupiah bulat).
  final double netShare;

  /// Nominal yang sudah ditalangi/dibayar oleh peserta ini.
  final double paidAmount;
  final bool isSettled;

  /// Positif = berhak menerima uang; negatif = masih harus membayar.
  double get balanceDelta => paidAmount - netShare;
}

/// Instruksi transfer minimal agar seluruh patungan lunas.
class SettlementTransfer {
  const SettlementTransfer({
    required this.fromParticipantId,
    required this.fromName,
    required this.toParticipantId,
    required this.toName,
    required this.amount,
  });

  final String fromParticipantId;
  final String fromName;
  final String toParticipantId;
  final String toName;
  final double amount;
}

/// Hasil perhitungan lengkap Split Bill beserta instruksi pelunasan.
class SplitBillBreakdown {
  const SplitBillBreakdown({
    required this.subtotal,
    required this.taxAmount,
    required this.serviceChargeAmount,
    required this.discountAmount,
    required this.grandTotal,
    required this.shares,
    required this.transfers,
    required this.unassignedItems,
    required this.isBalanced,
  });

  final double subtotal;
  final double taxAmount;
  final double serviceChargeAmount;
  final double discountAmount;
  final double grandTotal;
  final List<ParticipantShare> shares;
  final List<SettlementTransfer> transfers;
  final List<SplitBillItem> unassignedItems;

  /// Benar bila total seluruh porsi peserta sama persis dengan [grandTotal].
  final bool isBalanced;
}

/// Mesin kalkulasi murni untuk Split Bill (bebas UI & bebas jaringan):
/// - Pembulatan Rupiah eksak memakai metode *largest remainder* (tidak pernah
///   selisih Rp 1 meski dibagi 3, 6, atau 7 orang).
/// - Mendukung bagi rata, per item (termasuk menu sharing & pajak/service/diskon
///   proporsional), nominal bebas, dan persentase.
/// - Terhubung langsung ke hasil OCR struk ([ReceiptLineItem]).
class SplitBillEngine {
  SplitBillEngine._();

  /// Membentuk draf [SplitBillModel] langsung dari baris struk hasil AI Scan.
  static SplitBillModel fromReceiptItems({
    required String id,
    required String title,
    String? merchant,
    String? walletId,
    String? sharedWalletId,
    String? sourceTransactionId,
    required List<ReceiptLineItem> receiptItems,
    required List<SplitBillParticipant> participants,
    required String payerId,
    double taxAmount = 0,
    double serviceChargeAmount = 0,
    double discountAmount = 0,
    DateTime? occurredAt,
    String? note,
  }) {
    final now = DateTime.now();
    final items = [
      for (final (i, line) in receiptItems.indexed)
        SplitBillItem.fromReceiptLineItem(line, id: '${id}_item_$i'),
    ];
    final subtotal = items.fold<double>(0, (s, item) => s + item.lineTotal);
    final grandTotal = max(
      0.0,
      subtotal + taxAmount + serviceChargeAmount - discountAmount,
    );
    final normalizedParticipants = [
      for (final p in participants)
        p.id == payerId
            ? p.copyWith(
                isPayer: true,
                paidAmount: p.paidAmount > 0 ? p.paidAmount : grandTotal,
                isSettled: true,
              )
            : p.copyWith(isPayer: false),
    ];
    return SplitBillModel(
      id: id,
      title: title,
      merchant: merchant,
      walletId: walletId,
      sharedWalletId: sharedWalletId,
      sourceTransactionId: sourceTransactionId,
      payerId: payerId,
      method: items.isNotEmpty ? SplitBillMethod.byItem : SplitBillMethod.equal,
      status: SplitBillStatus.open,
      subtotal: subtotal,
      taxAmount: taxAmount,
      serviceChargeAmount: serviceChargeAmount,
      discountAmount: discountAmount,
      totalAmount: grandTotal,
      participants: normalizedParticipants,
      items: items,
      note: note,
      occurredAt: occurredAt ?? now,
      createdAt: now,
      updatedAt: now,
    );
  }

  /// Menghitung rincian porsi tiap peserta dan daftar transfer minimal.
  static SplitBillBreakdown calculate(SplitBillModel bill) {
    final participants = bill.participants;
    if (participants.isEmpty) {
      return SplitBillBreakdown(
        subtotal: bill.subtotal,
        taxAmount: bill.taxAmount,
        serviceChargeAmount: bill.serviceChargeAmount,
        discountAmount: bill.discountAmount,
        grandTotal: bill.totalAmount,
        shares: const [],
        transfers: const [],
        unassignedItems: bill.items,
        isBalanced: bill.totalAmount == 0,
      );
    }

    final participantIds = [for (final p in participants) p.id];
    final idSet = participantIds.toSet();
    final unassigned = <SplitBillItem>[];

    final effectiveSubtotal = bill.method == SplitBillMethod.byItem &&
            bill.items.isNotEmpty
        ? bill.items.fold<double>(0, (s, item) => s + item.lineTotal)
        : bill.subtotal;
    final grandTotal = max(
      0,
      (bill.totalAmount > 0
              ? bill.totalAmount
              : effectiveSubtotal +
                    bill.taxAmount +
                    bill.serviceChargeAmount -
                    bill.discountAmount)
          .round(),
    );

    final rawSubtotals = {for (final id in participantIds) id: 0.0};

    switch (bill.method) {
      case SplitBillMethod.equal:
        final each = effectiveSubtotal / participants.length;
        for (final id in participantIds) {
          rawSubtotals[id] = each;
        }
      case SplitBillMethod.byItem:
        for (final item in bill.items) {
          final owners = item.assignedParticipantIds
              .where(idSet.contains)
              .toSet()
              .toList();
          if (owners.isEmpty) {
            unassigned.add(item);
            continue;
          }
          final perPerson = item.lineTotal / owners.length;
          for (final pid in owners) {
            rawSubtotals[pid] = (rawSubtotals[pid] ?? 0) + perPerson;
          }
        }
        // Item yang belum di-assign dibagi rata ke semua peserta agar total
        // tetap konsisten sembari dilaporkan di `unassignedItems`.
        if (unassigned.isNotEmpty) {
          final pool = unassigned.fold<double>(0, (s, i) => s + i.lineTotal);
          final each = pool / participants.length;
          for (final id in participantIds) {
            rawSubtotals[id] = (rawSubtotals[id] ?? 0) + each;
          }
        }
      case SplitBillMethod.customAmount:
        for (final p in participants) {
          rawSubtotals[p.id] = max(0, p.customShareAmount ?? 0);
        }
      case SplitBillMethod.percentage:
        for (final p in participants) {
          final pct = max(0, p.percentage ?? 0);
          rawSubtotals[p.id] = effectiveSubtotal * (pct / 100.0);
        }
    }

    final weights = [for (final id in participantIds) rawSubtotals[id] ?? 0.0];
    final weightSum = weights.fold<double>(0, (a, b) => a + b);
    final normalizedWeights = weightSum > 0
        ? weights
        : List<double>.filled(participants.length, 1.0);

    final subtotalRounded = bill.method == SplitBillMethod.customAmount
        ? [for (final w in weights) w.round()]
        : allocateExact(effectiveSubtotal.round(), normalizedWeights);
    final taxRounded = bill.method == SplitBillMethod.customAmount
        ? List<int>.filled(participants.length, 0)
        : allocateExact(bill.taxAmount.round(), normalizedWeights);
    final serviceRounded = bill.method == SplitBillMethod.customAmount
        ? List<int>.filled(participants.length, 0)
        : allocateExact(bill.serviceChargeAmount.round(), normalizedWeights);
    final discountRounded = bill.method == SplitBillMethod.customAmount
        ? List<int>.filled(participants.length, 0)
        : allocateExact(bill.discountAmount.round(), normalizedWeights);

    final netShares = bill.method == SplitBillMethod.customAmount
        ? [for (final w in weights) w.round()]
        : allocateExact(grandTotal, normalizedWeights);

    final totalPaid = participants.fold<double>(
      0,
      (sum, p) => sum + p.paidAmount,
    );

    final shares = <ParticipantShare>[];
    for (var i = 0; i < participants.length; i++) {
      final p = participants[i];
      // Jika belum ada `paidAmount` eksplisit di peserta, talangan penuh
      // diasumsikan berasal dari `payerId`.
      final effectivePaid = totalPaid > 0
          ? p.paidAmount
          : (p.id == bill.payerId ? grandTotal.toDouble() : 0.0);
      shares.add(
        ParticipantShare(
          participantId: p.id,
          participantName: p.name,
          itemSubtotal: subtotalRounded[i].toDouble(),
          taxShare: taxRounded[i].toDouble(),
          serviceChargeShare: serviceRounded[i].toDouble(),
          discountShare: discountRounded[i].toDouble(),
          netShare: netShares[i].toDouble(),
          paidAmount: effectivePaid,
          isSettled: p.isPayer || p.isSettled,
        ),
      );
    }

    final shareSum = shares.fold<int>(0, (s, e) => s + e.netShare.round());
    final transfers = computeSettlements(shares);

    return SplitBillBreakdown(
      subtotal: effectiveSubtotal,
      taxAmount: bill.taxAmount,
      serviceChargeAmount: bill.serviceChargeAmount,
      discountAmount: bill.discountAmount,
      grandTotal: grandTotal.toDouble(),
      shares: List.unmodifiable(shares),
      transfers: List.unmodifiable(transfers),
      unassignedItems: List.unmodifiable(unassigned),
      isBalanced: shareSum == grandTotal,
    );
  }

  /// Membagi [total] bilangan bulat Rupiah berdasarkan [weights] memakai
  /// metode *largest remainder* sehingga jumlah hasil selalu persis == [total].
  static List<int> allocateExact(int total, List<double> weights) {
    if (weights.isEmpty) return const [];
    if (total <= 0) return List<int>.filled(weights.length, 0);
    final sumWeights = weights.fold<double>(0, (a, b) => a + max(0, b));
    final safeWeights = sumWeights > 0
        ? [for (final w in weights) max(0.0, w)]
        : List<double>.filled(weights.length, 1.0);
    final denominator = sumWeights > 0 ? sumWeights : weights.length.toDouble();

    final floors = <int>[];
    final remainders = <({int index, double rem})>[];
    var allocated = 0;

    for (var i = 0; i < safeWeights.length; i++) {
      final exact = total * (safeWeights[i] / denominator);
      final floored = exact.floor();
      floors.add(floored);
      allocated += floored;
      remainders.add((index: i, rem: exact - floored));
    }

    var leftover = total - allocated;
    remainders.sort((a, b) {
      final diff = b.rem.compareTo(a.rem);
      return diff != 0 ? diff : a.index.compareTo(b.index);
    });
    for (var i = 0; i < leftover && i < remainders.length; i++) {
      floors[remainders[i].index] += 1;
    }
    return floors;
  }

  /// Menghitung daftar transfer minimal agar semua peserta lunas.
  static List<SettlementTransfer> computeSettlements(
    List<ParticipantShare> shares,
  ) {
    final creditors = <({String id, String name, int amount})>[];
    final debtors = <({String id, String name, int amount})>[];

    for (final s in shares) {
      final delta = s.balanceDelta.round();
      if (delta > 0) {
        creditors.add((
          id: s.participantId,
          name: s.participantName,
          amount: delta,
        ));
      } else if (delta < 0 && !s.isSettled) {
        debtors.add((
          id: s.participantId,
          name: s.participantName,
          amount: -delta,
        ));
      }
    }

    creditors.sort((a, b) => b.amount.compareTo(a.amount));
    debtors.sort((a, b) => b.amount.compareTo(a.amount));

    final result = <SettlementTransfer>[];
    var ci = 0;
    var di = 0;
    while (ci < creditors.length && di < debtors.length) {
      final c = creditors[ci];
      final d = debtors[di];
      final transfer = min(c.amount, d.amount);
      if (transfer > 0) {
        result.add(
          SettlementTransfer(
            fromParticipantId: d.id,
            fromName: d.name,
            toParticipantId: c.id,
            toName: c.name,
            amount: transfer.toDouble(),
          ),
        );
      }
      final remC = c.amount - transfer;
      final remD = d.amount - transfer;
      creditors[ci] = (id: c.id, name: c.name, amount: remC);
      debtors[di] = (id: d.id, name: d.name, amount: remD);
      if (remC == 0) ci++;
      if (remD == 0) di++;
    }
    return result;
  }

  /// Ringkasan teks bersih siap tempel ke WhatsApp / chat grup.
  static String formatShareSummary(
    SplitBillModel bill,
    SplitBillBreakdown breakdown,
  ) {
    final buf = StringBuffer()
      ..writeln('Split Bill: ${bill.title}')
      ..writeln('Total: ${SakuFormatters.rupiah(breakdown.grandTotal)}');
    if (bill.discountAmount > 0) {
      buf.writeln(
        'Diskon/Voucher: -${SakuFormatters.rupiah(bill.discountAmount)}',
      );
    }
    buf.writeln('');
    for (final s in breakdown.shares) {
      final status = s.isSettled ? ' (Lunas)' : '';
      buf.writeln(
        '- ${s.participantName}: ${SakuFormatters.rupiah(s.netShare)}$status',
      );
    }
    if (breakdown.transfers.isNotEmpty) {
      buf.writeln('');
      buf.writeln('Transfer:');
      for (final t in breakdown.transfers) {
        buf.writeln(
          '- ${t.fromName} -> ${t.toName}: ${SakuFormatters.rupiah(t.amount)}',
        );
      }
    }
    return buf.toString().trimRight();
  }
}
