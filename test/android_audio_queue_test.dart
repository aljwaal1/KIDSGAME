import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kids_games_arena/services/sound_service.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;

  test(
      'a stopped in-flight Android effect cannot resume, and the next cue still plays',
      () async {
    final dir = await Directory.systemTemp.createTemp('kids-background-audio');
    addTearDown(() => dir.delete(recursive: true));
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
    messenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => dir.path);
    final atSource = Completer<void>();
    final unlockSource = Completer<void>();
    final resumes = <String>[];
    messenger.setMockMethodCallHandler(
        const MethodChannel('xyz.luan/audioplayers'), (call) async {
      final id = (call.arguments as Map?)?['playerId'] as String?;
      if (call.method == 'setSourceUrl') {
        if (!atSource.isCompleted) atSource.complete();
        await unlockSource.future;
        await messenger.handlePlatformMessage(
          'xyz.luan/audioplayers/events/$id',
          const StandardMethodCodec().encodeSuccessEnvelope(
            {'event': 'audio.onPrepared', 'value': true},
          ),
          (_) {},
        );
      }
      if (call.method == 'resume' && id != null) resumes.add(id);
      return call.method == 'getCurrentPosition' ? 0 : null;
    });

    final sound = SoundService.instance;
    final pending = sound.play('tap.wav');
    await atSource.future.timeout(const Duration(seconds: 6));
    final stop = sound.stopAll();
    unlockSource.complete();
    expect(await pending, isFalse);
    await stop;
    expect(resumes, isEmpty);
    expect(await sound.play('tap.wav'), isTrue);
    expect(resumes, ['ui-effects']);
    await sound.stopAll();
    await sound.dispose();
  });
}
