import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kids_games_arena/games/memory_pairs_page.dart';
import 'package:kids_games_arena/games/mini_sudoku_page.dart';
import 'package:kids_games_arena/games/smart_maze_page.dart';
import 'package:kids_games_arena/services/score_service.dart';
import 'package:kids_games_arena/services/sound_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('rounds commit once before audio and ignore stale feedback',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(440, 1000);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final sound = SoundService.instance;
    sound.levelNotifier.value = SoundLevel.muted;
    addTearDown(() => sound.levelNotifier.value = SoundLevel.medium);

    await tester.pumpWidget(const MaterialApp(home: MemoryPairsPage()));
    final hiddenBefore =
        find.byIcon(Icons.question_mark_rounded).evaluate().length;
    final first = find.byKey(const ValueKey('memory-card-0'));
    final tap = tester.widget<InkWell>(first).onTap!;
    for (var i = 0; i < 10; i++) {
      tap();
    }
    await tester.pump();
    expect(find.textContaining('الحركات: 0'), findsOneWidget);
    expect(find.byIcon(Icons.question_mark_rounded),
        findsNWidgets(hiddenBefore - 1));

    // Start a second selection and replace the page before delayed feedback.
    final second = find.byKey(const ValueKey('memory-card-1'));
    tester.widget<InkWell>(second).onTap!();
    await tester.pumpWidget(const MaterialApp(home: MiniSudokuPage()));
    await tester.pump(const Duration(milliseconds: 700));

    final sudokuFill = <int, int>{
      1: 2,
      2: 3,
      4: 3,
      7: 2,
      8: 2,
      11: 3,
      13: 3,
      14: 2
    };
    for (final cell in sudokuFill.entries) {
      final target = find.byKey(ValueKey('sudoku-cell-${cell.key}'));
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pump();
      final number = find.widgetWithText(FilledButton, '${cell.value}');
      await tester.ensureVisible(number);
      final answer = tester.widget<FilledButton>(number).onPressed!;
      answer();
      answer();
      await tester.pump();
    }
    expect(find.textContaining('اكتملت اللوحة'), findsOneWidget);
    expect(ScoreService.instance.starsNotifier.value, 5);

    await tester.pumpWidget(const MaterialApp(home: SmartMazePage()));
    final towardRightEdge = find.byIcon(Icons.keyboard_arrow_left_rounded);
    final down = find.byIcon(Icons.keyboard_arrow_down_rounded);
    await tester.ensureVisible(towardRightEdge);
    final across = tester
        .widget<IconButton>(
          find.ancestor(of: towardRightEdge, matching: find.byType(IconButton)),
        )
        .onPressed!;
    final descend = tester
        .widget<IconButton>(
          find.ancestor(of: down, matching: find.byType(IconButton)),
        )
        .onPressed!;
    for (var turn = 0; turn < 4; turn++) {
      across();
    }
    for (var turn = 0; turn < 4; turn++) {
      descend();
    }
    descend();
    await tester.pump();
    expect(find.textContaining('وصلت إلى النجمة'), findsOneWidget);
    expect(ScoreService.instance.starsNotifier.value, 10);
  });
}
