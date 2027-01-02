import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/category_catalog.dart';
import '../data/savings_goal_model.dart';
import '../data/transaction_model.dart';
import 'app_platform.dart';
import 'finance_planner_engine.dart';
import 'formatters.dart';
import 'insight_date_filter.dart';

/// Jenis progres yang dapat dibagikan ke media sosial (Gratis Selamanya).
enum ShareCardKind { streak, goalAchieved, spendingRecap }

/// 5 suasana visual kartu non-monoton yang dirancang di Figma Bagian 08.
enum ShareCardStyle {
  haloKrim,
  popOutSky,
  mejaHijau,
  editorialGrid,
  curvedNotch,
}

extension ShareCardStyleX on ShareCardStyle {
  String get label => switch (this) {
    ShareCardStyle.haloKrim => 'Halo Krim',
    ShareCardStyle.popOutSky => 'Langit',
    ShareCardStyle.mejaHijau => 'Meja Hijau',
    ShareCardStyle.editorialGrid => 'Editorial',
    ShareCardStyle.curvedNotch => 'Notch',
  };

  Color get chipBackground => switch (this) {
    ShareCardStyle.haloKrim => const Color(0xFFFFF7E6),
    ShareCardStyle.popOutSky => const Color(0xFFE7F5FF),
    ShareCardStyle.mejaHijau => const Color(0xFF14452F),
    ShareCardStyle.editorialGrid => const Color(0xFFEFE9FA),
    ShareCardStyle.curvedNotch => const Color(0xFF1D2345),
  };

  Color get chipDot => switch (this) {
    ShareCardStyle.haloKrim => const Color(0xFFFFC546),
    ShareCardStyle.popOutSky => const Color(0xFF41CAFA),
    ShareCardStyle.mejaHijau => const Color(0xFF5FD093),
    ShareCardStyle.editorialGrid => const Color(0xFF7C5FD3),
    ShareCardStyle.curvedNotch => const Color(0xFFFFC546),
  };

  bool get isDarkChip =>
      this == ShareCardStyle.mejaHijau || this == ShareCardStyle.curvedNotch;
}

/// Pilihan warna latar belakang Story ala Spotify (terpilih lewat 4 titik warna).
enum ShareBackdropMood { auto, sage, cream, midnight }

extension ShareBackdropMoodX on ShareBackdropMood {
  String get label => switch (this) {
    ShareBackdropMood.auto => 'Sesuai',
    ShareBackdropMood.sage => 'Sage',
    ShareBackdropMood.cream => 'Krim',
    ShareBackdropMood.midnight => 'Malam',
  };

  List<Color> swatchGradient(ShareCardStyle style, {bool curvedNight = false}) {
    final (top, bottom) = colorsFor(style, curvedNight: curvedNight);
    return [top, bottom];
  }

  (Color top, Color bottom) colorsFor(
    ShareCardStyle style, {
    bool curvedNight = false,
  }) => switch (this) {
    ShareBackdropMood.sage => (
      const Color(0xFF2B4B45),
      const Color(0xFF172D2A),
    ),
    ShareBackdropMood.cream => (
      const Color(0xFFF6EFE2),
      const Color(0xFFE9DEC7),
    ),
    ShareBackdropMood.midnight => (
      const Color(0xFF1B203B),
      const Color(0xFF0E1120),
    ),
    ShareBackdropMood.auto => switch (style) {
      ShareCardStyle.haloKrim => (
        const Color(0xFFF8F1E4),
        const Color(0xFFECE3D3),
      ),
      ShareCardStyle.popOutSky => (
        const Color(0xFFD5EDFF),
        const Color(0xFFF6EFE2),
      ),
      ShareCardStyle.mejaHijau => (
        const Color(0xFF24473A),
        const Color(0xFF142B23),
      ),
      ShareCardStyle.editorialGrid => (
        const Color(0xFFEAE5FB),
        const Color(0xFFDAD1FA),
      ),
      ShareCardStyle.curvedNotch =>
        curvedNight
            ? (const Color(0xFF181E42), const Color(0xFF0D1121))
            : (const Color(0xFFEAECEF), const Color(0xFFDDE3EA)),
    },
  };

