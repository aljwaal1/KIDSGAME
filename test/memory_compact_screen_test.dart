import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kids_games_arena/games/memory_pairs_page.dart';
import 'package:kids_games_arena/services/sound_service.dart';

void main() {
  testWidgets('expert memory cards stay tappable on a short Android screen',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 420);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final sound = SoundService.instance;
    final oldVolume = sound.levelNotifier.value;
    sound.levelNotifier.value = SoundLevel.muted;
    addTearDown(() => sound.levelNotifier.value = oldVolume);
    await tester.pumpWidget(const MaterialApp(home: MemoryPairsPage()));
    await tester.tap(find.text('خبير 48'));
    await tester.pumpAndSettle();
    final first = find.byKey(const ValueKey('memory-card-0'));
    expect(tester.getSize(first).shortestSide, greaterThanOrEqualTo(48));
    final last = find.byKey(const ValueKey('memory-card-47'));
    // Lazy grids may build an off-screen card in their cache. Use real swipes
    // and require a hit-testable center before tapping the last card.
    for (var attempt = 0; attempt < 5 && last.hitTestable().evaluate().isEmpty; attempt++) {
      await tester.drag(find.byType(GridView), const Offset(0, -200));
      await tester.pumpAndSettle();
    }
    expect(last.hitTestable(), findsOneWidget);
    await tester.tap(last.hitTestable());
    await tester.pumpAndSettle();
    expect(find.descendant(of: last, matching: find.byIcon(Icons.question_mark_rounded)),
        findsNothing);
    expect(tester.takeException(), isNull);
  });
}
