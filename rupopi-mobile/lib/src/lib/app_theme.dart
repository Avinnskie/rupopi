import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:google_fonts/google_fonts.dart';

import 'app_platform.dart';

/// Satu warna dengan dua wajah: terang dan gelap.
///
/// Nilainya dipilih saat digambar, bukan saat dibuat. Karena itu warna ini
/// tetap bisa dipakai di widget `const`, dan pemanggil [SakuColors] tidak perlu
/// tahu tema apa yang sedang dipakai.
class AdaptiveColor extends Color {
  const AdaptiveColor(this.light, this.dark) : super(light);

  /// Diatur oleh `AppearanceProvider`. Setelah berubah, seluruh layar harus
  /// digambar ulang lewat `repaintEverything`.
  static bool isDark = false;

  final int light;
  final int dark;

  double _channel(int shift) =>
      (((isDark ? dark : light) >> shift) & 0xFF) / 255.0;

  @override
  double get a => _channel(24);

  @override
  double get r => _channel(16);

  @override
  double get g => _channel(8);

  @override
  double get b => _channel(0);

  // Dibandingkan menurut pasangannya, bukan yang sedang tampil. Dua warna yang
  // sama-sama putih saat terang tetap berbeda saat gelap.
  @override
  bool operator ==(Object other) =>
      other is AdaptiveColor && other.light == light && other.dark == dark;

  @override
  int get hashCode => Object.hash(light, dark);
}

class SakuColors {
  SakuColors._();

  // Palet Rupi: semua warna aplikasi diturunkan dari maskotnya.
  // Dompet kuning, telinga uang kertas biru, jahitan krem, pupil tinta plum.
  static const Color rupi = Color(0xFFFFC546);
  static const Color rupiSoft = AdaptiveColor(0xFFFFF1CF, 0xFF3B2F16);
  static const Color rupiDeep = AdaptiveColor(0xFF9A6500, 0xFFFFD27A);
  static const Color banknote = Color(0xFF41CAFA);
  static const Color banknoteSoft = AdaptiveColor(0xFFDFF5FE, 0xFF17323F);
  static const Color banknoteDeep = AdaptiveColor(0xFF0F74A3, 0xFF7FD9FA);
  static const Color cream = Color(0xFFFBF2E2);

  // Kanvas putih dengan netral hangat. Gelapnya plum, senada dengan tinta Rupi.
  static const Color canvas = AdaptiveColor(0xFFFFFFFF, 0xFF16121A);
  static const Color surface = AdaptiveColor(0xFFFFFFFF, 0xFF1F1A24);
  static const Color softSurface = AdaptiveColor(0xFFF7F5F2, 0xFF2A2430);
  static const Color subtleSurface = AdaptiveColor(0xFFFBFAF8, 0xFF251F2A);
  static const Color border = AdaptiveColor(0xFFECE8E4, 0xFF3A3342);

  // Aksen utama. Nama `lime*` dipertahankan supaya pemanggil lama tetap jalan;
  // nilainya kini kuning Rupi. Kembali ke lime cukup dari tiga baris ini.
  static const Color lime = rupi;
  static const Color limeSoft = rupiSoft;
  static const Color limeDeep = rupiDeep;

  /// Tinta untuk teks, ikon, dan garis. Jadi terang di mode gelap, sehingga
  /// tidak boleh dipakai sebagai isi tombol; pakai [inkFill].
  static const Color ink = AdaptiveColor(0xFF29222E, 0xFFF6F1F8);
  static const Color inkSecondary = AdaptiveColor(0xFF574E5E, 0xFFCDC4D3);
  static const Color inkMuted = AdaptiveColor(0xFF776E7E, 0xFFA79DB0);

  /// Isi tombol dan pil gelap. Teks di atasnya selalu putih atau kuning Rupi.
  static const Color inkFill = AdaptiveColor(0xFF29222E, 0xFF443A4D);

  /// Teks dan ikon di atas kuning Rupi, yang warnanya sama di kedua tema.
  static const Color onRupi = Color(0xFF29222E);

  // Bayangan selalu gelap, termasuk di mode gelap.
  static const Color shadow = Color(0xFF29222E);
  static const Color rupiShadow = Color(0xFF9A6500);

  // Tint lembut, sama dengan latar ikon karakter Rupopi
  static const Color pastelMint = AdaptiveColor(0xFFDCF3E6, 0xFF1B3529);
  static const Color pastelLavender = AdaptiveColor(0xFFE7DFF6, 0xFF322A47);
  static const Color pastelPeach = AdaptiveColor(0xFFF7E4D4, 0xFF43291E);
  static const Color pastelSky = banknoteSoft;
  static const Color pastelLemon = AdaptiveColor(0xFFFBF0D9, 0xFF3A3018);

  // Pendar kartu utama. [clear] adalah ujung gradasinya yang bening.
  static const Color glowSky = AdaptiveColor(0xFFC7ECFF, 0xFF1B4359);
  static const Color glowSkySoft = AdaptiveColor(0xFFE7F7FF, 0xFF1B2C38);
  static const Color glowWarm = AdaptiveColor(0x99FFEBC2, 0x99453615);
  static const Color glowPill = AdaptiveColor(0xECFBF2E2, 0xEC3B2F16);
  static const Color clear = AdaptiveColor(0x00FFFFFF, 0x001F1A24);

