import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuflow/src/data/demo_seed_data.dart';
import 'package:sakuflow/src/lib/calculator_math.dart';
import 'package:sakuflow/src/lib/formatters.dart';
import 'package:sakuflow/src/lib/report_exporter.dart';

void main() {
  group('CalculatorMath', () {
    test('evaluates operator precedence and chained expressions', () {
      expect(CalculatorMath.evaluate('143000×2'), 286000);
      expect(CalculatorMath.evaluate('50000+25000×2'), 100000);
      expect(CalculatorMath.evaluate('100000÷4'), 25000);
      expect(CalculatorMath.evaluate('75000−15000'), 60000);
      expect(CalculatorMath.evaluate('150000+'), 150000);
    });
  });

  group('ReportExporter', () {
    test('builds valid CSV and multi-sheet Excel bytes from finance snapshot', () {
      final snapshot = DemoSeedData.createInitialSnapshot();
      final walletsById = {for (final w in snapshot.wallets) w.id: w};

      final csv = ReportExporter.buildCsvContent(
        transactions: snapshot.transactions,
        walletsById: walletsById,
      );
      expect(csv, contains('Tanggal,Judul,Merchant'));
      expect(csv, contains('Indomaret Point'));

      final excelBytes = ReportExporter.buildExcelBytes(
        wallets: snapshot.wallets,
        transactions: snapshot.transactions,
        savingsGoals: snapshot.savingsGoals,
        budgets: snapshot.budgets,
        billsDebts: snapshot.billsDebts,
        monthlySpendByCategory: const {'groceries': 1023500},
      );
      // Valid ZIP/XLSX magic signature: PK\x03\x04
      expect(excelBytes.length, greaterThan(1000));
      expect(excelBytes[0], 0x50);
      expect(excelBytes[1], 0x4B);
    });
  });

  group('RupiahInputFormatter', () {
    const formatter = RupiahInputFormatter();
    const signedFormatter = RupiahInputFormatter(allowNegative: true);

    test('formats typed digits with Indonesian thousand dots', () {
      var val = const TextEditingValue(text: '');
      for (final digit in ['5', '0', '0', '0', '0', '0', '0']) {
        final nextRaw = val.text + digit;
        val = formatter.formatEditUpdate(
          val,
          TextEditingValue(
            text: nextRaw,
            selection: TextSelection.collapsed(offset: nextRaw.length),
          ),
        );
      }
      expect(val.text, '5.000.000');
      expect(val.selection.baseOffset, 9);
      expect(SakuFormatters.parseRupiahInput(val.text), 5000000);
    });

    test('preserves cursor on middle insert and backspace across dots', () {
      const oldVal = TextEditingValue(
        text: '15.000',
        selection: TextSelection.collapsed(offset: 3),
      );
      // Backspace over the dot at index 2 removes digit '5' too -> "1.000"
      final afterBackspace = formatter.formatEditUpdate(
        oldVal,
        const TextEditingValue(
          text: '15000',
          selection: TextSelection.collapsed(offset: 2),
        ),
      );
      expect(afterBackspace.text, '1.000');
      expect(afterBackspace.selection.baseOffset, 1);

      // Middle insert "2" after "5." -> "52.000" with cursor after "52"
      final afterInsert = formatter.formatEditUpdate(
        const TextEditingValue(
          text: '5.000',
          selection: TextSelection.collapsed(offset: 2),
        ),
        const TextEditingValue(
          text: '5.2000',
          selection: TextSelection.collapsed(offset: 3),
        ),
      );
      expect(afterInsert.text, '52.000');
      expect(afterInsert.selection.baseOffset, 2);
    });

    test('handles leading zeros, negative values, and calculator expressions', () {
      final stripped = formatter.formatEditUpdate(
        const TextEditingValue(text: '0'),
        const TextEditingValue(
          text: '05',
          selection: TextSelection.collapsed(offset: 2),
        ),
      );
      expect(stripped.text, '5');

      final neg = signedFormatter.formatEditUpdate(
        const TextEditingValue(text: ''),
        const TextEditingValue(
          text: '-50999',
          selection: TextSelection.collapsed(offset: 6),
        ),
      );
      expect(neg.text, '-50.999');
      expect(
        SakuFormatters.parseRupiahInput(neg.text, allowNegative: true),
        -50999,
      );
      expect(
        SakuFormatters.formatCalculatorExpression('50000+25000×2'),
        '50.000+25.000×2',
      );
    });
  });
}
