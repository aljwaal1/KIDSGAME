import 'package:flutter/foundation.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kids_games_arena/games/arabic_letter_cards_page.dart';
import 'package:kids_games_arena/services/sound_service.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;
  const ttsChannel = MethodChannel('flutter_tts');

  setUp(() {
    for (final channel in [
      'xyz.luan/audioplayers.global',
      'xyz.luan/audioplayers',
      'xyz.luan/audioplayers.global/events',
      for (final id in [
        'ui-effects',
        'action-effects',
        'impact-effects',
        'result-effects',
        'voice-assets',
      ])
        'xyz.luan/audioplayers/events/$id',
    ]) {
      messenger.setMockMethodCallHandler(
          MethodChannel(channel), (_) async => null);
    }
    SoundService.instance.levelNotifier.value = SoundLevel.medium;
  });

  testWidgets('Arabic cards say the full name and replace transient cards',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final spoken = <String>[];
    messenger.setMockMethodCallHandler(ttsChannel, (call) async {
      if (call.method == 'getVoices') {
        return [
          {
            'name': 'mock-ar-local',
            'locale': 'ar-SA',
            'quality': 'high',
            'network_required': '0',
          },
        ];
      }
      if (call.method == 'speak') spoken.add(call.arguments as String);
      return 1;
    });
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: ArabicLetterCardsPage(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    expect(spoken, ['أَلِف']);
    await tester.ensureVisible(find.text('التالي'));
    await tester.tap(find.text('التالي'));
    await tester.pump();
    await tester.tap(find.text('التالي'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(spoken, ['أَلِف', 'تَاء']);
    expect(find.text('3 من 28'), findsOneWidget);
    await tester.ensureVisible(find.text('استمع إلى تَاء'));
    await tester.tap(find.text('استمع إلى تَاء'));
    await tester.pump();
    expect(spoken, ['أَلِف', 'تَاء', 'تَاء']);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

}
