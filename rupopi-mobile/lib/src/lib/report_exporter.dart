import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/bill_debt_model.dart';
import '../data/budget_model.dart';
import '../data/category_catalog.dart';
import '../data/savings_goal_model.dart';
import '../data/transaction_model.dart';
import '../data/wallet_model.dart';
import 'app_platform.dart';
import 'formatters.dart';

class ExportResult {
  const ExportResult({
    required this.filePath,
    required this.fileName,
    required this.format,
    required this.recordCount,
  });

  final String filePath;
  final String fileName;
  final String format;
  final int recordCount;
}

class ReportExporter {
  ReportExporter._();

  static String buildCsvContent({
    required List<TransactionModel> transactions,
    required Map<String, WalletModel> walletsById,
  }) {
    final buffer = StringBuffer();
    buffer.writeln(
      'Tanggal,Judul,Merchant,Tipe,Kategori,Dompet,Nominal (IDR),Hemat Voucher (IDR),Uang Titipan,Dari Scan Struk,Catatan',
    );

    for (final tx in transactions) {
      final cat = CategoryCatalog.byId(tx.categoryId);
      final walletName = walletsById[tx.walletId]?.name ?? tx.walletId;
      final row = [
        _escapeCsv(SakuFormatters.shortDate(tx.occurredAt)),
        _escapeCsv(tx.title),
        _escapeCsv(tx.merchant ?? '-'),
        _escapeCsv(tx.type.label),
        _escapeCsv(cat.label),
        _escapeCsv(walletName),
        tx.amount.toStringAsFixed(0),
        tx.discountAmount.toStringAsFixed(0),
        tx.isEntrusted ? 'Ya' : 'Tidak',
        tx.isFromReceipt ? 'Ya' : 'Tidak',
        _escapeCsv(tx.note ?? ''),
      ];
      buffer.writeln(row.join(','));
    }
    return buffer.toString();
  }

  static Future<ExportResult> exportCsv({
    required List<TransactionModel> transactions,
    required Map<String, WalletModel> walletsById,
    bool shareFile = true,
  }) async {
    final content = buildCsvContent(
      transactions: transactions,
      walletsById: walletsById,
    );
    final fileName = 'Rupopi_Laporan_${_timestampSlug()}.csv';
    final filePath = await _deliver(
      utf8.encode(content),
      fileName: fileName,
      mimeType: 'text/csv',
      subject: 'Laporan Keuangan Rupopi (CSV)',
      shareFile: shareFile,
    );

    return ExportResult(
      filePath: filePath,
      fileName: fileName,
      format: 'CSV',
      recordCount: transactions.length,
    );
  }

