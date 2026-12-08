import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'arabic_letter_catalog.dart';
import 'letter_voice_service.dart';
import 'sound_service.dart';

/// One current letter prompt across screens. Stop/replace pending speech
/// without allowing an older callback to start playback or stop its successor.
class LetterPronunciation {
  LetterPronunciation({FlutterTts? tts, this.recorded}) : _tts = tts {
    _sound.levelNotifier.addListener(_availabilityChanged);
    _sound.foregroundNotifier.addListener(_availabilityChanged);
  }

  /// Injection seam for verifying the TTS fallback without native audio.
  @visibleForTesting
  final Future<bool> Function(String, bool, bool Function())? recorded;

  static final _sound = SoundService.instance;
  static LetterPronunciation? _owner;
  static Future<void> _pendingStop = Future<void>.value();
  static const _arabicLocales = ['ar-SA', 'ar', 'ar-EG', 'ar-AE'];
  static const _englishLocales = ['en-US', 'en-GB', 'en'];

  FlutterTts? _tts;
  bool _disposed = false;
  bool _hasIssuedAudio = false;
  int _generation = 0;

  Future<void> speak({
    required String letter,
    required bool arabic,
    String? spoken,
    Duration delay = Duration.zero,
  }) async {
    if (_disposed || !_sound.canPlay || letter.isEmpty) return;
    _owner?._cancel();
    _owner = this;
    final request = ++_generation;
    bool current() =>
        !_disposed &&
        identical(_owner, this) &&
        request == _generation &&
        _sound.canPlay;

    try {
      await _pendingStop;
      if (!current()) return;
      if (delay > Duration.zero) await Future<void>.delayed(delay);
      if (!current()) return;
      _hasIssuedAudio = true;
      final fallback = recorded;
      final played = fallback != null
          ? await fallback(letter, arabic, current)
          : arabic
              ? await LetterVoiceService.playArabic(letter, canStart: current)
              : await LetterVoiceService.playEnglish(letter, canStart: current);
      if (!current() || played) return;
      final tts = _tts ??= FlutterTts();
      if (!await _setLanguage(tts, arabic, current) || !current()) return;
      await tts.setSpeechRate(arabic ? .48 : .46);
      if (!current()) return;
      await tts.setPitch(1.0);
      if (!current()) return;
      await tts.setVolume(_sound.levelFactor);
      if (!current()) return;
      await tts.speak(
          spoken ?? (arabic ? ArabicLetterCatalog.nameOf(letter) : letter));
    } catch (error) {
      if (current()) debugPrint('Letter pronunciation failed: $error');
    }
  }

  Future<bool> _setLanguage(
    FlutterTts tts,
    bool arabic,
    bool Function() current,
  ) async {
    final locales = arabic ? _arabicLocales : _englishLocales;
    final unknown = <String>[];
    for (final locale in locales) {
      if (!current()) return false;
      try {
        final available = await tts.isLanguageAvailable(locale);
        if (!current()) return false;
        if (available == true || '$available' == '1') {
          if (await _tryLocale(tts, locale, current)) return true;
        } else if (available == null) {
          unknown.add(locale);
        }
      } catch (_) {
        unknown.add(locale);
      }
    }
    // Some legacy engines support setting a language but not querying it.
    for (final locale in unknown) {
      if (!current()) return false;
      if (await _tryLocale(tts, locale, current)) return true;
    }
    return false;
  }

  Future<bool> _tryLocale(
    FlutterTts tts,
    String locale,
    bool Function() current,
  ) async {
    try {
      final result = await tts.setLanguage(locale);
      return current() && result != false && '$result' != '0';
    } catch (_) {
      return false;
    }
  }

  void _availabilityChanged() {
    if (!_sound.canPlay) _cancel();
  }

  void _cancel() {
    _generation++;
    if (!identical(_owner, this)) return;
    _owner = null;
    if (!_hasIssuedAudio) return;
    _hasIssuedAudio = false;
    final tts = _tts;
    _pendingStop = _pendingStop.then((_) async {
      try {
        await Future.wait([
          _sound.stopLetterAudio(),
          if (tts != null) tts.stop(),
        ]);
      } catch (error) {
        debugPrint('Stopping letter pronunciation failed: $error');
      }
    });
  }

  void dispose() {
    _disposed = true;
    _sound.levelNotifier.removeListener(_availabilityChanged);
    _sound.foregroundNotifier.removeListener(_availabilityChanged);
    _cancel();
  }
}
