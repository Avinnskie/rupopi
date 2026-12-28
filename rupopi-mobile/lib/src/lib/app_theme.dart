import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class SakuColors {
  SakuColors._();

  // Palet Rupi: semua warna aplikasi diturunkan dari maskotnya.
  // Dompet kuning, telinga uang kertas biru, jahitan krem, pupil tinta plum.
  static const Color rupi = Color(0xFFFFC546);
  static const Color rupiSoft = Color(0xFFFFF1CF);
  static const Color rupiDeep = Color(0xFF9A6500);
  static const Color banknote = Color(0xFF41CAFA);
  static const Color banknoteSoft = Color(0xFFDFF5FE);
  static const Color banknoteDeep = Color(0xFF0F74A3);
  static const Color cream = Color(0xFFFBF2E2);

  // Kanvas putih dengan netral hangat
  static const Color canvas = Color(0xFFFFFFFF);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color softSurface = Color(0xFFF7F5F2);
  static const Color subtleSurface = Color(0xFFFBFAF8);
  static const Color border = Color(0xFFECE8E4);

  // Aksen utama. Nama `lime*` dipertahankan supaya pemanggil lama tetap jalan;
  // nilainya kini kuning Rupi. Kembali ke lime cukup dari tiga baris ini.
  static const Color lime = rupi;
  static const Color limeSoft = rupiSoft;
  static const Color limeDeep = rupiDeep;
  static const Color ink = Color(0xFF29222E);
  static const Color inkSecondary = Color(0xFF574E5E);
  static const Color inkMuted = Color(0xFF776E7E);

  // Tint lembut, sama dengan latar ikon karakter Rupopi
  static const Color pastelMint = Color(0xFFDCF3E6);
  static const Color pastelLavender = Color(0xFFE7DFF6);
  static const Color pastelPeach = Color(0xFFF7E4D4);
  static const Color pastelSky = banknoteSoft;
  static const Color pastelLemon = Color(0xFFFBF0D9);

  // Semantic Status Colors
  static const Color positive = Color(0xFF15803D);
  static const Color positiveBright = Color(0xFF1D9258);
  static const Color successFlash = Color(0xFF14DC2C);
  static const Color warning = Color(0xFFC05F00);
  static const Color danger = Color(0xFFDC2626);

  // Card / Accent Colors
  static const Color cardYellow = rupi;
  static const Color cardYellowDeep = rupiDeep;
  static const Color cardMint = Color(0xFF3DBE8B);
  static const Color cardMintDeep = Color(0xFF1D9258);
  static const Color cardBlue = banknote;
  static const Color cardBlueDeep = banknoteDeep;
  static const Color cardViolet = Color(0xFF6B4CC4);
  static const Color cardVioletDeep = Color(0xFF4E3597);

  // Compatibility aliases
  static const Color pine = ink;
  static const Color pineLight = ink;
  static const Color pineDeep = ink;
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

  static ThemeData buildTheme() {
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
      brightness: Brightness.light,
      scaffoldBackgroundColor: SakuColors.canvas,
      colorScheme: const ColorScheme.light(
        primary: SakuColors.ink,
        secondary: SakuColors.lime,
        tertiary: SakuColors.cardBlueDeep,
        surface: SakuColors.surface,
        error: SakuColors.danger,
        onPrimary: Colors.white,
        onSecondary: SakuColors.ink,
        onSurface: SakuColors.ink,
      ),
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
          backgroundColor: SakuColors.ink,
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
          backgroundColor: SakuColors.ink,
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
              ? SakuColors.ink
              : SakuColors.surface,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? SakuColors.rupi
              : const Color(0xFFDDD6DF),
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: SakuColors.ink,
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
