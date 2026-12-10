import 'dart:io';
import 'dart:typed_data' show Endian;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kids_games_arena/services/letter_pronunciation.dart';

ByteData pcmSamples(ByteData wav) {
  for (var offset = 12; offset + 8 <= wav.lengthInBytes;) {
    final size = wav.getUint32(offset + 4, Endian.little);
    final key = String.fromCharCodes(
        wav.buffer.asUint8List(wav.offsetInBytes + offset, 4));
    if (key == 'data') {
      return ByteData.view(wav.buffer, wav.offsetInBytes + offset + 8, size);
    }
    offset += 8 + size + (size.isOdd ? 1 : 0);
  }
  throw FormatException('WAV has no samples');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
      'the Arabic recording bank has decoder preroll and intact, unclipped PCM speech',
      () async {
    final signatures = <int>{};
    for (var index = 1; index <= 28; index++) {
      final number = index.toString().padLeft(2, '0');
      final path = 'assets/sounds/letter_ar_$number.wav';
      final wav = await rootBundle.load(path);
      expect(wav.getUint16(20, Endian.little), 1, reason: path);
      expect(wav.getUint16(22, Endian.little), 1, reason: path);
      expect(wav.getUint32(24, Endian.little), 22050, reason: path);
      expect(wav.getUint16(34, Endian.little), 16, reason: path);
      final samples = pcmSamples(wav);
      expect(samples.lengthInBytes / 2 / 22050, inInclusiveRange(.5, .95),
          reason: path);
      // The platform may take a moment to open the audio output. No letter
      // consonant or high-amplitude first sample should occupy this preroll.
      for (var i = 0; i < (22050 * .040).floor(); i++) {
        expect(samples.getInt16(i * 2, Endian.little), 0, reason: path);
      }
      var peak = 0;
      var signature = 0;
      for (var offset = 0; offset < samples.lengthInBytes; offset += 2) {
        final value = samples.getInt16(offset, Endian.little);
        if (value.abs() > peak) peak = value.abs();
        signature = (signature * 31 + value) & 0x7fffffff;
      }
      expect(peak, greaterThan(15000), reason: path);
      expect(peak, lessThan(32760), reason: path);
      expect(signatures.add(signature), isTrue, reason: 'duplicate: $path');
    }
  });
  test('Arabic Baa loads its bundled file and resumes the real voice channel',
      () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final dir =
        await Directory.systemTemp.createTemp('kidsgame-letter-playback');
    addTearDown(() => dir.delete(recursive: true));
    final calls = <MethodCall>[];
    final ttsCalls = <MethodCall>[];
    const voiceId = 'voice-assets';
    for (final channel in [
      'xyz.luan/audioplayers.global',
      'xyz.luan/audioplayers.global/events',
      for (final id in [
        'ui-effects',
        'action-effects',
        'impact-effects',
        'result-effects',
        voiceId
      ])
        'xyz.luan/audioplayers/events/$id',
    ]) {
      messenger.setMockMethodCallHandler(
          MethodChannel(channel), (_) async => null);
    }
    messenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => dir.path);
    messenger.setMockMethodCallHandler(const MethodChannel('flutter_tts'),
        (call) async {
      ttsCalls.add(call);
      return 1;
    });
    messenger.setMockMethodCallHandler(
        const MethodChannel('xyz.luan/audioplayers'), (call) async {
      calls.add(call);
      if (call.method == 'setSourceUrl') {
        await messenger.handlePlatformMessage(
          'xyz.luan/audioplayers/events/$voiceId',
          const StandardMethodCodec().encodeSuccessEnvelope(
            {'event': 'audio.onPrepared', 'value': true},
          ),
          (_) {},
        );
      }
      return call.method == 'getCurrentPosition' ? 0 : null;
    });
    final voice = LetterPronunciation();
    await voice.speak(letter: 'ب', arabic: true);
    final source = calls
        .singleWhere((call) => call.method == 'setSourceUrl')
        .arguments as Map;
    expect(source['playerId'], voiceId);
    expect(source['url'], endsWith('/sounds/letter_ar_02.wav'));
    final exists = await File(source['url'] as String).exists();
    expect(exists, isTrue);
    final resume = calls.singleWhere((call) => call.method == 'resume');
    expect((resume.arguments as Map)['playerId'], voiceId);
    expect(ttsCalls.where((call) => call.method == 'speak'), isEmpty);
    voice.dispose();
    await Future<void>.delayed(Duration.zero);
  });
}
