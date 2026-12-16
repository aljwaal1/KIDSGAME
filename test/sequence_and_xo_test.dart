import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kids_games_arena/games/sequence_order_page.dart';
import 'package:kids_games_arena/games/tic_tac_toe_page.dart';
import 'package:kids_games_arena/services/score_service.dart';
import 'package:kids_games_arena/services/sound_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Sequence completion and XO win award once and stop input',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(440, 950);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    SharedPreferences.setMockInitialValues({});
    final sound = SoundService.instance;
    sound.levelNotifier.value = SoundLevel.muted;
    addTearDown(() => sound.levelNotifier.value = SoundLevel.medium);

    await tester.pumpWidget(const MaterialApp(home: SequenceOrderPage()));
    Future<void> moveUp(String text) async {
      final card =
          find.ancestor(of: find.text(text), matching: find.byType(Card));
      final up = find.descendant(
          of: card, matching: find.byIcon(Icons.keyboard_arrow_up_rounded));
      await tester.tap(up);
      await tester.pump();
    }

    await moveUp('نجهّز العجينة');
    await moveUp('نضعها في الفرن');
    await moveUp('نضعها في الفرن');
    final check = tester
        .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'تحقق من الترتيب'))
        .onPressed!;
    check();
    check();
    await tester.pump();
    expect(ScoreService.instance.starsNotifier.value, 3);
    expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'تم الحل'))
            .onPressed,
        isNull);

    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: TicTacToePage())));
    for (final index in [0, 3, 1, 4, 2, 5]) {
      await tester.tap(find.byKey(ValueKey('tic-tac-cell-$index')));
      await tester.pump();
    }
    expect(find.text('فاز اللاعب X 🎉'), findsOneWidget);
    expect(find.text('X'), findsNWidgets(4)); // Three cells and score heading.
    expect(ScoreService.instance.starsNotifier.value, 5);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
  });
}
