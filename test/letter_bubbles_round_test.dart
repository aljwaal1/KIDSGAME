import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kids_games_arena/games/letter_bubbles_page.dart';
import 'package:kids_games_arena/services/arabic_letter_catalog.dart';
import 'package:kids_games_arena/services/score_service.dart';
import 'package:kids_games_arena/services/sound_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _AlwaysFirstRandom implements Random {
  @override
  bool nextBool() => false;

  @override
  double nextDouble() => 0;

  @override
  int nextInt(int max) => 0;
}

class _RoundRandom extends _AlwaysFirstRandom {
  int _draw = 0;

  @override
  int nextInt(int max) => _draw++ % max;
}

Finder _choices() => find.byWidgetPredicate(
      (widget) =>
          widget is Text &&
          widget.style?.fontSize == 42 &&
          ArabicLetterCatalog.glyphs.contains(widget.data),
    );

Future<void> _open(WidgetTester tester, {Random? random}) async {
  SharedPreferences.setMockInitialValues({});
  await SharedPreferences.getInstance();
  await ScoreService.instance.init();
  final sound = SoundService.instance;
  final oldLevel = sound.levelNotifier.value;
  sound.levelNotifier.value = SoundLevel.muted;
  addTearDown(() => sound.levelNotifier.value = oldLevel);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: BubbleLettersPage(random: random ?? _AlwaysFirstRandom()),
      ),
    ),
  ));
  await tester.pump(const Duration(milliseconds: 250));
}

List<String> _letters(WidgetTester tester) =>
    tester.widgetList<Text>(_choices()).map((widget) => widget.data!).toList();

void main() {
  testWidgets(
      'real taps cannot change score or mistakes after the round resolves',
      (tester) async {
    await _open(tester, random: _RoundRandom());
    final before = ScoreService.instance.starsNotifier.value;
    final wrong = _letters(tester).firstWhere((letter) => letter != 'أ');
    await tester.tap(find.text('أ').last);
    // Two taps happen before the next rendered frame and must still count only once.
    await tester.tap(find.text('أ').last);
    await tester.tap(find.text(wrong));
    await tester.pump();
    expect(find.textContaining('النقاط: 1  •  متتالية: 1'), findsOneWidget);
    expect(find.text('الأخطاء: 0'), findsOneWidget);
    expect(ScoreService.instance.starsNotifier.value, before + 1);
    await tester.pump(const Duration(milliseconds: 1400));
    await tester.pump(const Duration(milliseconds: 250));
    expect(_letters(tester), hasLength(3));
    expect(find.textContaining('النقاط: 1  •  متتالية: 1'), findsOneWidget);
  });

  testWidgets(
      'one correct bubble and distinct alternatives even with repeated random draws',
      (tester) async {
    await _open(tester);
    final letters = _letters(tester);
    expect(letters, hasLength(3));
    expect(letters.toSet(), hasLength(3));
    expect(letters.where((letter) => letter == 'أ'), hasLength(1));
  });
}
