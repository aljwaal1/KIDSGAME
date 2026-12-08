import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kids_games_arena/services/sound_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('four levels have ordered gains and selections survive reload',
      () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in [
      'xyz.luan/audioplayers.global',
      'xyz.luan/audioplayers',
      'xyz.luan/audioplayers.global/events',
      for (final id in [
        'ui-effects',
        'action-effects',
        'impact-effects',
        'result-effects',
        'voice-assets'
      ])
        'xyz.luan/audioplayers/events/$id'
    ]) {
      messenger.setMockMethodCallHandler(
          MethodChannel(channel), (_) async => null);
    }
    SharedPreferences.setMockInitialValues({});
    final settings = SoundService.instance;
    await settings.init();
    expect(settings.levelNotifier.value, SoundLevel.medium);
    final factors = <double>[];
    for (final level in SoundLevel.values) {
      await settings.setLevel(level);
      factors.add(settings.levelFactor);
      await settings.init();
      expect(settings.levelNotifier.value, level);
    }
    expect(factors, [1.0, .65, .35, 0.0]);
    await settings.setLevel(SoundLevel.medium);
    final muting = settings.setLevel(SoundLevel.muted);
    final unmuting = settings.setLevel(SoundLevel.high);
    await Future.wait([muting, unmuting]);
    await settings.init();
    expect(settings.levelNotifier.value, SoundLevel.high);
    expect(settings.mutedNotifier.value, isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('sound_level'), 'high');
    expect(prefs.getBool('sound_muted'), isFalse);
    await settings.dispose();
  });
}