  bool isDarkFor(ShareCardStyle style, {bool curvedNight = false}) =>
      switch (this) {
        ShareBackdropMood.sage || ShareBackdropMood.midnight => true,
        ShareBackdropMood.cream => false,
        ShareBackdropMood.auto =>
          style == ShareCardStyle.mejaHijau ||
              (style == ShareCardStyle.curvedNotch && curvedNight),
      };

  static String toHex(Color color) {
    final rgb = color.toARGB32() & 0x00FFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }
}

/// Rasio ekspor gambar: 9:16 untuk IG Story/WA Status atau 4:5 untuk Feed/Threads.
enum ShareCardAspect { story9x16, feed4x5 }

extension ShareCardAspectX on ShareCardAspect {
  String get label => switch (this) {
    ShareCardAspect.story9x16 => '9:16',
    ShareCardAspect.feed4x5 => '4:5',
  };

  Size get canvasSize => switch (this) {
    ShareCardAspect.story9x16 => const Size(360, 640),
    ShareCardAspect.feed4x5 => const Size(360, 450),
  };
}

/// Kategori teratas untuk ditampilkan pada kartu rekap pengeluaran.
class ShareCategorySlice {
  const ShareCategorySlice({
    required this.categoryId,
    required this.label,
    required this.percent,
    required this.color,
    this.assetPath,
  });

  final String categoryId;
  final String label;
  final int percent;
  final Color color;
  final String? assetPath;
}

/// Data lengkap (beserta varian aman tanpa nominal) untuk dirender menjadi
/// Share Card Sosmed interaktif bersama maskot Rupi.
class SocialSharePayload {
  const SocialSharePayload({
    required this.kind,
    required this.eyebrow,
    required this.headline,
    required this.editorialAccent,
    required this.metricPrimary,
    required this.metricUnit,
    required this.subtitle,
    required this.periodLabel,
    this.privacyMetricPrimary,
    this.privacyMetricUnit,
    this.privacySubtitle,
    this.highlightBadge,
    this.secondaryBadge,
    this.progress = 1.0,
    this.activeWeekDays = const [true, true, true, true, true, true, false],
    this.topCategories = const [],
    this.privacyTiles = const [],
    this.recommendedStyle = ShareCardStyle.haloKrim,
  });

  final ShareCardKind kind;
  final String eyebrow;
  final String headline;
  final String editorialAccent;
  final String metricPrimary;
  final String metricUnit;
  final String subtitle;
  final String periodLabel;

  /// Nilai pengganti saat Mode Privasi ("Sembunyikan nominal") aktif agar user
  /// tetap percaya diri membagikan progres tanpa spill angka Rupiah.
  final String? privacyMetricPrimary;
  final String? privacyMetricUnit;
  final String? privacySubtitle;
  final String? highlightBadge;
  final String? secondaryBadge;
  final double progress;
  final List<bool> activeWeekDays;
  final List<ShareCategorySlice> topCategories;
  final List<({String label, String value, Color tint})> privacyTiles;
  final ShareCardStyle recommendedStyle;

  String get footerTagline => switch (kind) {
    ShareCardKind.streak => 'Catat bareng Rupi',
    ShareCardKind.goalAchieved => 'Nabung bareng Rupi',
    ShareCardKind.spendingRecap => 'Terkendali bareng Rupi',
  };

  String displayPrimary({required bool hideAmounts}) =>
      hideAmounts ? (privacyMetricPrimary ?? metricPrimary) : metricPrimary;

  String displayUnit({required bool hideAmounts}) =>
      hideAmounts ? (privacyMetricUnit ?? metricUnit) : metricUnit;

  String displaySubtitle({required bool hideAmounts}) =>
      hideAmounts ? (privacySubtitle ?? subtitle) : subtitle;

