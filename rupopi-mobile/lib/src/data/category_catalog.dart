import 'package:flutter/material.dart';
import 'package:sakuflow/src/lib/rupopi_assets.dart';

class FinanceCategory {
  const FinanceCategory({
    required this.id,
    required this.label,
    required this.icon,
    required this.color,
    required this.isIncome,
    this.assetPath,
    this.keywords = const [],
  });

  final String id;
  final String label;
  final IconData icon;
  final Color color;
  final bool isIncome;
  final String? assetPath;
  final List<String> keywords;
}

class CategoryCatalog {
  CategoryCatalog._();

  /// Sepasang kategori untuk driver ojol: hasil narik dan modalnya. Dipisah
  /// dari Transportasi supaya bensin narik tidak tercampur bensin pribadi.
  static const String rideIncomeId = 'ride_income';
  static const String rideCostId = 'ride_cost';

  static const List<FinanceCategory> expenseCategories = [
    FinanceCategory(
      id: 'food',
      label: 'Makanan & Minuman',
      icon: Icons.restaurant_rounded,
      color: Color(0xFFE07843),
      isIncome: false,
      assetPath: RupopiAssets.catMakan,
      keywords: [
        'kopi', 'coffee', 'cafe', 'resto', 'warung', 'warteg', 'bakso', 'mie',
        'nasi', 'ayam', 'starbucks', 'kenangan', 'fore', 'janji jiwa', 'mcd',
        'kfc', 'hokben', 'mixue', 'chatime', 'boba', 'makan', 'minum', 'snack',
        'roti', 'bakery', 'gofood', 'grabfood', 'shopeefood', 'solaria',
      ],
    ),
    FinanceCategory(
      id: 'groceries',
      label: 'Belanja Harian',
      icon: Icons.shopping_bag_rounded,
      color: Color(0xFF3572C6),
      isIncome: false,
      assetPath: RupopiAssets.catBelanja,
      keywords: [
        'indomaret', 'alfamart', 'alfamidi', 'superindo', 'hypermart', 'transmart',
        'lotte', 'carrefour', 'hero', 'ranch market', 'minimarket', 'mart',
        'sabun', 'shampoo', 'beras', 'minyak', 'gula', 'telur', 'susu', 'indomie',
        'aqua', 'le minerale', 'tissue', 'detergen', 'supermarket', 'toko',
        'sembako', 'kelontong', 'pasar', 'warung sembako',
      ],
    ),
    FinanceCategory(
      id: 'transport',
      label: 'Transportasi',
      icon: Icons.directions_car_rounded,
      color: Color(0xFF22A884),
      isIncome: false,
      assetPath: RupopiAssets.catTravel,
      keywords: [
        'pertamina', 'spbu', 'shell', 'bp', 'pertalite', 'pertamax', 'bensin',
        'bbm', 'parkir', 'tol', 'grab', 'gojek', 'maxim', 'bluebird', 'kai',
        'kereta', 'mrt', 'transjakarta', 'ojek', 'bengkel', 'servis',
      ],
    ),
    FinanceCategory(
      id: 'bills',
      label: 'Tagihan & Utilitas',
      icon: Icons.receipt_long_rounded,
      color: Color(0xFFFFC546),
      isIncome: false,
      assetPath: RupopiAssets.featTagihan,
      keywords: [
        'pln', 'listrik', 'token', 'pdam', 'air', 'wifi', 'indihome', 'biznet',
        'firstmedia', 'telkomsel', 'xl', 'indosat', 'pulsa', 'paket data',
        'bpjs', 'asuransi', 'kos', 'kontrakan', 'sewa', 'iuran',
      ],
    ),
    FinanceCategory(
      id: 'health',
      label: 'Kesehatan',
      icon: Icons.medical_services_rounded,
      color: Color(0xFFD9486A),
      isIncome: false,
      assetPath: RupopiAssets.featSisaAman,
      keywords: [
        'apotek', 'kimia farma', 'k24', 'guardian', 'watson', 'klinik', 'rs',
        'rumah sakit', 'dokter', 'obat', 'vitamin', 'paracetamol', 'lab', 'dental',
      ],
    ),
    FinanceCategory(
      id: 'entertainment',
      label: 'Hiburan & Langganan',
      icon: Icons.movie_rounded,
      color: Color(0xFF6B4CC4),
      isIncome: false,
      assetPath: RupopiAssets.catHiburan,
      keywords: [
        'netflix', 'spotify', 'youtube', 'disney', 'xxi', 'cgv', 'bioskop',
        'apple', 'icloud', 'steam', 'playstation', 'game', 'konser', 'tiket',
      ],
    ),
    FinanceCategory(
      id: 'shopping',
      label: 'Belanja & Gaya Hidup',
      icon: Icons.checkroom_rounded,
      color: Color(0xFFC9579B),
      isIncome: false,
      assetPath: RupopiAssets.catBelanja,
      keywords: [
        'tokopedia', 'shopee', 'lazada', 'blibli', 'uniqlo', 'zara', 'h&m',
        'sepatu', 'baju', 'elektronik', 'gadget', 'erafone', 'ibox', 'ace', 'ikea',
        'mr.d.i.y', 'mr.diy', 'mr diy', 'miniso', 'kkv',
      ],
    ),
    FinanceCategory(
      id: 'education',
      label: 'Pendidikan',
      icon: Icons.school_rounded,
      color: Color(0xFF2BA6DE),
      isIncome: false,
      assetPath: RupopiAssets.featCatat,
      keywords: [
        'gramedia', 'buku', 'kursus', 'udemy', 'coursera', 'kampus', 'spp',
        'alat tulis', 'fotokopi',
      ],
    ),
    FinanceCategory(
      id: 'savings_out',
      label: 'Tabungan',
      icon: Icons.savings_rounded,
      color: Color(0xFF1D9258),
      isIncome: false,
      assetPath: RupopiAssets.catTabungan,
      keywords: ['tabungan', 'nabung', 'deposito', 'reksadana', 'emas'],
    ),
    FinanceCategory(
      id: rideCostId,
      label: 'Modal Ojol',
      icon: Icons.two_wheeler_rounded,
      color: Color(0xFF1B7F8C),
      isIncome: false,
      keywords: [
        'modal narik', 'modal ojol', 'saldo driver', 'top up driver',
        'potongan aplikasi', 'setoran motor', 'sewa motor', 'jaket ojol',
        'atribut driver',
      ],
    ),
    FinanceCategory(
      id: 'other_expense',
      label: 'Lainnya',
      icon: Icons.category_rounded,
      color: Color(0xFF776E7E),
      isIncome: false,
      assetPath: RupopiAssets.catBelanja,
    ),
  ];

