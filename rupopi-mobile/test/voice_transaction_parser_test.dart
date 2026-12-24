import 'package:flutter_test/flutter_test.dart';
import 'package:sakuflow/src/data/transaction_model.dart';
import 'package:sakuflow/src/data/wallet_model.dart';
import 'package:sakuflow/src/lib/voice_transaction_parser.dart';

void main() {
  const parser = LocalIndonesianVoiceParser();

  const wallets = <WalletModel>[
    WalletModel(
      id: 'w_bank',
      name: 'Rekening Utama',
      type: WalletType.bank,
      accountSuffix: '0001',
      balance: 5000000,
      theme: WalletCardTheme.yellow,
    ),
    WalletModel(
      id: 'w_ewallet',
      name: 'E-Wallet',
      type: WalletType.ewallet,
      accountSuffix: '0002',
      balance: 250000,
      theme: WalletCardTheme.mint,
    ),
    WalletModel(
      id: 'w_cash',
      name: 'Dompet Tunai',
      type: WalletType.cash,
      accountSuffix: 'CASH',
      balance: 150000,
      theme: WalletCardTheme.blue,
    ),
  ];

  group('LocalIndonesianVoiceParser', () {
    test('parses shorthand rb + e-wallet expense', () {
      final result = parser.parseSync(
        'Beli kopi kenangan 28rb pakai e-wallet',
        wallets: wallets,
      );

      expect(result.type, TransactionType.expense);
      expect(result.amount, 28000);
      expect(result.title, 'Kopi Kenangan');
      expect(result.categoryId, 'food');
      expect(result.sourceWalletId, 'w_ewallet');
    });

    test('parses spoken Indonesian numerals and cash wallet', () {
      final result = parser.parseSync(
        'Makan siang nasi padang tiga puluh lima ribu tunai',
        wallets: wallets,
      );

      expect(result.type, TransactionType.expense);
      expect(result.amount, 35000);
      expect(result.title, 'Makan Siang Nasi Padang');
      expect(result.categoryId, 'food');
      expect(result.sourceWalletId, 'w_cash');
    });

    test('parses complex million + hundred thousand spoken numbers', () {
      final result = parser.parseSync(
        'Bayar kos satu juta dua ratus lima puluh ribu lewat rekening',
        wallets: wallets,
      );

      expect(result.type, TransactionType.expense);
      expect(result.amount, 1250000);
      expect(result.title, 'Kos');
      expect(result.categoryId, 'bills');
      expect(result.sourceWalletId, 'w_bank');
    });

    test('parses fractional juta phrases (setengah juta & 1,5 juta)', () {
      final half = parser.parseSync(
        'Beli helm setengah juta',
        wallets: wallets,
      );
      expect(half.amount, 500000);
      expect(half.title, 'Helm');
      expect(half.categoryId, 'shopping');

      final decimal = parser.parseSync(
        'Beli sepatu 1,5 juta pakai BCA',
        wallets: wallets,
      );
      expect(decimal.amount, 1500000);
      expect(decimal.title, 'Sepatu');
      expect(decimal.sourceWalletId, 'w_bank');
    });

    test('parses Indonesian slang (goceng, ceban, goban, cepek)', () {
      expect(
        parser.parseSync('Parkir goceng tunai', wallets: wallets).amount,
        5000,
      );
      expect(
        parser.parseSync('Es teh ceban', wallets: wallets).amount,
        10000,
      );
      expect(
        parser.parseSync('Bensin goban cash', wallets: wallets).amount,
        50000,
      );
      expect(
        parser.parseSync('Belanja indomaret cepek', wallets: wallets).amount,
        100000,
      );
      expect(
        parser.parseSync('Belanja cepek ribu', wallets: wallets).amount,
        100000,
      );
      expect(
        parser.parseSync('Servis motor gopek ribu', wallets: wallets).amount,
        500000,
      );
    });

    test('ignores small item counts when larger price exists', () {
      final result = parser.parseSync(
        'Beli 2 kopi susu 44rb pakai QRIS',
        wallets: wallets,
      );

      expect(result.amount, 44000);
      expect(result.title, '2 Kopi Susu');
      expect(result.categoryId, 'food');
      expect(result.sourceWalletId, 'w_ewallet');
    });

    test('detects Top Up from cash to e-wallet cleanly', () {
      final result = parser.parseSync(
        'Top up DANA 100rb dari tunai',
        wallets: wallets,
      );

      expect(result.type, TransactionType.transfer);
      expect(result.isTopUp, isTrue);
      expect(result.amount, 100000);
      expect(result.sourceWalletId, 'w_cash');
      expect(result.destinationWalletId, 'w_ewallet');
      expect(result.title, 'Top Up DANA');
    });

    test('detects income phrases and income category', () {
      final result = parser.parseSync(
        'Gaji 5 juta masuk rekening utama',
        wallets: wallets,
      );

      expect(result.type, TransactionType.income);
      expect(result.amount, 5000000);
      expect(result.categoryId, 'salary');
      expect(result.sourceWalletId, 'w_bank');
    });

    test('distinguishes grab food from transport grab', () {
      final food = parser.parseSync(
        'Grab food ayam geprek 32.500',
        wallets: wallets,
      );
      expect(food.categoryId, 'food');
      expect(food.amount, 32500);

      final ride = parser.parseSync(
        'Grab bike ke kantor 18rb',
        wallets: wallets,
      );
      expect(ride.categoryId, 'transport');
      expect(ride.amount, 18000);
    });
  });
}