  String shareCaption({required bool hideAmounts}) {
    switch (kind) {
      case ShareCardKind.streak:
        return '$metricPrimary $metricUnit catat keuangan bareng Rupi di Rupopi!';
      case ShareCardKind.goalAchieved:
        return hideAmounts
            ? '$headline $editorialAccent Nabung konsisten bareng Rupi di Rupopi.'
            : '$headline $editorialAccent ($metricPrimary) bareng Rupi di Rupopi.';
      case ShareCardKind.spendingRecap:
        return hideAmounts
            ? 'Rekap $periodLabel tetap aman di jalur bareng Rupi di Rupopi!'
            : 'Rekap $periodLabel ($metricPrimary) tercatat rapi bareng Rupi di Rupopi.';
    }
  }

  /// Payload untuk membagikan **Streak Catat** (`08A`).
  factory SocialSharePayload.fromStreak(
    LoggingStreakSummary streak, {
    DateTime? now,
  }) {
    final today = now ?? DateTime.now();
    final isRecord =
        streak.currentStreakDays > 0 &&
        streak.currentStreakDays >= streak.longestStreakDays;
    final days = streak.currentStreakDays;
    final weekFlags = List<bool>.filled(7, false);
    if (streak.recentDays.isNotEmpty) {
      for (final d in streak.recentDays) {
        final idx = (d.date.weekday - 1).clamp(0, 6);
        weekFlags[idx] = d.isCompleted;
      }
      final oldestRecent = streak.recentDays.first.date;
      final recordedRecent = streak.recentDays
          .where((d) => d.isCompleted)
          .length;
      final extraDays = days - recordedRecent;
      if (extraDays > 0) {
        for (var i = 1; i <= extraDays && i <= 7; i++) {
          final earlier = oldestRecent.subtract(Duration(days: i));
          if (today.difference(earlier).inDays < 7) {
            weekFlags[(earlier.weekday - 1).clamp(0, 6)] = true;
          }
        }
      }
    }
    return SocialSharePayload(
      kind: ShareCardKind.streak,
      eyebrow: isRecord ? 'REKOR BARU' : 'STREAK CATAT',
      headline: days > 0 ? '$days Hari Beruntun' : 'Baru Mulai Lagi',
      editorialAccent: days > 0
          ? 'tanpa putus bareng Rupi.'
          : 'pelan-pelan bareng Rupi.',
      metricPrimary: '$days',
      metricUnit: 'Hari Beruntun',
      subtitle: days > 0
          ? 'Konsisten catat keuangan bareng Rupi tanpa putus.'
          : 'Hari pertama mulai kebiasaan catat bareng Rupi.',
      privacyMetricPrimary: '$days',
      privacyMetricUnit: 'Hari Beruntun',
      privacySubtitle:
          'Rekor terbaik ${streak.longestStreakDays} hari · ${streak.totalActiveDays} hari aktif.',
      periodLabel: SakuFormatters.monthLongLabel(today),
      highlightBadge: isRecord
          ? 'Rekor ${streak.longestStreakDays} hari'
          : '${streak.totalActiveDays} hari aktif',
      secondaryBadge: streak.loggedToday ? 'Hari ini aman' : 'Lanjut catat',
      progress: (days / (streak.longestStreakDays > 0 ? streak.longestStreakDays : 7))
          .clamp(0.15, 1.0),
      activeWeekDays: weekFlags,
      privacyTiles: [
        (
          label: 'Streak',
          value: '$days hari',
          tint: const Color(0xFFFFF5DC),
        ),
        (
          label: 'Rekor',
          value: '${streak.longestStreakDays} hari',
          tint: const Color(0xFFE2F6EC),
        ),
        (
          label: 'Total aktif',
          value: '${streak.totalActiveDays} hari',
          tint: const Color(0xFFE4F4FF),
        ),
      ],
      recommendedStyle: ShareCardStyle.haloKrim,
    );
  }

