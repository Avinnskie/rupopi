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
      expect(parser.parseSync('Es teh ceban', wallets: wallets).amount, 10000);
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

  final now = DateTime(2026, 12, 25, 21);
  const branded = <WalletModel>[
    WalletModel(
      id: 'bca',
      name: 'BCA',
      type: WalletType.bank,
      accountSuffix: '1',
      balance: 0,
      theme: WalletCardTheme.blue,
    ),
    WalletModel(
      id: 'gopay',
      name: 'GoPay',
      type: WalletType.ewallet,
      accountSuffix: '2',
      balance: 0,
      theme: WalletCardTheme.mint,
    ),
    WalletModel(
      id: 'tunai',
      name: 'Tunai',
      type: WalletType.cash,
      accountSuffix: '3',
      balance: 0,
      theme: WalletCardTheme.yellow,
    ),
  ];

  VoiceReading read(String text, {List<SpokenHabit> habits = const []}) =>
      parser.understand(text, wallets: branded, now: now, habits: habits);
  ParsedVoiceTransaction one(String text) => read(text).items.single;
  String many(String text) => [
    for (final i in read(text).items) '${i.title} ${i.amount.round()}',
  ].join(', ');

  group('nominal', () {
    const cases = {
      'nasi goreng dua lima ribu': 25000,
      'sepatu dua tujuh lima': 275000,
      'bayar kontrakan sejuta dua ratus': 1200000,
      'servis motor 1 juta 350': 1350000,
      'gaji tujuh juta setengah': 7500000,
      'laptop 7 koma 5 juta': 7500000,
      'laundry tiga puluh dua ribu lima ratus': 32500,
      'mie ayam 20 5000': 25000,
      'listrik 250-3500': 253500,
      'bubur ayam Rp 12.000,-': 12000,
      'cilok 7 rebu': 7000,
      'jajan gocheng': 5000,
      'bensin gocap': 50000,
      'permen 500 perak': 500,
    };
    cases.forEach((text, amount) {
      test(text, () => expect(one(text).amount, amount));
    });

    test('jumlah barang tidak ikut jadi uang', () {
      expect(one('donat 15 ribu 2 kotak').amount, 15000);
      expect(one('beli dua lima belas ribu').amount, 15000);
      expect(one('jus tiga tiga puluh ribu').amount, 30000);
      expect(one('kos bulan 12 800 ribu').amount, 800000);
      expect(one('kuota 30 GB 100 ribu').amount, 100000);
      expect(one('makan malam 2026').hasAmount, isFalse);
      expect(one('telepon 081234567890').hasAmount, isFalse);
    });

    test('tanpa kata "ribu" ditandai sebagai tebakan', () {
      final bensin = one('bensin 50 pakai gopay');
      expect(bensin.amount, 50000);
      expect(bensin.isAmountGuess, isTrue);
      expect(one('kopi dua').hasAmount, isFalse);
    });

    test('ralat, harga satuan, dan biaya tambahan', () {
      final fixed = one('kopi dua puluh ribu eh salah dua puluh lima ribu');
      expect(fixed.amount, 25000);
      expect(fixed.otherAmounts, [20000]);

      expect(one('dua kopi masing-masing 15 ribu').amount, 30000);
      expect(one('3 bakso per porsi 15 ribu').amount, 45000);
      expect(one('token listrik 100 ribu admin 2.500').amount, 102500);
      expect(
        one('belanja 80 ribu uangnya 100 ribu kembali 20 ribu').amount,
        80000,
      );
    });

    test('voucher memisahkan yang dibayar dan yang dihemat', () {
      final meal = one('makan 50 ribu pakai voucher 20 ribu');
      expect((meal.amount, meal.discountAmount), (30000, 20000));
      final shirt = one('baju dari 200 ribu jadi 150 ribu');
      expect((shirt.amount, shirt.discountAmount), (150000, 50000));
      final monthly = one('belanja bulanan 300 ribu hemat 45 ribu');
      expect((monthly.amount, monthly.discountAmount), (300000, 45000));
      expect(one('kopi 18 ribu diskon 50 persen').amount, 9000);
    });
  });

  group('beberapa transaksi dalam satu kalimat', () {
    test('dipisah menurut nominalnya', () {
      expect(many('kopi 20 ribu sama roti 15 ribu'), 'Kopi 20000, Roti 15000');
      expect(
        many('es teh lima ribu gorengan sepuluh ribu nasi uduk 12 ribu'),
        'Es Teh 5000, Gorengan 10000, Nasi Uduk 12000',
      );
      expect(
        many('20 ribu buat kopi 15 ribu buat roti'),
        'Kopi 20000, Roti 15000',
      );
    });

    test('total yang cocok tidak dihitung lagi', () {
      expect(
        many('nasi goreng 20 ribu es teh 5 ribu total 25 ribu'),
        'Nasi Goreng 20000, Es Teh 5000',
      );
      expect(one('bakso 20 ribu es teh 5 ribu total 30 ribu').amount, 30000);
    });

    test('dompet dan tanggal di ujung berlaku untuk semuanya', () {
      final items = read(
        'kemarin baju 299 ribu terus parkir 5 ribu semuanya pakai gopay',
      ).items;
      expect(items.map((i) => i.sourceWalletId), ['gopay', 'gopay']);
      expect(items.map((i) => i.occurredAt!.day), [24, 24]);
      expect(items.map((i) => i.categoryId), ['shopping', 'transport']);
    });
  });

  group('jenis transaksi', () {
    test('kata kerja pertama yang menentukan', () {
      TransactionType typeOf(String text) => one(text).type;
      const expense = TransactionType.expense;
      const income = TransactionType.income;
      expect(typeOf('bayar gaji mbak 1 juta tunai'), expense);
      expect(typeOf('makan dibayar pakai gopay 22 ribu'), expense);
      expect(typeOf('terima kasih tadi beli bubur 12 ribu'), expense);
      expect(typeOf('transfer ke mama 500 ribu pakai bca'), expense);
      expect(typeOf('top up mobile legends 50 ribu'), expense);
      expect(typeOf('dikasih ayah 200 ribu'), income);
      expect(typeOf('transfer dari ibu 1 juta ke bca'), income);
      expect(typeOf('jual hp lama 1,8 juta'), income);
      expect(typeOf('refund shopee 75 ribu'), income);
    });

    test('pindah uang antar dompet sendiri', () {
      (String?, String?) route(String text) {
        final t = one(text);
        expect(t.type, TransactionType.transfer, reason: text);
        return (t.sourceWalletId, t.destinationWalletId);
      }

      expect(route('pindahin 200 ribu dari bca ke gopay'), ('bca', 'gopay'));
      expect(route('isi gopay 75 ribu dari bca'), ('bca', 'gopay'));
      expect(route('ambil uang di atm 300 ribu'), ('bca', 'tunai'));
      expect(route('setor tunai 1 juta ke bca'), ('tunai', 'bca'));
      expect(
        one('transfer ke BCA Andi 100 ribu').type,
        TransactionType.expense,
      );
    });
  });

  group('salah dengar', () {
    test('nama dompet', () {
      for (final heard in [
        'go pay',
        'gopai',
        'GOPY',
        'gope',
        'gupay',
        'saldo gopay',
      ]) {
        final t = one('kopi 18 ribu pakai $heard');
        expect(t.sourceWalletId, 'gopay', reason: heard);
        expect(t.title, 'Kopi', reason: heard);
      }
      expect(one('buku 45 ribu pakai B C A').sourceWalletId, 'bca');
      expect(one('buku 45 ribu pakepca').sourceWalletId, 'bca');
      expect(one('soto 15 ribu bayar tunay').sourceWalletId, 'tunai');
    });

    test('nama toko', () {
      expect(one('sabun 23 ribu di alpamart').title, 'Sabun di Alfamart');
      expect(one('belanja di Indo Marat 47.300').title, 'Belanja di Indomaret');
      expect(one('makan di mekdi 58.500').categoryId, 'food');
    });

    test('dompet yang belum ada diberi tahu, bukan diam-diam ditukar', () {
      final t = one('kopi 18 ribu pakai ovo');
      expect(t.missingWallet, 'OVO');
      expect(t.sourceWalletId, 'bca');
      expect(one('beli ayam jago 150 ribu').title, 'Ayam Jago');
    });

    test('mengikuti nama dan kategori yang pernah dicatat', () {
      const habits = <SpokenHabit>[
        (title: 'Kopi Kenangan', categoryId: 'food', isIncome: false),
        (title: 'Seblak Teh Ida', categoryId: 'entertainment', isIncome: false),
        (title: 'Semester 1', categoryId: 'education', isIncome: false),
      ];
      final coffee = read('kopi tenangan 28 ribu', habits: habits).first;
      expect(coffee.title, 'Kopi Kenangan');
      final seblak = read('seblak teh ida 15 ribu', habits: habits).first;
      expect(seblak.categoryId, 'entertainment');
      final second = read('semester 2 bayar 3 juta', habits: habits).first;
      expect(second.title, isNot('Semester 1'));
    });
  });

  group('tanggal', () {
    DateTime? day(String text) {
      final t = one(text).occurredAt;
      return t == null ? null : DateTime(t.year, t.month, t.day);
    }

    test('dibaca dari kalimatnya', () {
      expect(day('beli sate 20 ribu'), isNull);
      expect(day('kemarin sore beli sate 20 ribu'), DateTime(2026, 12, 24));
      expect(day('tiga hari yang lalu servis 90 ribu'), DateTime(2026, 12, 22));
      expect(day('senin kemarin beli sayur 30 ribu'), DateTime(2026, 12, 21));
      expect(
        day('tanggal dua puluh bayar wifi 350 ribu'),
        DateTime(2026, 12, 20),
      );
      expect(day('tanggal 28 bayar kos 800 ribu'), DateTime(2026, 11, 28));
      expect(day('3 maret beli buku 60 ribu'), DateTime(2026, 3, 3));
      expect(day('minggu lalu kursus 400 ribu'), DateTime(2026, 12, 18));
    });

    test('jam tidak dibaca sebagai uang', () {
      final t = one('sarapan bubur 15 ribu jam 7 pagi');
      expect(t.amount, 15000);
      expect(t.occurredAt, DateTime(2026, 12, 25, 7));
      expect(t.title, 'Sarapan Bubur');
    });
  });

  group('beberapa kemungkinan dari ponsel', () {
    VoiceReading hear(List<String> heard) =>
        parser.hear(heard, wallets: branded, now: now);

    test('yang paling masuk akal dipilih walau bukan yang pertama', () {
      final reading = hear([
        'kopi kenangan dua puluh lapan ribut',
        'kopi kenangan 28 ribu',
      ]);
      expect(reading.first.amount, 28000);
      final wallet = hear([
        'makan 25 ribu pakai gapapa',
        'makan 25 ribu pakai gopay',
      ]);
      expect(wallet.transcript, 'makan 25 ribu pakai gopay');
    });

    test('nominal lain disimpan sebagai pilihan', () {
      final reading = hear([
        'bakso 15 ribu',
        'bakso 50 ribu',
        'bakso 15 ribu ya',
      ]);
      expect(reading.first.amount, 15000);
      expect(reading.first.otherAmounts, [50000]);
    });
  });

  group('ucapan susulan', () {
    VoiceReading then(String first, String next) =>
        parser.followUp(read(first), read(next), wallets: branded, now: now);

    test('melengkapi yang belum disebut', () {
      final t = then('kopi kenangan', 'dua puluh delapan ribu').items.single;
      expect((t.title, t.amount), ('Kopi Kenangan', 28000));
    });

    test('membetulkan nominal, dompet, atau tanggalnya saja', () {
      final amount = then('bakso 20 ribu tunai', 'bukan, 25 ribu').items.single;
      expect(
        (amount.title, amount.amount, amount.sourceWalletId),
        ('Bakso', 25000, 'tunai'),
      );
      final wallet = then('bakso 20 ribu', 'pakai gopay').items.single;
      expect((wallet.amount, wallet.sourceWalletId), (20000, 'gopay'));
      final date = then('bakso 20 ribu', 'kemarin').items.single;
      expect(date.occurredAt!.day, 24);
    });

    test('kalimat baru yang lengkap menggantikan yang lama', () {
      final t = then('bakso 20 ribu', 'bensin 50 ribu').items.single;
      expect((t.title, t.amount), ('Bensin', 50000));
    });
  });
}
