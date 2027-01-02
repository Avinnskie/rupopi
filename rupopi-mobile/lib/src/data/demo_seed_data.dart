import 'bill_debt_model.dart';
import 'budget_model.dart';
import 'entrusted_fund_model.dart';
import 'planned_purchase_model.dart';
import 'savings_goal_model.dart';
import 'transaction_model.dart';
import 'wallet_model.dart';

class FinanceSnapshot {
  const FinanceSnapshot({
    required this.wallets,
    required this.transactions,
    required this.savingsGoals,
    required this.budgets,
    required this.billsDebts,
    this.entrustedFunds = const [],
    this.plannedPurchases = const [],
  });

  final List<WalletModel> wallets;
  final List<TransactionModel> transactions;
  final List<SavingsGoalModel> savingsGoals;
  final List<BudgetModel> budgets;
  final List<BillDebtModel> billsDebts;
  final List<EntrustedFundModel> entrustedFunds;
  final List<PlannedPurchaseModel> plannedPurchases;
}

class DemoSeedData {
  DemoSeedData._();

  static String currentMonthKey([DateTime? reference]) {
    final now = reference ?? DateTime.now();
    final month = now.month.toString().padLeft(2, '0');
    return '${now.year}-$month';
  }

  static FinanceSnapshot createInitialSnapshot() {
    final now = DateTime.now();
    final monthKey = currentMonthKey(now);

    const wBca = '11111111-1111-4111-8111-111111111101';
    const wGopay = '11111111-1111-4111-8111-111111111102';
    const wJago = '11111111-1111-4111-8111-111111111103';
    const wCash = '11111111-1111-4111-8111-111111111104';

    final wallets = [
      const WalletModel(
        id: wBca,
        name: 'BCA Utama',
        type: WalletType.bank,
        accountSuffix: '7642',
        balance: 14250000,
        theme: WalletCardTheme.yellow,
        sortOrder: 0,
      ),
      const WalletModel(
        id: wGopay,
        name: 'GoPay Harian',
        type: WalletType.ewallet,
        accountSuffix: '5123',
        balance: 2185000,
        theme: WalletCardTheme.mint,
        sortOrder: 1,
      ),
      const WalletModel(
        id: wJago,
        name: 'Bank Jago Pocket',
        type: WalletType.bank,
        accountSuffix: '3413',
        balance: 6420000,
        theme: WalletCardTheme.blue,
        sortOrder: 2,
      ),
      const WalletModel(
        id: wCash,
        name: 'Dompet Tunai',
        type: WalletType.cash,
        accountSuffix: 'CASH',
        balance: 845000,
        theme: WalletCardTheme.coral,
        sortOrder: 3,
      ),
    ];

    final transactions = [
      TransactionModel(
        id: '22222222-2222-4222-8222-222222222201',
        walletId: wGopay,
        title: 'Indomaret Point',
        merchant: 'Indomaret Point',
        categoryId: 'groceries',
        type: TransactionType.expense,
        amount: 143500,
        discountAmount: 5000,
        note: 'Scan struk belanja mingguan (Diskon Member Rp5.000)',
        occurredAt: now.subtract(const Duration(hours: 3)),
        isFromReceipt: true,
        receiptItems: const [
          ReceiptLineItem(name: 'Susu Ultra 1L', quantity: 2, price: 38000),
          ReceiptLineItem(
            name: 'Indomie Goreng 5pcs',
            quantity: 1,
            price: 16500,
          ),
          ReceiptLineItem(name: 'Minyak Goreng 2L', quantity: 1, price: 39000),
          ReceiptLineItem(name: 'Telur Omega 10pcs', quantity: 1, price: 32000),
          ReceiptLineItem(
            name: 'Roti Tawar Sari Roti',
            quantity: 1,
            price: 23000,
          ),
        ],
      ),
      TransactionModel(
        id: '22222222-2222-4222-8222-222222222202',
        walletId: wGopay,
        title: 'Kopi Kenangan',
        merchant: 'Kopi Kenangan',
        categoryId: 'food',
        type: TransactionType.expense,
        amount: 54000,
        discountAmount: 18000,
        note: 'Kopi Kenangan Mantan + Croissant (Voucher promo)',
        occurredAt: now.subtract(const Duration(hours: 9)),
        isFromReceipt: true,
      ),
      TransactionModel(
        id: '22222222-2222-4222-8222-222222222203',
        walletId: wBca,
        title: 'Gaji Bulanan',
        merchant: 'PT Teknologi Nusantara',
        categoryId: 'salary',
        type: TransactionType.income,
        amount: 12500000,
        note: 'Payroll bulan ini',
        occurredAt: DateTime(now.year, now.month, 1, 9, 15),
      ),
      TransactionModel(
        id: '22222222-2222-4222-8222-222222222204',
        walletId: wJago,
        title: 'Setor Dana Darurat',
        merchant: 'Target Tabungan',
        categoryId: 'savings_out',
        type: TransactionType.savings,
        amount: 2000000,
        note: 'Alokasi rutin bulanan',
        occurredAt: now.subtract(const Duration(days: 2)),
      ),
      TransactionModel(
        id: '22222222-2222-4222-8222-222222222205',
        walletId: wBca,
        title: 'Pertamina SPBU',
        merchant: 'SPBU Pertamina',
        categoryId: 'transport',
        type: TransactionType.expense,
        amount: 250000,
        note: 'Pertamax full tank',
        occurredAt: now.subtract(const Duration(days: 3)),
      ),
      TransactionModel(
        id: '22222222-2222-4222-8222-222222222206',
        walletId: wBca,
        title: 'Superindo Belanja Bulanan',
        merchant: 'Superindo',
        categoryId: 'groceries',
        type: TransactionType.expense,
        amount: 875000,
        note: 'Kebutuhan dapur & rumah',
        occurredAt: now.subtract(const Duration(days: 4)),
        isFromReceipt: true,
      ),
      TransactionModel(
        id: '22222222-2222-4222-8222-222222222207',
        walletId: wGopay,
        title: 'Apple iCloud & Spotify',
        merchant: 'Apple / Spotify',
        categoryId: 'entertainment',
        type: TransactionType.expense,
        amount: 159000,
        note: 'Langganan bulanan',
        occurredAt: now.subtract(const Duration(days: 5)),
      ),
      TransactionModel(
        id: '22222222-2222-4222-8222-222222222208',
        walletId: wCash,
        title: 'Makan Siang & Warteg',
        merchant: 'Warteg Bahari',
        categoryId: 'food',
        type: TransactionType.expense,
        amount: 420000,
        note: 'Rekap makan siang pekan ini',
        occurredAt: now.subtract(const Duration(days: 6)),
      ),
      TransactionModel(
        id: '22222222-2222-4222-8222-222222222209',
        walletId: wBca,
        title: 'Proyek Desain UI Freelance',
        merchant: 'Klien Studio',
        categoryId: 'freelance',
        type: TransactionType.income,
        amount: 3200000,
        note: 'Termin pelunasan desain',
        occurredAt: now.subtract(const Duration(days: 7)),
      ),
      TransactionModel(
        id: '22222222-2222-4222-8222-222222222210',
        walletId: wBca,
        title: 'Apotek Kimia Farma',
        merchant: 'Kimia Farma',
        categoryId: 'health',
        type: TransactionType.expense,
        amount: 185000,
        note: 'Vitamin & obat flu',
        occurredAt: now.subtract(const Duration(days: 8)),
      ),
      // Historical transactions for previous months analytics chart
      TransactionModel(
        id: '22222222-2222-4222-8222-222222222211',
        walletId: wBca,
        title: 'Gaji Bulan Lalu',
        merchant: 'PT Teknologi Nusantara',
        categoryId: 'salary',
        type: TransactionType.income,
        amount: 12500000,
        occurredAt: DateTime(now.year, now.month - 1, 2, 10),
      ),
      TransactionModel(
        id: '22222222-2222-4222-8222-222222222212',
        walletId: wBca,
        title: 'Pengeluaran Operasional',
        merchant: 'Rekap Bulanan',
        categoryId: 'groceries',
        type: TransactionType.expense,
        amount: 5400000,
        occurredAt: DateTime(now.year, now.month - 1, 16, 15),
      ),
      TransactionModel(
        id: '22222222-2222-4222-8222-222222222213',
        walletId: wBca,
        title: 'Gaji & Proyek',
        merchant: 'PT Teknologi Nusantara',
        categoryId: 'salary',
        type: TransactionType.income,
        amount: 14100000,
        occurredAt: DateTime(now.year, now.month - 2, 2, 10),
      ),
      TransactionModel(
        id: '22222222-2222-4222-8222-222222222214',
        walletId: wGopay,
        title: 'Belanja & Tagihan',
        merchant: 'Rekap Bulanan',
        categoryId: 'bills',
        type: TransactionType.expense,
        amount: 6200000,
        occurredAt: DateTime(now.year, now.month - 2, 18, 12),
      ),
      TransactionModel(
        id: '22222222-2222-4222-8222-222222222215',
        walletId: wBca,
        title: 'Gaji Bulanan',
        merchant: 'PT Teknologi Nusantara',
        categoryId: 'salary',
        type: TransactionType.income,
        amount: 12500000,
        occurredAt: DateTime(now.year, now.month - 3, 2, 10),
      ),
      TransactionModel(
        id: '22222222-2222-4222-8222-222222222216',
        walletId: wBca,
        title: 'Belanja & Makan',
        merchant: 'Rekap Bulanan',
        categoryId: 'food',
        type: TransactionType.expense,
        amount: 4950000,
        occurredAt: DateTime(now.year, now.month - 3, 20, 18),
      ),
    ];

    final savingsGoals = [
      SavingsGoalModel(
        id: '33333333-3333-4333-8333-333333333301',
        title: 'Dana Darurat 6 Bulan',
        targetAmount: 30000000,
        currentAmount: 21500000,
        deadline: DateTime(now.year + 1, 6, 1),
        colorHex: '#3DBE8B',
        iconKey: 'shield',
        note: 'Prioritas utama keamanan finansial',
        contributions: [
          SavingsContribution(
            id: '44444444-4444-4444-8444-444444444401',
            goalId: '33333333-3333-4333-8333-333333333301',
            walletId: wJago,
            amount: 2000000,
            note: 'Setoran rutin bulan ini',
            contributedAt: now.subtract(const Duration(days: 2)),
          ),
          SavingsContribution(
            id: '44444444-4444-4444-8444-444444444402',
            goalId: '33333333-3333-4333-8333-333333333301',
            walletId: wBca,
            amount: 2500000,
            note: 'Bonus proyek',
            contributedAt: now.subtract(const Duration(days: 31)),
          ),
        ],
      ),
      SavingsGoalModel(
        id: '33333333-3333-4333-8333-333333333302',
        title: 'Liburan Jepang Autumn',
        targetAmount: 22000000,
        currentAmount: 9800000,
        deadline: DateTime(now.year + 1, 10, 15),
        colorHex: '#FFC546',
        iconKey: 'flight',
        note: 'Tiket PP, JR Pass, dan hotel Tokyo-Kyoto',
        contributions: [
          SavingsContribution(
            id: '44444444-4444-4444-8444-444444444403',
            goalId: '33333333-3333-4333-8333-333333333302',
            walletId: wBca,
            amount: 1500000,
            note: 'Tabungan bulanan',
            contributedAt: now.subtract(const Duration(days: 12)),
          ),
        ],
      ),
      SavingsGoalModel(
        id: '33333333-3333-4333-8333-333333333303',
        title: 'Upgrade MacBook Kerja',
        targetAmount: 25000000,
        currentAmount: 18250000,
        deadline: DateTime(now.year + 1, 3, 20),
        colorHex: '#41CAFA',
        iconKey: 'laptop',
        note: 'Tabungan dari penghasilan freelance',
      ),
    ];

    final budgets = [
      BudgetModel(
        id: '55555555-5555-4555-8555-555555555501',
        categoryId: 'groceries',
        monthKey: monthKey,
        limitAmount: 1200000,
        warningThreshold: 0.80,
      ),
      BudgetModel(
        id: '55555555-5555-4555-8555-555555555502',
        categoryId: 'food',
        monthKey: monthKey,
        limitAmount: 1500000,
        warningThreshold: 0.80,
      ),
      BudgetModel(
        id: '55555555-5555-4555-8555-555555555503',
        categoryId: 'transport',
        monthKey: monthKey,
        limitAmount: 600000,
        warningThreshold: 0.80,
      ),
      BudgetModel(
        id: '55555555-5555-4555-8555-555555555504',
        categoryId: 'entertainment',
        monthKey: monthKey,
        limitAmount: 250000,
        warningThreshold: 0.75,
      ),
    ];

    final billsDebts = [
      BillDebtModel(
        id: '66666666-6666-4666-8666-666666666601',
        kind: BillDebtKind.bill,
        title: 'Internet Fiber WiFi',
        counterparty: 'Biznet Home',
        categoryId: 'bills',
        amount: 375000,
        dueDate: now.add(const Duration(days: 3)),
        isRecurring: true,
        recurrenceDay: 15,
        note: 'Tagihan bulanan paket 100Mbps',
      ),
      BillDebtModel(
        id: '66666666-6666-4666-8666-666666666602',
        kind: BillDebtKind.bill,
        title: 'Listrik PLN Pascabayar',
        counterparty: 'PLN',
        categoryId: 'bills',
        amount: 465000,
        dueDate: now.add(const Duration(days: 6)),
        isRecurring: true,
        recurrenceDay: 20,
      ),
      BillDebtModel(
        id: '66666666-6666-4666-8666-666666666603',
        kind: BillDebtKind.debt,
        title: 'Patungan Sewa Villa',
        counterparty: 'Raka Pratama',
        categoryId: 'other_expense',
        amount: 650000,
        paidAmount: 200000,
        dueDate: now.add(const Duration(days: 5)),
        status: SettlementStatus.partial,
        note: 'Sisa patungan liburan kantor',
      ),
      BillDebtModel(
        id: '66666666-6666-4666-8666-666666666604',
        kind: BillDebtKind.receivable,
        title: 'Talangan Tiket Konser',
        counterparty: 'Dina Lestari',
        categoryId: 'other_income',
        amount: 1250000,
        paidAmount: 0,
        dueDate: now.add(const Duration(days: 10)),
        note: 'Transfer saat gajian',
      ),
    ];

    final entrustedFunds = [
      EntrustedFundModel(
        id: '77777777-7777-4777-8777-777777777701',
        walletId: wBca,
        title: 'Patungan Kos Bersama',
        ownerName: 'Raka & Dimas',
        purpose: EntrustedPurpose.sharedBill,
        amount: 180000,
        releasedAmount: 0,
        isSettled: false,
        note: 'Titipan iuran listrik & air kos bulan ini',
        createdAt: now.subtract(const Duration(days: 1)),
      ),
    ];

    final plannedPurchases = [
      PlannedPurchaseModel(
        id: '88888888-8888-4888-8888-888888888801',
        title: 'Headset Bluetooth Kerja',
        categoryId: 'shopping',
        price: 320000,
        alternativePrice: 185000,
        reviewDate: DateTime(now.year, now.month + 1, 1),
        status: PlannedPurchaseStatus.saved,
        note: 'Ditinjau lagi saat kiriman masuk',
        createdAt: now.subtract(const Duration(days: 2)),
      ),
    ];

    return FinanceSnapshot(
      wallets: wallets,
      transactions: transactions,
      savingsGoals: savingsGoals,
      budgets: budgets,
      billsDebts: billsDebts,
      entrustedFunds: entrustedFunds,
      plannedPurchases: plannedPurchases,
    );
  }
}
