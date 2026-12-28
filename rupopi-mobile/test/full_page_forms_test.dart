import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuflow/main.dart';
import 'package:sakuflow/src/components/atoms/pill_button.dart';
import 'package:sakuflow/src/components/molecules/form_fields.dart';
import 'package:sakuflow/src/lib/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  void usePhone(WidgetTester tester, Size size) {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  testWidgets(
    'tombol simpan naik di atas papan ketik dan isian tetap terlihat',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      usePhone(tester, const Size(360, 640));
      await tester.pumpWidget(const RupopiApp());
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Rencana'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Target Baru'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);

      await tester.tap(find.byType(TextField).at(1));
      tester.view.viewInsets = const FakeViewPadding(bottom: 270 * 3);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(1), 'Laptop baru');
      await tester.pumpAndSettle();

      const keyboardTop = 640 - 270;
      final save = tester.getRect(
        find.widgetWithText(PillButton, 'Simpan Target'),
      );
      expect(save.bottom, lessThanOrEqualTo(keyboardTop));
      final field = tester.getRect(find.text('Laptop baru'));
      expect(field.bottom, lessThanOrEqualTo(save.top));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('nominal panjang mengecil, angka depannya tidak tersembunyi', (
    tester,
  ) async {
    usePhone(tester, const Size(320, 568));
    final controller = TextEditingController(text: '125.000');
    addTearDown(controller.dispose);

    Future<double> pumpAndMeasure() async {
      await tester.pumpWidget(
        MaterialApp(
          theme: SakuTheme.buildTheme(),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 568),
              textScaler: TextScaler.linear(1.4),
            ),
            child: Scaffold(
              body: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: AmountField(controller: controller, label: 'Nominal'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final scrollable = tester.state<ScrollableState>(
        find.descendant(
          of: find.byType(TextField),
          matching: find.byType(Scrollable),
        ),
      );
      expect(scrollable.position.maxScrollExtent, 0);
      expect(tester.takeException(), isNull);
      return tester.widget<TextField>(find.byType(TextField)).style!.fontSize!;
    }

    final short = await pumpAndMeasure();
    controller.text = '1.250.000.000';
    await tester.pumpWidget(const SizedBox());
    final long = await pumpAndMeasure();
    expect(long, lessThan(short));
  });

  testWidgets('kembali dari fitur di Semua Menu tetap di Semua Menu', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    usePhone(tester, const Size(360, 780));
    await tester.pumpWidget(const RupopiApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lainnya'));
    await tester.pumpAndSettle();
    for (final feature in ['Coba Dulu', 'Susun Ulang']) {
      await tester.tap(find.text(feature));
      await tester.pumpAndSettle();
      expect(find.text('Semua Menu'), findsNothing);
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      expect(find.text('Semua Menu'), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });
}
