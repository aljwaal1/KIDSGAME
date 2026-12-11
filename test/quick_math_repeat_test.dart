import 'package:kids_games_arena/games/quick_math_page.dart';
import 'package:kids_games_arena/services/score_service.dart';
import 'package:kids_games_arena/services/sound_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('math expression keeps left-to-right reading in the Arabic UI',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: QuickMathPage(),
      ),
    ));
    final question = tester.widget<Text>(find.textContaining('= ؟'));
    expect(question.textDirection, TextDirection.ltr);
    expect(question.data, matches(RegExp(r'^\d+ [+-] \d+ = ؟$')));
  });

  testWidgets('rapid repeats of a correct answer award exactly one star',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final sound = SoundService.instance;
    final oldLevel = sound.levelNotifier.value;
    sound.levelNotifier.value = SoundLevel.muted;
    addTearDown(() => sound.levelNotifier.value = oldLevel);
    final before = ScoreService.instance.starsNotifier.value;

    await tester.pumpWidget(const MaterialApp(home: QuickMathPage()));
    final question = tester.widget<Text>(find.textContaining('= ؟')).data!;
    final expression = RegExp(r'(\d+) ([+-]) (\d+)').firstMatch(question)!;
    final a = int.parse(expression[1]!);
    final b = int.parse(expression[3]!);
    final answer = expression[2] == '+' ? a + b : a - b;
    final label = find.text('$answer');
    final button =
        find.ancestor(of: label, matching: find.byType(FilledButton));
    final onPressed = tester.widget<FilledButton>(button).onPressed!;
    for (var i = 0; i < 10; i++) {
      onPressed();
    }
    await tester.pumpAndSettle();
    expect(ScoreService.instance.starsNotifier.value, before + 1);
    expect(find.text('النقاط: 1'), findsOneWidget);
  });
}
