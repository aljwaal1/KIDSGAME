import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kids_games_arena/games/arabic_letter_cards_page.dart';
import 'package:kids_games_arena/games/arabic_letter_coloring_page.dart';
import 'package:kids_games_arena/games/letter_bubbles_page.dart';
import 'package:kids_games_arena/services/arabic_letter_catalog.dart';
import 'package:kids_games_arena/services/sound_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
      'all three Arabic activities route their prompts to the embedded voice',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    SharedPreferences.setMockInitialValues({});
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in [
      'xyz.luan/audioplayers',
      'xyz.luan/audioplayers.global',
      'xyz.luan/audioplayers.global/events',
      for (final id in [
        'ui-effects',
        'action-effects',
        'impact-effects',
        'result-effects',
        'voice-assets'
      ])
        'xyz.luan/audioplayers/events/$id',
    ]) {
      messenger.setMockMethodCallHandler(
          MethodChannel(channel), (_) async => null);
    }
    const tts = MethodChannel('flutter_tts');
    final spoken = <String>[];
    messenger.setMockMethodCallHandler(tts, (call) async {
      if (call.method == 'getVoices')
        return [
          {
            'name': 'phone-local',
            'locale': 'ar-SA',
            'quality': 'high',
            'network_required': '0'
          },
        ];
      if (call.method == 'speak') spoken.add(call.arguments as String);
      return 1;
    });
    SoundService.instance.levelNotifier.value = SoundLevel.medium;
    for (final activity in [
      const ArabicLetterCardsPage(),
      const ArabicLetterColoringPage(),
      const BubbleLettersPage(),
    ]) {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Directionality(
                textDirection: TextDirection.rtl, child: activity)),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump();
      if (activity is BubbleLettersPage) {
        final target = tester.widget<Text>(find.byWidgetPredicate(
          (widget) =>
              widget is Text &&
              widget.style?.fontSize == 76 &&
              ArabicLetterCatalog.glyphs.contains(widget.data),
        ));
        expect(spoken.last, ArabicLetterCatalog.nameOf(target.data!));
      } else {
        expect(spoken.last, 'أَلِف');
      }

      // Remove the real screen before advancing time, including its observers.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(spoken, hasLength(3));
  });
}