  static const List<FinanceCategory> incomeCategories = [
    FinanceCategory(
      id: 'salary',
      label: 'Gaji & Honor',
      icon: Icons.account_balance_wallet_rounded,
      color: Color(0xFF1D9258),
      isIncome: true,
      assetPath: RupopiAssets.catGaji,
    ),
    FinanceCategory(
      id: 'freelance',
      label: 'Freelance & Proyek',
      icon: Icons.work_rounded,
      color: Color(0xFF3DBE8B),
      isIncome: true,
      assetPath: RupopiAssets.catGaji,
    ),
    FinanceCategory(
      id: 'investment',
      label: 'Investasi & Dividen',
      icon: Icons.trending_up_rounded,
      color: Color(0xFF3572C6),
      isIncome: true,
      assetPath: RupopiAssets.catTabungan,
    ),
    FinanceCategory(
      id: 'bonus',
      label: 'Bonus & Cashback',
      icon: Icons.card_giftcard_rounded,
      color: Color(0xFFFFC546),
      isIncome: true,
      assetPath: RupopiAssets.catGaji,
    ),
    FinanceCategory(
      id: rideIncomeId,
      label: 'Narik Ojol',
      icon: Icons.two_wheeler_rounded,
      color: Color(0xFF1B7F8C),
      isIncome: true,
    ),
    FinanceCategory(
      id: 'other_income',
      label: 'Pemasukan Lain',
      icon: Icons.add_circle_rounded,
      color: Color(0xFF22A884),
      isIncome: true,
      assetPath: RupopiAssets.catGaji,
    ),
  ];

  static List<FinanceCategory> get all => [
        ...expenseCategories,
        ...incomeCategories,
      ];

  static FinanceCategory byId(String id) {
    for (final cat in all) {
      if (cat.id == id) return cat;
    }
    return expenseCategories.last;
  }

  static String inferCategoryFromText(String rawText, {String? merchant}) {
    final normalizedMerchant = (merchant ?? '').toLowerCase();
    if (normalizedMerchant.isNotEmpty) {
      String? bestMerchantCat;
      var bestMerchantScore = 0;
      for (final cat in expenseCategories) {
        var score = 0;
        for (final kw in cat.keywords) {
          if (normalizedMerchant.contains(kw)) {
            score += kw.length;
          }
        }
        if (score > bestMerchantScore) {
          bestMerchantScore = score;
          bestMerchantCat = cat.id;
        }
      }
      if (bestMerchantCat != null) return bestMerchantCat;
    }

    final normalized = rawText.toLowerCase();
    String bestCategory = 'groceries';
    var bestScore = 0;

    for (final cat in expenseCategories) {
      var score = 0;
      for (final kw in cat.keywords) {
        if (normalized.contains(kw)) {
          score += 1;
        }
      }
      if (score > bestScore) {
        bestScore = score;
        bestCategory = cat.id;
      }
    }
    return bestCategory;
  }
}
