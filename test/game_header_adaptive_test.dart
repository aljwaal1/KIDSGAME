import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/widgets/game_header.dart';

void main() {
  testWidgets('game header wraps large Arabic text and keeps reset reachable',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 480));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var resets = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: MediaQuery(
            data: const MediaQueryData(
                size: Size(320, 480), textScaler: TextScaler.linear(2)),
            child: Scaffold(
              body: GameHeader(
                title: 'الهوكي الهوائي',
                subtitle: 'الأول الذي يسجل 5 أهداف يفوز',
                color: const Color(0xFFF97316),
                onReset: () => resets++,
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final reset = find.byTooltip('إعادة اللعبة');
    expect(reset.hitTestable(), findsOneWidget);
    await tester.tap(reset);
    expect(resets, 1);
  });
}
