import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kids_games_arena/main.dart';
import 'package:kids_games_arena/services/letter_pronunciation.dart';
import 'package:kids_games_arena/services/sound_service.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;
  const tts = MethodChannel('flutter_tts');
  const audio = MethodChannel('xyz.luan/audioplayers');

  setUp(() {
    for (final channel in [
      'xyz.luan/audioplayers.global',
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
    messenger.setMockMethodCallHandler(audio, (_) async => null);
    SoundService.instance.levelNotifier.value = SoundLevel.medium;
  });

  testWidgets(
      'old Arabic prompt cannot start if Android backgrounded during voice setup',
      (tester) async {
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(const KidsGamesArenaApp());
    final unlockVolume = Completer<void>();
    var enteredVolume = false;
    final spoken = <String>[];
    messenger.setMockMethodCallHandler(tts, (call) async {
      if (call.method == 'getVoices') {
        return [
          {
            'name': 'mock-ar-local',
            'locale': 'ar-SA',
            'quality': 'high',
            'network_required': '0'
          },
        ];
      }
      if (call.method == 'setVolume' && !enteredVolume) {
        enteredVolume = true;
        await unlockVolume.future;
      }
      if (call.method == 'speak') spoken.add(call.arguments as String);
      return 1;
    });
    final voice =
        LetterPronunciation(recorded: (letter, arabic, current) async => false);
    final pending = voice.speak(letter: 'ب', arabic: true);
    await tester.pump();
    expect(enteredVolume, isTrue);

    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    unlockVolume.complete();
    await tester.pump();
    await pending;
    expect(spoken, isEmpty);

    expect(SoundService.instance.canPlay, isTrue);
    voice.dispose();
    await tester.pump();
  });
}