  static List<int> buildExcelBytes({
    required List<WalletModel> wallets,
    required List<TransactionModel> transactions,
    required List<SavingsGoalModel> savingsGoals,
    required List<BudgetModel> budgets,
    required List<BillDebtModel> billsDebts,
    required Map<String, double> monthlySpendByCategory,
  }) {
    final excel = Excel.createExcel();
    final defaultSheet = excel.getDefaultSheet() ?? 'Sheet1';
    excel.rename(defaultSheet, 'Ringkasan');

    final summarySheet = excel['Ringkasan'];
    final known = wallets.where((w) => w.isBalanceKnown);
    final totalBalance = known.fold<double>(0, (s, w) => s + w.balance);
    final totalSavings = savingsGoals.fold<double>(0, (s, g) => s + g.currentAmount);
    final totalVoucherSaved =
        transactions.fold<double>(0, (s, t) => s + t.discountAmount);

    summarySheet.appendRow([TextCellValue('Laporan Keuangan Rupopi'), TextCellValue('')]);
    summarySheet.appendRow([
      TextCellValue('Tanggal Export'),
      TextCellValue(SakuFormatters.shortDate(DateTime.now())),
    ]);
    summarySheet.appendRow([TextCellValue('Total Saldo Dompet'), DoubleCellValue(totalBalance)]);
    if (known.length < wallets.length) {
      summarySheet.appendRow([
        TextCellValue('Dompet yang saldonya belum diisi'),
        IntCellValue(wallets.length - known.length),
      ]);
    }
    summarySheet.appendRow([TextCellValue('Total Terkumpul Tabungan'), DoubleCellValue(totalSavings)]);
    summarySheet.appendRow([TextCellValue('Total Hemat Voucher'), DoubleCellValue(totalVoucherSaved)]);
    summarySheet.appendRow([TextCellValue('Jumlah Transaksi'), IntCellValue(transactions.length)]);
    summarySheet.appendRow([TextCellValue(''), TextCellValue('')]);
    summarySheet.appendRow([
      TextCellValue('Nama Dompet'),
      TextCellValue('Tipe'),
      TextCellValue('Nomor Akhir'),
      TextCellValue('Saldo (IDR)'),
    ]);
    for (final w in wallets) {
      summarySheet.appendRow([
        TextCellValue(w.name),
        TextCellValue(w.type.label),
        TextCellValue(w.hasSuffix ? w.accountSuffix : ''),
        w.isBalanceKnown
            ? DoubleCellValue(w.balance)
            : TextCellValue(WalletModel.unfilledLabel),
      ]);
    }

    // Sheet 2: Transaksi
    final txSheet = excel['Transaksi'];
    final walletMap = {for (final w in wallets) w.id: w.name};
    txSheet.appendRow([
      TextCellValue('Tanggal'),
      TextCellValue('Judul'),
      TextCellValue('Merchant'),
      TextCellValue('Tipe'),
      TextCellValue('Kategori'),
      TextCellValue('Dompet'),
      TextCellValue('Nominal (IDR)'),
      TextCellValue('Hemat Voucher (IDR)'),
      TextCellValue('Uang Titipan'),
      TextCellValue('Scan Struk'),
      TextCellValue('Catatan'),
    ]);
    for (final tx in transactions) {
      txSheet.appendRow([
        TextCellValue(SakuFormatters.shortDate(tx.occurredAt)),
        TextCellValue(tx.title),
        TextCellValue(tx.merchant ?? '-'),
        TextCellValue(tx.type.label),
        TextCellValue(CategoryCatalog.byId(tx.categoryId).label),
        TextCellValue(walletMap[tx.walletId] ?? tx.walletId),
        DoubleCellValue(tx.amount),
        DoubleCellValue(tx.discountAmount),
        TextCellValue(tx.isEntrusted ? 'Ya' : 'Tidak'),
        TextCellValue(tx.isFromReceipt ? 'Ya' : 'Tidak'),
        TextCellValue(tx.note ?? ''),
      ]);
    }

    // Sheet 3: Tabungan
    final savingsSheet = excel['Tabungan'];
    savingsSheet.appendRow([
      TextCellValue('Target Tabungan'),
      TextCellValue('Terkumpul (IDR)'),
      TextCellValue('Target (IDR)'),
      TextCellValue('Progres (%)'),
      TextCellValue('Tenggat'),
    ]);
    for (final g in savingsGoals) {
      savingsSheet.appendRow([
        TextCellValue(g.title),
        DoubleCellValue(g.currentAmount),
        DoubleCellValue(g.targetAmount),
        DoubleCellValue(double.parse((g.progress * 100).toStringAsFixed(1))),
        TextCellValue(g.deadline != null ? SakuFormatters.shortDate(g.deadline!) : '-'),
      ]);
    }

    // Sheet 4: Budget
    final budgetSheet = excel['Budget'];
    budgetSheet.appendRow([
      TextCellValue('Bulan'),
      TextCellValue('Kategori'),
      TextCellValue('Terpakai (IDR)'),
      TextCellValue('Limit (IDR)'),
      TextCellValue('Status'),
    ]);
    for (final b in budgets) {
      final spent = monthlySpendByCategory[b.categoryId] ?? 0;
      final health = b.evaluateHealth(spent);
      budgetSheet.appendRow([
        TextCellValue(b.monthKey),
        TextCellValue(CategoryCatalog.byId(b.categoryId).label),
        DoubleCellValue(spent),
        DoubleCellValue(b.limitAmount),
        TextCellValue(
          health == BudgetHealth.exceeded
              ? 'Melebihi Limit'
              : health == BudgetHealth.warning
                  ? 'Mendekati Limit'
                  : 'Aman',
        ),
      ]);
    }

    // Sheet 5: Tagihan & Hutang
    final billsSheet = excel['Tagihan & Hutang'];
    billsSheet.appendRow([
      TextCellValue('Jenis'),
      TextCellValue('Judul'),
      TextCellValue('Pihak Terkait'),
      TextCellValue('Total (IDR)'),
      TextCellValue('Terbayar (IDR)'),
      TextCellValue('Jatuh Tempo'),
      TextCellValue('Status'),
    ]);
    for (final item in billsDebts) {
      billsSheet.appendRow([
        TextCellValue(item.kind.label),
        TextCellValue(item.title),
        TextCellValue(item.counterparty),
        DoubleCellValue(item.amount),
        DoubleCellValue(item.paidAmount),
        TextCellValue(SakuFormatters.shortDate(item.dueDate)),
        TextCellValue(item.status.label),
      ]);
    }

    return excel.save() ?? <int>[];
  }