  // Semantic Status Colors
  static const Color positive = AdaptiveColor(0xFF15803D, 0xFF5FD093);
  static const Color positiveBright = AdaptiveColor(0xFF1D9258, 0xFF46C285);
  static const Color successFlash = Color(0xFF14DC2C);
  static const Color warning = AdaptiveColor(0xFFC05F00, 0xFFFFB25E);
  static const Color danger = AdaptiveColor(0xFFDC2626, 0xFFFF837A);

  /// Isi tombol dan lencana merah dengan teks putih di atasnya.
  static const Color dangerFill = Color(0xFFDC2626);

  // Card / Accent Colors
  static const Color cardYellow = rupi;
  static const Color cardYellowDeep = rupiDeep;
  static const Color cardMint = Color(0xFF3DBE8B);
  static const Color cardMintDeep = positiveBright;
  static const Color cardBlue = banknote;
  static const Color cardBlueDeep = banknoteDeep;
  static const Color cardViolet = AdaptiveColor(0xFF6B4CC4, 0xFFA78BF0);
  static const Color cardVioletDeep = AdaptiveColor(0xFF4E3597, 0xFFBCA6F5);

  // Compatibility aliases
  static const Color pine = inkFill;
  static const Color pineLight = inkFill;
  static const Color pineDeep = inkFill;
  static const Color sage = pastelMint;
  static const Color sageSoft = limeSoft;
  static const Color gold = lime;
  static const Color goldSoft = limeSoft;
  static const Color terracotta = warning;
  static const Color terracottaSoft = pastelPeach;
  static const Color darkCanvas = canvas;
  static const Color darkSurface = surface;
  static const Color darkSurfaceElevated = softSurface;
  static const Color darkGlass = surface;
  static const Color darkGlassBorder = border;
  static const Color lightSheet = surface;
  static const Color lightSoftSurface = softSurface;
  static const Color lightBorder = border;
  static const Color textOnDarkPrimary = ink;
  static const Color textOnDarkMuted = inkMuted;
  static const Color textOnLightPrimary = ink;
  static const Color textOnLightMuted = inkMuted;
}

class SakuTheme {
  SakuTheme._();

  /// Ikon baris status dan tombol sistem yang terbaca di atas [SakuColors.canvas].
  static SystemUiOverlayStyle get overlayStyle {
    final icons = AdaptiveColor.isDark ? Brightness.light : Brightness.dark;
    return SystemUiOverlayStyle(
      // Browser tidak bisa menggambar di balik baris status, jadi warnanya
      // disamakan dengan halamannya.
      statusBarColor: AppPlatform.isWeb
          ? SakuColors.canvas
          : Colors.transparent,
      statusBarIconBrightness: icons,
      statusBarBrightness: AdaptiveColor.isDark
          ? Brightness.dark
          : Brightness.light,
      systemNavigationBarColor: SakuColors.canvas,
      systemNavigationBarIconBrightness: icons,
    );
  }

  static const _light = ColorScheme.light(
    primary: SakuColors.ink,
    secondary: SakuColors.lime,
    tertiary: SakuColors.cardBlueDeep,
    surface: SakuColors.surface,
    error: SakuColors.danger,
    onPrimary: SakuColors.surface,
    onSecondary: SakuColors.onRupi,
    onSurface: SakuColors.ink,
  );

  static const _dark = ColorScheme.dark(
    primary: SakuColors.ink,
    secondary: SakuColors.lime,
    tertiary: SakuColors.cardBlueDeep,
    surface: SakuColors.surface,
    error: SakuColors.danger,
    onPrimary: SakuColors.surface,
    onSecondary: SakuColors.onRupi,
    onSurface: SakuColors.ink,
  );

  /// Tema untuk mode yang sedang dipakai, lihat [AdaptiveColor.isDark].
  static ThemeData buildTheme() {
    final isDark = AdaptiveColor.isDark;
    // Jarak huruf bawaan Material terlalu renggang untuk Plus Jakarta Sans.
    TextStyle? tight(TextStyle? style) => style?.copyWith(letterSpacing: 0);
    final jakarta = GoogleFonts.plusJakartaSansTextTheme();
    final baseTextTheme = jakarta.copyWith(
      titleMedium: tight(jakarta.titleMedium),
      titleSmall: tight(jakarta.titleSmall),
      bodyLarge: tight(jakarta.bodyLarge),
      bodyMedium: tight(jakarta.bodyMedium),
      bodySmall: tight(jakarta.bodySmall),
      labelLarge: tight(jakarta.labelLarge),
      labelMedium: tight(jakarta.labelMedium),
      labelSmall: tight(jakarta.labelSmall),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: isDark ? Brightness.dark : Brightness.light,
      scaffoldBackgroundColor: SakuColors.canvas,
      colorScheme: isDark ? _dark : _light,
      textTheme: baseTextTheme.apply(
        bodyColor: SakuColors.ink,
        displayColor: SakuColors.ink,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        foregroundColor: SakuColors.ink,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
        },
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: SakuColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: SakuColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: SakuColors.inkFill,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
          textStyle: baseTextTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: SakuColors.inkFill,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
          textStyle: baseTextTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: SakuColors.ink,
          backgroundColor: SakuColors.surface,
          side: const BorderSide(color: SakuColors.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
          textStyle: baseTextTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: SakuColors.ink,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
          textStyle: baseTextTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      dividerColor: SakuColors.border,
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? SakuColors.onRupi
              : const AdaptiveColor(0xFFFFFFFF, 0xFFCDC4D3),
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? SakuColors.rupi
              : const AdaptiveColor(0xFFDDD6DF, 0xFF4A4152),
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: SakuColors.inkFill,
        contentTextStyle: baseTextTheme.bodyMedium?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w600,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }
}
