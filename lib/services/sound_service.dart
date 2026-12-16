import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'game_audio_catalog.dart';
import 'game_audio_event.dart';

enum SoundLevel { high, medium, low, muted }

class SoundService {
  SoundService._();
  static final SoundService instance = SoundService._();

  final Map<AudioChannel, AudioPlayer> _players = <AudioChannel, AudioPlayer>{
    AudioChannel.ui: AudioPlayer(playerId: 'ui-effects'),
    AudioChannel.action: AudioPlayer(playerId: 'action-effects'),
    AudioChannel.impact: AudioPlayer(playerId: 'impact-effects'),
    AudioChannel.result: AudioPlayer(playerId: 'result-effects'),
    AudioChannel.voice: AudioPlayer(playerId: 'voice-assets'),
  };
  final Map<GameSoundEvent, DateTime> _lastPlayed =
      <GameSoundEvent, DateTime>{};
  final _foreground = ValueNotifier<bool>(true);
  final _channelEpochs = <AudioChannel, int>{};
  final _channelQueues = <AudioChannel, Future<void>>{};

  final ValueNotifier<SoundLevel> levelNotifier =
      ValueNotifier<SoundLevel>(SoundLevel.medium);
  final ValueNotifier<bool> mutedNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<String?> lastErrorNotifier = ValueNotifier<String?>(null);
  SoundLevel _lastAudibleLevel = SoundLevel.medium;
  Future<void> _saveLevel = Future<void>.value();

  bool get isMuted => levelNotifier.value == SoundLevel.muted;
  bool get canPlay => _foreground.value && !isMuted;
  ValueListenable<bool> get foregroundNotifier => _foreground;

  Future<void> setForeground(bool foreground) async {
    if (_foreground.value == foreground) return;
    // Invalidate work synchronously. A fast resume must not restart a command
    // that began before the app was hidden.
    _foreground.value = foreground;
    if (!foreground) {
      _lastPlayed.clear();
      try {
        await stopAll();
      } catch (error) {
        debugPrint('تعذر إيقاف الصوت في الخلفية: $error');
      }
    }
  }

