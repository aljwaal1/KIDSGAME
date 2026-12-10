import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kids_games_arena/main.dart';
import 'package:kids_games_arena/services/sound_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> openArabicCards(WidgetTester tester,
    {double height = 640, double scale = 1}) async {
  SharedPreferences.setMockInitialValues({});
  SoundService.instance.levelNotifier.value = SoundLevel.muted;
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(320, height);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(const KidsGamesArenaApp());
  await tester.pumpAndSettle();
  final homeScroll = find
      .descendant(
        of: find.byType(ListView).first,
        matching: find.byType(Scrollable),
      )
      .first;
  final education = find.text('التعليم');
  await tester.scrollUntilVisible(education, 90, scrollable: homeScroll);
  await tester.ensureVisible(education);
  await tester.tap(education);
  await tester.pumpAndSettle();
  final cards = find.text('بطاقات الحروف العربية');
  await tester.scrollUntilVisible(cards, 90, scrollable: homeScroll);
  await tester.ensureVisible(cards);
  await tester.tap(cards);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
      'Arabic cards fit and have usable controls on a compact phone with enlarged text',
      (tester) async {
    await openArabicCards(tester, height: 568, scale: 1.6);
    expect(find.byKey(const ValueKey<String>('أ')), findsOneWidget);
    await tester.ensureVisible(find.text('التالي'));
    await tester.pumpAndSettle();
    expect(find.text('التالي').hitTestable(), findsOneWidget);
    expect(find.byTooltip('مستوى الصوت: كتم').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('RTL swipe and next button follow the same Arabic letter order',
      (tester) async {
    await openArabicCards(tester);
    final first = find.byKey(const ValueKey<String>('أ'));
    await tester.fling(first, const Offset(134, 0), 850);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('ب')), findsOneWidget);
    expect(find.text('2 من 28'), findsOneWidget);
    final material =
        MaterialLocalizations.of(tester.element(find.text('2 من 28')));
    expect(material.formatDecimal(123), '123');
    expect(find.textContaining(RegExp(r'[٠-٩۰-۹]')), findsNothing);
    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('ت')), findsOneWidget);
  });

  testWidgets('short landscape can scroll to the same next action',
      (tester) async {
    await openArabicCards(tester);
    tester.view.physicalSize = const Size(640, 320);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    await tester.pumpAndSettle();
    final next = find.text('التالي');
    await tester.ensureVisible(next);
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('ب')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Arabic glyph retains at least 4.5:1 contrast across its rotating cards',
      (tester) async {
    await openArabicCards(tester);
    for (final letter in ['أ', 'ب', 'ت', 'ث', 'ج', 'ح']) {
      final card = tester.widget<Container>(find.byKey(ValueKey(letter)));
      final gradient = (card.decoration as BoxDecoration).gradient!;
      final glyph = find.descendant(
          of: find.byKey(ValueKey(letter)), matching: find.text(letter));
      final foreground = tester.widget<Text>(glyph).style!.color!;
      for (final color in gradient.colors) {
        final luminances = [
          foreground.computeLuminance(),
          color.computeLuminance()
        ]..sort();
        expect((luminances.last + .05) / (luminances.first + .05),
            greaterThanOrEqualTo(4.5),
            reason: 'card $letter: $color');
      }
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();
    }
  });
}
