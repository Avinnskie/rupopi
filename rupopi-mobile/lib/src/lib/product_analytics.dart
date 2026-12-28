import 'package:flutter/foundation.dart';

/// Tempat pengaturan dompet dimulai.
enum WalletSetupSource { onboarding, addMore }

/// Langkah yang sedang dibuka saat seseorang berhenti atau melewati.
enum WalletSetupStep { selection, balances, preferences }

/// Hasil membaca satu kumpulan screenshot saldo.
enum BalanceScanOutcome { confirmed, corrected, cancelled, unreadable }

/// Kejadian yang boleh dicatat untuk riset produk.
///
/// Konstruktornya tertutup dan hanya menerima jumlah, pilihan tetap, serta
/// rentang waktu. Nominal, nama dompet, dan isi screenshot tidak punya jalan
/// masuk ke sini.
class ProductEvent {
  const ProductEvent._(this.name, this.params);

  ProductEvent.walletSetupStarted(WalletSetupSource source)
    : this._('wallet_setup_started', {'source': source.name});

  ProductEvent.walletSelectionCompleted({required int walletCount})
    : this._('wallet_selection_completed', {'wallet_count': walletCount});

  ProductEvent.walletBalanceSetupCompleted({
    required int walletCount,
    required int filledCount,
  }) : this._('wallet_balance_setup_completed', {
         'wallet_count': walletCount,
         'filled_count': filledCount,
       });

  ProductEvent.walletSetupSkipped(WalletSetupStep step)
    : this._('wallet_setup_skipped', {'step': step.name});

  ProductEvent.walletSetupCompleted({
    required WalletSetupSource source,
    required int walletCount,
    required int filledCount,
    required Duration elapsed,
  }) : this._('wallet_setup_completed', {
         'source': source.name,
         'wallet_count': walletCount,
         'filled_count': filledCount,
         'duration_bucket': bucketOf(elapsed),
       });

  ProductEvent.balanceScanCompleted({
    required BalanceScanOutcome outcome,
    required int imageCount,
    required int readCount,
  }) : this._('balance_scan_completed', {
         'outcome': outcome.name,
         'image_count': imageCount,
         'read_count': readCount,
       });

  final String name;
  final Map<String, Object> params;

  /// Rentang, bukan detik yang tepat.
  static String bucketOf(Duration elapsed) => switch (elapsed.inSeconds) {
    < 30 => 'under_30s',
    < 60 => '30s_1m',
    < 120 => '1m_2m',
    < 300 => '2m_5m',
    < 900 => '5m_15m',
    _ => 'over_15m',
  };

  @override
  String toString() => '$name $params';
}

/// Satu-satunya pintu keluar data riset.
///
/// Belum mengirim apa pun: [sink] masih kosong sampai layanan dan
/// pemberitahuan privasinya disetujui, dan [hasConsent] harus dinyalakan oleh
/// pengguna sendiri.
class ProductAnalytics {
  ProductAnalytics._();

  static final instance = ProductAnalytics._();

  void Function(ProductEvent event)? sink;
  bool hasConsent = false;

  void log(ProductEvent event) {
    final send = sink;
    if (send == null || !hasConsent) return;
    try {
      send(event);
    } catch (error) {
      // Pencatatan riset tidak boleh mengganggu pencatatan uang.
      debugPrint('${event.name} dilewati: ${error.runtimeType}');
    }
  }
}