  double get levelFactor => switch (levelNotifier.value) {
        SoundLevel.high => 1.0,
        SoundLevel.medium => .65,
        SoundLevel.low => .35,
        SoundLevel.muted => 0.0,
      };

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final savedLevel = _parseLevel(prefs.getString('sound_level'));
    final legacyMuted = prefs.getBool('sound_muted') ?? false;
    final initialLevel =
        savedLevel ?? (legacyMuted ? SoundLevel.muted : SoundLevel.medium);
    levelNotifier.value = initialLevel;
    mutedNotifier.value = initialLevel == SoundLevel.muted;
    if (initialLevel != SoundLevel.muted) _lastAudibleLevel = initialLevel;
    await Future.wait(_players.entries.map((entry) async {
      await entry.value.setReleaseMode(ReleaseMode.stop);
      await entry.value.setPlayerMode(
        entry.key == AudioChannel.result || entry.key == AudioChannel.voice
            ? PlayerMode.mediaPlayer
            : PlayerMode.lowLatency,
      );
    }));
  }

  SoundLevel? _parseLevel(String? value) {
    for (final level in SoundLevel.values) {
      if (level.name == value) return level;
    }
    return null;
  }

  Future<bool> playEvent(GameSoundEvent event,
      {double volumeBoost = 1.0}) async {
    if (!canPlay) return false;
    final cue = GameAudioCatalog.cueFor(event);
    final now = DateTime.now();
    final previous = _lastPlayed[event];
    if (previous != null && now.difference(previous) < cue.cooldown)
      return false;
    _lastPlayed[event] = now;
    return _playAsset(cue.asset, cue.channel, cue.gain * volumeBoost);
  }

  Future<bool> playVoiceAsset(String fileName,
          {double gain = 1.0, bool Function()? canStart}) =>
      _playAsset(fileName, AudioChannel.voice, gain, canStart: canStart);

  int _invalidate(AudioChannel channel) {
    final epoch = (_channelEpochs[channel] ?? 0) + 1;
    _channelEpochs[channel] = epoch;
    return epoch;
  }

  /// Keep stop/source/resume ordered on a shared native player.
  Future<T> _enqueue<T>(AudioChannel channel, Future<T> Function() action) {
    final previous = _channelQueues[channel] ?? Future<void>.value();
    final next = previous.then((_) => action());
    _channelQueues[channel] =
        next.then<void>((_) {}, onError: (Object error, StackTrace stack) {});
    return next;
  }

  Future<bool> _playAsset(String asset, AudioChannel channel, double gain,
      {bool Function()? canStart}) {
    if (!canPlay) return Future<bool>.value(false);
    final epoch = _invalidate(channel);
    final player = _players[channel]!;
    bool current() =>
        _channelEpochs[channel] == epoch &&
        canPlay &&
        canStart?.call() != false;
    return _enqueue(channel, () async {
      try {
        if (!current()) return false;
        lastErrorNotifier.value = null;
        await player.stop();
        if (!current()) return false;
        final mode =
            channel == AudioChannel.result || channel == AudioChannel.voice
                ? PlayerMode.mediaPlayer
                : PlayerMode.lowLatency;
        if (player.mode != mode) {
          await player.setPlayerMode(mode);
          if (!current()) return false;
        }
        await player.setVolume((gain * levelFactor).clamp(0.0, 1.0).toDouble());
        if (!current()) return false;
        await player.setSource(AssetSource('sounds/$asset'));
        if (!current()) return false;
        await player.resume();
        return current();
      } catch (error, stackTrace) {
        if (current()) {
          final message = 'تعذر تشغيل $asset: $error';
          lastErrorNotifier.value = message;
          debugPrint(message);
          debugPrintStack(stackTrace: stackTrace);
        }
        return false;
      }
    });
  }

  Future<bool> play(String fileName, {double volumeBoost = 1.0}) {
    final channel = <String>{'click.wav', 'tap.wav'}.contains(fileName)
        ? AudioChannel.ui
        : <String>{'win.wav', 'chime.wav'}.contains(fileName)
            ? AudioChannel.result
            : AudioChannel.action;
    return _playAsset(fileName, channel, .68 * volumeBoost);
  }

  Future<void> _stopChannel(AudioChannel channel) {
    _invalidate(channel);
    return _enqueue(channel, _players[channel]!.stop);
  }

  Future<void> stopLetterAudio() => _stopChannel(AudioChannel.voice);

  Future<void> stopVoiceAwareAudio() => Future.wait(<Future<void>>[
        _stopChannel(AudioChannel.voice),
        _stopChannel(AudioChannel.ui),
      ]);

  Future<void> stopAll() => Future.wait(_players.keys.map(_stopChannel));

  Future<void> setLevel(SoundLevel level) async {
    if (levelNotifier.value == level) return;
    if (level != SoundLevel.muted) _lastAudibleLevel = level;
    levelNotifier.value = level;
    mutedNotifier.value = level == SoundLevel.muted;
    // Queue preference writes before awaiting plugin stops so a rapid
    // mute → unmute sequence persists the most recent selection.
    final previousWrite = _saveLevel;
    final write = () async {
      try {
        await previousWrite;
      } catch (_) {
        // A previous save failure must not prevent a new selection.
      }
      final prefs = await SharedPreferences.getInstance();
      await Future.wait(<Future<bool>>[
        prefs.setString('sound_level', level.name),
        prefs.setBool('sound_muted', level == SoundLevel.muted),
      ]);
    }();
    _saveLevel = write;
    if (level == SoundLevel.muted) {
      await Future.wait([write, stopAll()]);
    } else {
      await write;
    }
  }

  Future<void> toggleMute() async {
    if (isMuted) {
      await setLevel(_lastAudibleLevel);
    } else {
      _lastAudibleLevel = levelNotifier.value;
      await setLevel(SoundLevel.muted);
    }
  }

  Future<void> dispose() => Future.wait(_players.entries.map((entry) {
        _invalidate(entry.key);
        return _enqueue(entry.key, entry.value.dispose);
      }));
}
