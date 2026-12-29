import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuflow/main.dart';
import 'package:sakuflow/src/components/providers/index.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Mode terang dan gelap.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => AdaptiveColor.isDark = false);

  Future<AppearanceProvider> load() async {
    final appearance = AppearanceProvider();
    addTearDown(appearance.dispose);
    await appearance.load();
    return appearance;
  }

  group('warna', () {
    test('berganti tanpa mengganti pemanggilnya', () {
      const ink = SakuColors.ink;
      expect(ink.toARGB32(), 0xFF29222E);
      AdaptiveColor.isDark = true;
      expect(ink.toARGB32(), 0xFFF6F1F8);
      expect(ink.withValues(alpha: 0).toARGB32(), 0x00F6F1F8);
    });

    test('putih yang berbeda perannya tidak dianggap sama', () {
      expect(SakuColors.canvas.toARGB32(), SakuColors.surface.toARGB32());
      expect(SakuColors.canvas, isNot(SakuColors.surface));
    });

    for (final isDark in [false, true]) {
      test('teks terbaca di mode ${isDark ? 'gelap' : 'terang'}', () {
        AdaptiveColor.isDark = isDark;
        double contrast(Color a, Color b) {
          final x = a.computeLuminance();
          final y = b.computeLuminance();
          return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
        }

        const texts = {
          'ink': SakuColors.ink,
          'inkSecondary': SakuColors.inkSecondary,
          'inkMuted': SakuColors.inkMuted,
          'positive': SakuColors.positive,
          'warning': SakuColors.warning,
          'danger': SakuColors.danger,
          'rupiDeep': SakuColors.rupiDeep,
        };
        for (final MapEntry(key: name, value: color) in texts.entries) {
          expect(
            contrast(color, SakuColors.surface),
            greaterThan(4.2),
            reason: '$name di atas surface',
          );
        }
        for (final tint in [
          SakuColors.rupiSoft,
          SakuColors.pastelMint,
          SakuColors.pastelLavender,
          SakuColors.pastelPeach,
          SakuColors.pastelSky,
          SakuColors.pastelLemon,
          SakuColors.softSurface,
        ]) {
          expect(contrast(SakuColors.ink, tint), greaterThan(7));
        }
        expect(contrast(Colors.white, SakuColors.inkFill), greaterThan(7));
        expect(contrast(SakuColors.rupi, SakuColors.inkFill), greaterThan(4.5));
        expect(contrast(SakuColors.onRupi, SakuColors.rupi), greaterThan(7));
        expect(contrast(Colors.white, SakuColors.dangerFill), greaterThan(4.5));
      });
    }
  });

  group('pilihan', () {
    testWidgets('mengikuti HP sampai dipilih sendiri, lalu diingat', (
      tester,
    ) async {
      final platform = tester.platformDispatcher;
      addTearDown(platform.clearPlatformBrightnessTestValue);
      platform.platformBrightnessTestValue = Brightness.dark;
      final appearance = await load();
      expect(appearance.mode, AppearanceMode.system);
      expect(AdaptiveColor.isDark, isTrue);

      platform.platformBrightnessTestValue = Brightness.light;
      expect(AdaptiveColor.isDark, isFalse);

      await appearance.select(AppearanceMode.dark);
      expect(AdaptiveColor.isDark, isTrue);
      platform.platformBrightnessTestValue = Brightness.dark;
      platform.platformBrightnessTestValue = Brightness.light;
      expect(AdaptiveColor.isDark, isTrue);

      expect((await load()).mode, AppearanceMode.dark);
    });
  });

  testWidgets('yang sudah tampil ikut berganti, isiannya tetap', (
    tester,
  ) async {
    const teks = Key('teks');
    const latar = Key('latar');
    final appearance = await load();
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              RepaintBoundary(
                key: teks,
                child: Text(
                  'M',
                  style: TextStyle(fontSize: 40, color: SakuColors.ink),
                ),
              ),
              RepaintBoundary(
                key: latar,
                child: DecoratedBox(
                  decoration: BoxDecoration(color: SakuColors.surface),
                  child: SizedBox.square(dimension: 20),
                ),
              ),
              TextField(),
            ],
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'kopi 15rb');

    Future<int> pixel(Key key) async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(key),
      );
      final color = await tester.runAsync(() async {
        final image = await boundary.toImage();
        final bytes = (await image.toByteData())!;
        final at =
            4 * (image.height ~/ 2 * image.width + image.width ~/ 2);
        final rgba = [for (var i = 0; i < 4; i++) bytes.getUint8(at + i)];
        image.dispose();
        return Color.fromARGB(rgba[3], rgba[0], rgba[1], rgba[2]).toARGB32();
      });
      return color!;
    }

    expect(await pixel(teks), 0xFF29222E);
    expect(await pixel(latar), 0xFFFFFFFF);
    await appearance.select(AppearanceMode.dark);
    await tester.pump();
    expect(await pixel(teks), 0xFFF6F1F8);
    expect(await pixel(latar), 0xFF1F1A24);
    expect(find.text('kopi 15rb'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('semua tab terbuka di mode gelap, dan bisa diganti dari Profil', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'rupopi_appearance_v1': 'dark'});
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final appearance = AppearanceProvider();
    await appearance.load();
    await tester.pumpWidget(RupopiApp(appearance: appearance));
    await tester.pumpAndSettle();
    for (final tab in ['Rencana', 'Dompet', 'Profil']) {
      await tester.tap(find.byTooltip(tab));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: tab);
    }

    final row = find.text('Tampilan');
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Terang'));
    await tester.pumpAndSettle();
    expect(AdaptiveColor.isDark, isFalse);
    // Halamannya tetap terbuka, tidak kembali ke Beranda.
    expect(find.text('Ikut HP'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
