import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kids_games_arena/services/letter_pronunciation.dart';
import 'package:kids_games_arena/services/sound_service.dart';

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const tts = MethodChannel('flutter_tts');

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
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
    SoundService.instance.levelNotifier.value = SoundLevel.medium;
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    SoundService.instance.levelNotifier.value = SoundLevel.medium;
    messenger.setMockMethodCallHandler(tts, null);
  });

  test(
      'Android picks the highest quality installed offline Arabic voice and speaks the full name',
      () async {
    var recordings = 0;
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(tts, (call) async {
      calls.add(call);
      if (call.method == 'getVoices') {
        return [
          {
            'name': 'cloud',
            'locale': 'ar-SA',
            'quality': 'very high',
            'network_required': '1'
          },
          {
            'name': 'not-installed',
            'locale': 'ar-SA',
            'quality': 'very high',
            'network_required': '0',
            'features': 'embeddedTts\tnotInstalled'
          },
          {
            'name': 'unknown-network',
            'locale': 'ar-SA',
            'quality': 'very high'
          },
          {
            'name': 'wrong-language',
            'locale': 'en-US',
            'quality': 'very high',
            'network_required': '0'
          },
          {
            'name': 'slower',
            'locale': 'ar-EG',
            'quality': 'high',
            'latency': 'high',
            'network_required': '0'
          },
          {
            'name': 'preferred',
            'locale': 'ar-EG',
            'quality': 'high',
            'latency': 'low',
            'network_required': '0'
          },
          {
            'name': 'basic',
            'locale': 'ar-SA',
            'quality': 'normal',
            'network_required': '0'
          },
        ];
      }
      return 1;
    });
    final voice =
        LetterPronunciation(recorded: (letter, arabic, current) async {
      recordings++;
      return true;
    });
    await voice.speak(letter: 'ب', arabic: true);
    expect(recordings, 0);
    expect(calls.singleWhere((c) => c.method == 'setVoice').arguments,
        {'name': 'preferred', 'locale': 'ar-EG'});
    expect(calls.singleWhere((c) => c.method == 'speak').arguments, 'بَاء');
    expect(
        calls.singleWhere((c) => c.method == 'setSpeechRate').arguments, .43);
    voice.dispose();
    await Future<void>.delayed(Duration.zero);
  });

  test('network-only or rejected voice falls back to one existing recording',
      () async {
    final played = <String>[];
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(tts, (call) async {
      calls.add(call);
      if (call.method == 'getVoices')
        return [
          {
            'name': 'server',
            'locale': 'ar-SA',
            'quality': 'very high',
            'network_required': '1'
          },
          {
            'name': 'rejected',
            'locale': 'ar-AE',
            'quality': 'high',
            'network_required': '0'
          },
        ];
      if (call.method == 'setVoice') return 0;
      return 1;
    });
    final voice =
        LetterPronunciation(recorded: (letter, arabic, current) async {
      if (current()) played.add(letter);
      return true;
    });
    await voice.speak(letter: 'ت', arabic: true);
    expect(played, ['ت']);
    expect(calls.where((c) => c.method == 'setVoice').single.arguments,
        {'name': 'rejected', 'locale': 'ar-AE'});
    expect(calls.where((c) => c.method == 'speak' || c.method == 'setLanguage'),
        isEmpty);
    voice.dispose();
    await Future<void>.delayed(Duration.zero);
  });

  test('mute while native voice inventory is pending drops the request',
      () async {
    final present = Completer<void>();
    final inventory = Completer<List<Map<String, String>>>();
    final calls = <String>[];
    messenger.setMockMethodCallHandler(tts, (call) async {
      calls.add(call.method);
      if (call.method == 'getVoices') {
        present.complete();
        return inventory.future;
      }
      return 1;
    });
    var recordings = 0;
    final voice =
        LetterPronunciation(recorded: (letter, arabic, current) async {
      recordings++;
      return true;
    });
    final request = voice.speak(letter: 'أ', arabic: true);
    await present.future.timeout(const Duration(seconds: 2));
    SoundService.instance.levelNotifier.value = SoundLevel.muted;
    inventory.complete([
      {
        'name': 'sa-local',
        'locale': 'ar-SA',
        'quality': 'high',
        'network_required': '0'
      }
    ]);
    await request;
    expect(recordings, 0);
    expect(
        calls.where((name) => name == 'setVoice' || name == 'speak'), isEmpty);
    voice.dispose();
  });
  test('a newer Arabic letter cannot inherit an old pending setVoice request',
      () async {
    final entered = Completer<void>();
    final allowVoice = Completer<void>();
    final spoken = <String>[];
    var selections = 0;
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
      if (call.method == 'setVoice' && ++selections == 1) {
        entered.complete();
        await allowVoice.future;
      }
      if (call.method == 'speak') spoken.add(call.arguments as String);
      return 1;
    });
    final voice =
        LetterPronunciation(recorded: (letter, arabic, current) async => false);
    final old = voice.speak(letter: 'ب', arabic: true);
    await entered.future.timeout(const Duration(seconds: 2));
    final latest = voice.speak(letter: 'ت', arabic: true);
    await Future<void>.delayed(Duration.zero);
    expect(selections, 1);
    allowVoice.complete();
    await Future.wait([old, latest]);
    expect(selections, 2);
    expect(spoken, ['تَاء']);
    voice.dispose();
    await Future<void>.delayed(Duration.zero);
  });
}
