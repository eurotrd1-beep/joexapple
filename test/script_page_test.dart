import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:joexnwe/design/design_system.dart';
import 'package:joexnwe/screens/apple_screen.dart';

const sizes = <String, Size>{
  'small': Size(320, 568),
  'medium': Size(390, 844),
  'tablet': Size(768, 1024),
};

Future<void> _pump(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  // الخطوط قبل اول اطار كما في main.dart، والا قيست الصفحة بخط بديل اعرض
  await tester.runAsync(preloadBrandFonts);
  await tester.pumpWidget(const MaterialApp(home: JoeXApplePage()));
  await tester.pump(const Duration(milliseconds: 300));
}

Finder get _btn => find.byKey(const ValueKey('pk-btn'));

/// علامات الصح داخل صف (1..10)
Finder _checks(int row) => find.descendant(
  of: find.byKey(ValueKey('pk-row-$row')),
  matching: find.byIcon(Icons.check_rounded),
);

Future<void> _wait(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppPrefs.instance.reset();
  });

  for (final entry in sizes.entries) {
    testWidgets('the board page renders at ${entry.key}', (tester) async {
      await _pump(tester, entry.value);

      // الرأس: الدعم وقناتانا ايقونات واللغة
      for (final k in [
        'support-btn',
        'channel-telegram',
        'channel-youtube',
        'lang-toggle',
      ]) {
        expect(find.byKey(ValueKey(k)), findsOneWidget);
      }
      // عشرة صفوف مرقمة، في اول كل صف تفاحة، وخمس خانات
      for (var r = 1; r <= 10; r++) {
        expect(find.byKey(ValueKey('pk-row-$r')), findsOneWidget);
        for (var i = 0; i < 5; i++) {
          expect(find.byKey(ValueKey('pk-cell-$r-$i')), findsOneWidget);
        }
      }
      for (final name in ['الأول', 'الخامس', 'العاشر']) {
        expect(find.text(name), findsOneWidget);
      }
      expect(
        find.image(const AssetImage('assets/cell_apple.png')),
        findsNWidgets(10),
      );
      // العاشر فوق والاول تحت
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('pk-row-10'))).dy,
        lessThan(tester.getTopLeft(find.byKey(const ValueKey('pk-row-1'))).dy),
      );
      // قبل اول جولة لا علامات
      expect(find.byIcon(Icons.check_rounded), findsNothing);
      expect(find.text('جولة جديدة'), findsOneWidget);
      // عبارة العشوائية محذوفة حسب طلب المستخدم
      expect(find.byKey(const ValueKey('pk-note')), findsNothing);
      expect(find.textContaining('عشوائيًا'), findsNothing);
      expect(find.text('انضم لقناة التليجرام'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a new round marks one cell per row, from the first up', (
    tester,
  ) async {
    await _pump(tester, sizes['medium']!);

    await tester.tap(_btn);
    await tester.pump();
    await _wait(tester, 500);
    // الاول ظهر والعاشر لم يظهر بعد
    expect(_checks(1), findsOneWidget);
    expect(_checks(10), findsNothing);

    await _wait(tester, 4500);
    for (var r = 1; r <= 10; r++) {
      expect(_checks(r), findsOneWidget, reason: 'row $r');
    }
    expect(find.text('جولة جديدة'), findsOneWidget);

    // محفوظ على الموبايل
    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString('pick_state')!) as Map;
    expect((saved['path'] as List).length, 10);
    expect(saved['round'], 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('another round clears the board then fills it again', (
    tester,
  ) async {
    await _pump(tester, sizes['medium']!);
    await tester.tap(_btn);
    await tester.pump();
    await _wait(tester, 5000);

    await tester.tap(_btn);
    await tester.pump();
    await _wait(tester, 300);
    // العلامات القديمة ذابت والجولة الجديدة لم تصل الى العاشر
    expect(_checks(10), findsNothing);
    expect(_checks(5), findsNothing);

    await _wait(tester, 5000);
    for (var r = 1; r <= 10; r++) {
      expect(_checks(r), findsOneWidget, reason: 'row $r');
    }
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('pick_state'), contains('"round":2'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the last round comes back when the page opens', (tester) async {
    SharedPreferences.setMockInitialValues({
      'pick_state': jsonEncode({
        'round': 3,
        'path': [0, 1, 2, 3, 4, 4, 3, 2, 1, 0],
      }),
    });
    await _pump(tester, sizes['medium']!);
    await _wait(tester, 800);
    for (final (row, cell) in [(1, 0), (3, 2), (5, 4), (10, 0)]) {
      expect(
        find.descendant(
          of: find.byKey(ValueKey('pk-cell-$row-$cell')),
          matching: find.byIcon(Icons.check_rounded),
        ),
        findsOneWidget,
        reason: 'row $row',
      );
    }
    expect(find.byIcon(Icons.check_rounded), findsNWidgets(10));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a saved one-row game from the old page starts empty', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'pick_state': jsonEncode({
        'round': 2,
        'row': 4,
        'cell': 1,
        'end': '',
        'done': [],
      }),
    });
    await _pump(tester, sizes['medium']!);
    expect(find.byIcon(Icons.check_rounded), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the Telegram button floats small at the bottom right', (
    tester,
  ) async {
    const size = Size(390, 844);
    await _pump(tester, size);
    await _wait(tester, 800);
    final tg = find.byKey(const ValueKey('tg-float'));
    expect(tg, findsOneWidget);
    final br = tester.getBottomRight(tg);
    expect(br.dx, closeTo(size.width - 16, 1));
    expect(br.dy, closeTo(size.height - 16, 1));
    final s = tester.getSize(tg);
    expect(s.height, lessThanOrEqualTo(44));
    expect(s.width, lessThan(size.width * 0.6));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the board speaks English too', (tester) async {
    AppPrefs.instance.reset(lang: 'en');
    await _pump(tester, sizes['small']!);
    expect(find.text('1st'), findsOneWidget);
    expect(find.text('10th'), findsOneWidget);
    expect(find.text('New round'), findsOneWidget);
    expect(find.text('Join our Telegram'), findsOneWidget);
    expect(find.textContaining('at random'), findsNothing);
    // على الشاشة الصغيرة الزر تحت اللوحة
    await tester.ensureVisible(_btn);
    await tester.pump();
    await tester.tap(_btn);
    await tester.pump();
    await _wait(tester, 5000);
    expect(find.byIcon(Icons.check_rounded), findsNWidgets(10));
    expect(tester.takeException(), isNull);
  });
}
