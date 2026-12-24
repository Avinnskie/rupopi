import 'finance_planner_engine.dart';

/// Jawaban Rupi untuk pertanyaan "boleh beli nggak?".
enum PurchaseVerdict { boleh, pikirLagi, cariMurah, tunggu }

extension PurchaseVerdictX on PurchaseVerdict {
  /// Judul singkat yang tampil di aplikasi dan di kartu yang dibagikan.
  String get title => switch (this) {
    PurchaseVerdict.boleh => 'Boleh!',
    PurchaseVerdict.pikirLagi => 'Boleh, tapi pikir lagi',
    PurchaseVerdict.cariMurah => 'Cari yang lebih murah',
    PurchaseVerdict.tunggu => 'Tunggu gajian',
  };

  /// Kalimat Rupi. Sengaja tanpa angka: kartu ini bisa dibagikan ke orang lain.
  List<String> get lines => switch (this) {
    PurchaseVerdict.boleh => const [
      'Aman. Rupi izinkan.',
      'Silakan. Asal jangan jadi dua.',
      'Gas. Dompetmu masih senyum.',
    ],
    PurchaseVerdict.pikirLagi => const [
      'Bisa, tapi sisanya jadi tipis.',
      'Taruh di keranjang. Tidur dulu semalam.',
      'Boleh, kalau ini satu-satunya.',
    ],
    PurchaseVerdict.cariMurah => const [
      'Suka boleh. Cari versi hematnya, ya.',
      'Coba yang harganya lebih sopan.',
      'Rupi mau nawar dulu, nih.',
    ],
    PurchaseVerdict.tunggu => const [
      'Keranjangnya nggak akan ke mana-mana.',
      'Tutup aplikasinya pelan-pelan.',
      'Sabar. Rupi temenin nunggu.',
    ],
  };
}

/// Putusan lengkap untuk satu barang, beserta angka yang hanya tampil di
/// aplikasi milik pengguna sendiri.
class PurchaseAdvice {
  const PurchaseAdvice({
    required this.verdict,
    required this.line,
    required this.remaining,
    required this.remainingPerDay,
    required this.daysUntilAllowance,
    required this.suggestedPrice,
  });

  final PurchaseVerdict verdict;
  final String line;

  /// Sisa aman setelah membeli. Negatif berarti kurang.
  final double remaining;
  final double remainingPerDay;
  final int daysUntilAllowance;

  /// Harga yang masih nyaman, terisi hanya untuk [PurchaseVerdict.cariMurah].
  final double suggestedPrice;

  /// Belanja yang memakan lebih dari separuh sisa aman perlu dipikir ulang.
  static const double heavyShare = 0.5;

  /// Versi lebih murah baru masuk akal kalau minimal 40% dari harga aslinya.
  static const double realisticAlternativeShare = 0.4;

  static PurchaseAdvice from({
    required TryFirstSimulation simulation,
    required int daysUntilAllowance,
    String itemTitle = '',
  }) {
    final price = simulation.itemPrice;
    final safe = simulation.safeToSpend;
    final days = daysUntilAllowance < 1 ? 1 : daysUntilAllowance;
    final suggested = simulation.suggestedAlternativePrice;

    final PurchaseVerdict verdict;
    if (simulation.isAffordable) {
      verdict = price > safe * heavyShare
          ? PurchaseVerdict.pikirLagi
          : PurchaseVerdict.boleh;
    } else if (suggested >= price * realisticAlternativeShare) {
      verdict = PurchaseVerdict.cariMurah;
    } else {
      verdict = PurchaseVerdict.tunggu;
    }

    // Kalimatnya tetap sama untuk barang dan harga yang sama, supaya tidak
    // berganti-ganti setiap kali layar digambar ulang.
    final seed = itemTitle.trim().toLowerCase().codeUnits.fold<int>(
      price.round(),
      (sum, unit) => (sum * 31 + unit) & 0x3fffffff,
    );
    final lines = verdict.lines;

    return PurchaseAdvice(
      verdict: verdict,
      line: lines[seed % lines.length],
      remaining: simulation.remainingIfBuy,
      remainingPerDay: simulation.remainingIfBuy > 0
          ? simulation.remainingIfBuy / days
          : 0,
      daysUntilAllowance: days,
      suggestedPrice: verdict == PurchaseVerdict.cariMurah ? suggested : 0,
    );
  }
}
