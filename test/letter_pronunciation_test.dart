import 'package:flutter/foundation.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kids_games_arena/games/arabic_letter_cards_page.dart';
import 'package:kids_games_arena/games/english_letter_cards_page.dart';
import 'package:kids_games_arena/services/letter_pronunciation.dart';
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

  test('fallback queries locales in priority order and speaks the Arabic name',
      () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final locales = <String>[];
    final spoken = <String>[];
    messenger.setMockMethodCallHandler(ttsChannel, (call) async {
      if (call.method == 'isLanguageAvailable') {
        final locale = call.arguments as String;
        locales.add(locale);
        return locale == 'ar-EG';
      }
      if (call.method == 'speak') spoken.add(call.arguments as String);
      return 1;
    });
    final voice =
        LetterPronunciation(recorded: (letter, arabic, current) async => false);
    await voice.speak(letter: 'ب', arabic: true);
    expect(locales, ['ar-SA', 'ar', 'ar-EG']);
    expect(spoken, ['بَاء']);
    voice.dispose();
  });

  test('disposing while native volume setup waits never starts speaking',
      () async {
    final entered = Completer<void>();
    final release = Completer<void>();
    final spoken = <String>[];
    messenger.setMockMethodCallHandler(ttsChannel, (call) async {
      if (call.method == 'isLanguageAvailable') return true;
      if (call.method == 'setVolume') {
        entered.complete();
        await release.future;
      }
      if (call.method == 'speak') spoken.add(call.arguments as String);
      return 1;
    });
    final voice =
        LetterPronunciation(recorded: (letter, arabic, current) async => false);
    final playback = voice.speak(letter: 'A', arabic: false);
    await entered.future;
    voice.dispose();
    release.complete();
    await playback;
    expect(spoken, isEmpty);
  });

  test('delayed old requests cannot replace new letters or survive mute',
      () async {
    final files = <String>[];
    final voice =
        LetterPronunciation(recorded: (letter, arabic, current) async {
      if (current()) files.add(letter);
      return true;
    });
    final old = voice.speak(
        letter: 'A', arabic: false, delay: const Duration(milliseconds: 40));
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await voice.speak(letter: 'B', arabic: false);
    await old;
    expect(files, ['B']);
    final mute = voice.speak(
        letter: 'C', arabic: false, delay: const Duration(milliseconds: 40));
    await Future<void>.delayed(const Duration(milliseconds: 5));
    SoundService.instance.levelNotifier.value = SoundLevel.muted;
    await mute;
    expect(files, ['B']);
    voice.dispose();
  });

  testWidgets(
      'stalled Android voice setup falls back without blocking subsequent letters',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final nativeVoice = Completer<int>();
    final commands = <String>[];
    final recordings = <String>[];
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
      if (call.method == 'setVoice') {
        commands.add('setVoice');
        return nativeVoice.future;
      }
      if (call.method == 'speak') commands.add(call.arguments as String);
      return 1;
    });
    final voice = LetterPronunciation(
      recorded: (letter, arabic, current) async {
        if (arabic && current()) recordings.add(letter);
        return true;
      },
    );
    final first = voice.speak(letter: 'ب', arabic: true);
    await tester.pump();
    expect(commands, ['setVoice']);
    await tester.pump(const Duration(milliseconds: 700));
    expect(recordings, ['ب']);
    await first;

    await voice.speak(letter: 'ت', arabic: true);
    expect(recordings, ['ب', 'ت']);
    expect(commands, ['setVoice']);

    nativeVoice.complete(1);
    await tester.pump();
    await voice.speak(letter: 'ث', arabic: true);
    expect(commands, ['setVoice', 'setVoice', 'ثَاء']);
    expect(recordings, ['ب', 'ت']);
    voice.dispose();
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

  testWidgets('English cards keep two stacked letters in LTR at small size',
      (tester) async {
    SoundService.instance.levelNotifier.value = SoundLevel.muted;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(const MaterialApp(home: EnglishLetterCardsPage()));
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.text('A')).dy,
        lessThan(tester.getCenter(find.text('a')).dy));
    expect(
        Directionality.of(tester.element(find.text('A'))), TextDirection.ltr);
    expect(find.text('Say A'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Say B'), findsOneWidget);
    expect(tester.getCenter(find.text('B')).dy,
        lessThan(tester.getCenter(find.text('b')).dy));
  });
}