  /// Payload untuk membagikan **Wishlist / Target Tabungan Tercapai** (`08B` & `08D`).
  factory SocialSharePayload.fromSavingsGoal(
    SavingsGoalModel goal, {
    DateTime? now,
  }) {
    final today = now ?? DateTime.now();
    final pct = (goal.progress * 100).round().clamp(0, 100);
    final contributions = goal.contributions;
    var durationDays = 1;
    if (contributions.isNotEmpty) {
      final oldest = contributions
          .map((c) => c.contributedAt)
          .reduce((a, b) => a.isBefore(b) ? a : b);
      durationDays = today.difference(oldest).inDays.clamp(1, 3650);
    }
    final achieved = goal.isCompleted;
    return SocialSharePayload(
      kind: ShareCardKind.goalAchieved,
      eyebrow: achieved ? 'WISHLIST TERCAPAI' : 'PROGRES TABUNGAN',
      headline: goal.title,
      editorialAccent: achieved ? 'akhirnya kebeli!' : 'sedang dikumpulkan.',
      metricPrimary: SakuFormatters.rupiah(goal.currentAmount),
      metricUnit: achieved ? '100% tercapai' : '$pct% terkumpul',
      subtitle: achieved
          ? 'Terkumpul ${SakuFormatters.rupiah(goal.currentAmount)} dalam $durationDays hari.'
          : 'Sudah $pct% dari target ${SakuFormatters.rupiah(goal.targetAmount)}.',
      privacyMetricPrimary: '$pct%',
      privacyMetricUnit: achieved ? 'Target tercapai' : 'Menuju target',
      privacySubtitle: achieved
          ? 'Tercapai dalam $durationDays hari tanpa cicilan.'
          : 'Konsisten menyisihkan (${contributions.length}x setor).',
      periodLabel: SakuFormatters.monthLongLabel(today),
      highlightBadge: 'Durasi $durationDays hari',
      secondaryBadge: achieved ? '0 cicilan' : '${contributions.length}x setor',
      progress: goal.progress.clamp(0.0, 1.0),
      privacyTiles: [
        (
          label: 'Progres',
          value: '$pct%',
          tint: const Color(0xFFFFF5DC),
        ),
        (
          label: 'Durasi',
          value: '$durationDays hari',
          tint: const Color(0xFFE2F6EC),
        ),
        (
          label: 'Setoran',
          value: '${contributions.length}x rutin',
          tint: const Color(0xFFE4F4FF),
        ),
      ],
      recommendedStyle: ShareCardStyle.popOutSky,
    );
  }