  static Future<ExportResult> exportExcel({
    required List<WalletModel> wallets,
    required List<TransactionModel> transactions,
    required List<SavingsGoalModel> savingsGoals,
    required List<BudgetModel> budgets,
    required List<BillDebtModel> billsDebts,
    required Map<String, double> monthlySpendByCategory,
    bool shareFile = true,
  }) async {
    final bytes = buildExcelBytes(
      wallets: wallets,
      transactions: transactions,
      savingsGoals: savingsGoals,
      budgets: budgets,
      billsDebts: billsDebts,
      monthlySpendByCategory: monthlySpendByCategory,
    );

    final fileName = 'Rupopi_Laporan_${_timestampSlug()}.xlsx';
    final filePath = await _deliver(
      bytes,
      fileName: fileName,
      mimeType:
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      subject: 'Laporan Keuangan Rupopi (Excel)',
      shareFile: shareFile,
    );

    return ExportResult(
      filePath: filePath,
      fileName: fileName,
      format: 'Excel (.xlsx)',
      recordCount: transactions.length,
    );
  }

  /// Menyimpan laporannya di HP lalu membuka lembar bagikan. Hasilnya alamat
  /// berkasnya.
  ///
  /// Browser tidak punya folder aplikasi, jadi di web berkasnya langsung
  /// dibagikan atau diunduh, dan alamatnya kosong.
  static Future<String> _deliver(
    List<int> bytes, {
    required String fileName,
    required String mimeType,
    required String subject,
    required bool shareFile,
  }) async {
    if (AppPlatform.isWeb) {
      await Share.shareXFiles([
        XFile.fromData(
          Uint8List.fromList(bytes),
          name: fileName,
          mimeType: mimeType,
        ),
      ], subject: subject);
      return '';
    }
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);
    if (shareFile) {
      await Share.shareXFiles([
        XFile(file.path, mimeType: mimeType),
      ], subject: subject);
    }
    return file.path;
  }

  static String _escapeCsv(String value) {
    final needsQuotes =
        value.contains(',') || value.contains('"') || value.contains('\n');
    if (!needsQuotes) return value;
    return '"${value.replaceAll('"', '""')}"';
  }

  static String _timestampSlug() {
    final now = DateTime.now();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    final h = now.hour.toString().padLeft(2, '0');
    final min = now.minute.toString().padLeft(2, '0');
    return '${now.year}$m${d}_$h$min';
  }
}
