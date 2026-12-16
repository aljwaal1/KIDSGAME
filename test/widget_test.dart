import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kids_games_arena/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Kids Games Arena starts and fits enlarged text on a small phone',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(const KidsGamesArenaApp());
    await tester.pumpAndSettle();
    expect(find.text('ملعب الأطفال'), findsOneWidget);
    final tabs = find.byKey(const ValueKey('home-section-tabs'));
    expect(tabs, findsOneWidget);
    await tester.ensureVisible(find.text('تراث'));
    await tester.tap(find.text('تراث'));
    await tester.pumpAndSettle();
    expect(find.text('السيجا'), findsOneWidget);
  });
}