  /// Payload untuk membagikan **Rekap Pengeluaran & Hemat Voucher** (`08C` & `08F`).
  factory SocialSharePayload.fromSpendingRecap({
    required InsightDateFilter filter,
    required List<TransactionModel> transactions,
    required double totalBudgetLimit,
    required int streakDays,
    required int activeGoalCount,
    required int onTrackGoalCount,
  }) {
    final outflows = transactions.where((t) => t.isNetOutflow).toList();
    final totalSpent = outflows.fold<double>(0, (sum, t) => sum + t.amount);
    final voucherSaved = transactions
        .where((t) => !t.isEntrusted && t.discountAmount > 0)
        .fold<double>(0, (sum, t) => sum + t.discountAmount);

    final byCat = <String, double>{};
    for (final tx in outflows) {
      byCat[tx.categoryId] = (byCat[tx.categoryId] ?? 0) + tx.amount;
    }
    final sortedCats = byCat.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final slices = <ShareCategorySlice>[
      for (final entry in sortedCats.take(3))
        () {
          final cat = CategoryCatalog.byId(entry.key);
          final pct = totalSpent > 0
              ? ((entry.value / totalSpent) * 100).round().clamp(1, 100)
              : 0;
          return ShareCategorySlice(
            categoryId: entry.key,
            label: cat.label,
            percent: pct,
            color: cat.color,
            assetPath: cat.assetPath,
          );
        }(),
    ];

    final remainingPct = totalBudgetLimit > 0
        ? (((totalBudgetLimit - totalSpent) / totalBudgetLimit) * 100)
              .round()
              .clamp(0, 100)
        : 0;
    final hasBudget = totalBudgetLimit > 0;
    final isUnderBudget = hasBudget && totalSpent <= totalBudgetLimit;
    final topLabel = slices.isNotEmpty
        ? '${slices.first.label} ${slices.first.percent}%'
        : 'Terkendali';

    return SocialSharePayload(
      kind: ShareCardKind.spendingRecap,
      eyebrow: 'REKAP · ${filter.title.toUpperCase()}',
      headline: isUnderBudget
          ? 'Pengeluaran tetap aman.'
          : 'Rekap tercatat rapi.',
      editorialAccent: voucherSaved > 0
          ? 'hemat voucher lagi!'
          : 'terkontrol bareng Rupi.',
      metricPrimary: SakuFormatters.rupiah(totalSpent),
      metricUnit: filter.title,
      subtitle: hasBudget
          ? (isUnderBudget
                ? 'Masih $remainingPct% di bawah budget ${filter.title}.'
                : '${outflows.length} catatan tersusun rapi di ${filter.title}.')
          : '${outflows.length} transaksi tercatat rapi di ${filter.title}.',
      privacyMetricPrimary: hasBudget ? '$remainingPct%' : '${outflows.length}x',
      privacyMetricUnit: hasBudget ? 'Sisa budget aman' : 'Catatan rapi',
      privacySubtitle: hasBudget
          ? 'Sisa budget ${filter.title} aman tanpa spill saldo.'
          : 'Kebiasaan mencatat ${filter.title} tetap konsisten.',
      periodLabel: filter.title,
      highlightBadge: voucherSaved > 0
          ? 'Hemat ${SakuFormatters.compactRupiah(voucherSaved)}'
          : '${outflows.length} catatan',
      secondaryBadge: hasBudget
          ? 'Sisa budget $remainingPct%'
          : 'Streak $streakDays hr',
      progress: hasBudget
          ? (totalSpent / totalBudgetLimit).clamp(0.0, 1.0)
          : 0.72,
      topCategories: slices,
      privacyTiles: [
        (
          label: 'Streak',
          value: '$streakDays hari',
          tint: const Color(0xFFFFF5DC),
        ),
        (
          label: 'Target',
          value: activeGoalCount > 0
              ? '$onTrackGoalCount/$activeGoalCount aman'
              : '${outflows.length} catatan',
          tint: const Color(0xFFE2F6EC),
        ),
        (
          label: 'Top pos',
          value: topLabel,
          tint: const Color(0xFFE4F4FF),
        ),
      ],
      recommendedStyle: ShareCardStyle.mejaHijau,
    );
  }
}

/// Menangkap kartu menjadi PNG resolusi tinggi (@3x = 1080×1920 untuk Story)
/// dan mendukung pengiriman langsung ala Spotify ke Instagram Stories (stiker
/// melayang bebas sudut hitam + latar gradien penuh), WhatsApp, atau simpan PNG.
class SocialShareService {
  SocialShareService._();

  static const MethodChannel _channel = MethodChannel('rupopi/social_share');
  static const double _pixelRatio = 3.0;

  static Future<Uint8List> renderPng(RenderRepaintBoundary boundary) async {
    final image = await boundary.toImage(pixelRatio: _pixelRatio);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  static Future<File> _writeShareCacheFile(String fileName, Uint8List bytes) async {
    final tempDir = await getTemporaryDirectory();
    final dir = Directory('${tempDir.path}/share_cards');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  static Future<bool> canShareToInstagramStory() async {
    if (AppPlatform.isWeb) return false;
    try {
      final result = await _channel.invokeMethod<bool>(
        'canShareToInstagramStory',
      );
      return result == true;
    } catch (_) {
      return false;
    }
  }

  /// Membagikan langsung ke Instagram Stories sebagai stiker kartu melayang
  /// transparan di atas latar penuh 9:16 (seperti Spotify), tanpa sudut hitam.
  /// Jika Instagram belum terpasang atau di Web, otomatis jatuh ke share sistem
  /// memakai gambar penuh opaque (bebas sudut hitam).
  static Future<bool> shareToInstagramStory({
    required RenderRepaintBoundary stickerBoundary,
    RenderRepaintBoundary? backgroundBoundary,
    required RenderRepaintBoundary fallbackCombinedBoundary,
    required ShareCardKind kind,
    required String caption,
    required String topColorHex,
    required String bottomColorHex,
    Rect? origin,
  }) async {
    if (!AppPlatform.isWeb) {
      try {
        final ts = DateTime.now().millisecondsSinceEpoch;
        final stickerBytes = await renderPng(stickerBoundary);
        final stickerFile = await _writeShareCacheFile(
          'rupopi_sticker_${kind.name}_$ts.png',
          stickerBytes,
        );

        String? backgroundPath;
        if (backgroundBoundary != null) {
          final bgBytes = await renderPng(backgroundBoundary);
          final bgFile = await _writeShareCacheFile(
            'rupopi_bg_${kind.name}_$ts.png',
            bgBytes,
          );
          backgroundPath = bgFile.path;
        }

        final launched = await _channel.invokeMethod<bool>(
          'shareToInstagramStory',
          <String, dynamic>{
            'stickerPath': stickerFile.path,
            'backgroundPath': backgroundPath,
            'topColor': topColorHex,
            'bottomColor': bottomColorHex,
          },
        );
        if (launched == true) return true;
      } catch (_) {
        // Jatuh bersih ke share sistem penuh (tanpa sudut hitam).
      }
    }

    await share(
      boundary: fallbackCombinedBoundary,
      kind: kind,
      caption: caption,
      origin: origin,
    );
    return false;
  }

  /// Membagikan langsung ke WhatsApp (atau fallback share sistem) memakai PNG
  /// penuh tanpa sudut transparan/hitam.
  static Future<bool> shareToWhatsApp({
    required RenderRepaintBoundary combinedBoundary,
    required ShareCardKind kind,
    required String caption,
    Rect? origin,
  }) async {
    if (!AppPlatform.isWeb) {
      try {
        final bytes = await renderPng(combinedBoundary);
        final ts = DateTime.now().millisecondsSinceEpoch;
        final file = await _writeShareCacheFile(
          'rupopi_wa_${kind.name}_$ts.png',
          bytes,
        );
        final launched = await _channel.invokeMethod<bool>(
          'shareToWhatsApp',
          <String, dynamic>{'imagePath': file.path, 'caption': caption},
        );
        if (launched == true) return true;
      } catch (_) {}
    }

    await share(
      boundary: combinedBoundary,
      kind: kind,
      caption: caption,
      origin: origin,
    );
    return false;
  }

  static Future<String?> savePng({
    required RenderRepaintBoundary boundary,
    required ShareCardKind kind,
  }) async {
    final bytes = await renderPng(boundary);
    final fileName =
        'rupopi_${kind.name}_${DateTime.now().millisecondsSinceEpoch}.png';
    if (AppPlatform.isWeb) {
      await Share.shareXFiles([
        XFile.fromData(bytes, name: fileName, mimeType: 'image/png'),
      ]);
      return null;
    }
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  static Future<void> share({
    required RenderRepaintBoundary boundary,
    required ShareCardKind kind,
    required String caption,
    Rect? origin,
  }) async {
    final bytes = await renderPng(boundary);
    final fileName = 'rupopi_share_${kind.name}.png';
    final XFile xFile;
    if (AppPlatform.isWeb) {
      xFile = XFile.fromData(bytes, name: fileName, mimeType: 'image/png');
    } else {
      final file = await _writeShareCacheFile(fileName, bytes);
      xFile = XFile(file.path, mimeType: 'image/png');
    }
    await Share.shareXFiles(
      [xFile],
      text: caption,
      sharePositionOrigin: origin,
    );
  }
}
