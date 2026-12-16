import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'android_arabic_voice.dart';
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
  static Future<void> _nativeVoiceQueue = Future<void>.value();
  static bool _configuringNativeVoice = false;
  static bool _nativeSetupTimedOut = false;
  static const _nativeConfigLimit = Duration(milliseconds: 650);
  static const _arabicLocales = ['ar-SA', 'ar', 'ar-EG', 'ar-AE'];
  static const _englishLocales = ['en-US', 'en-GB', 'en'];

  FlutterTts? _tts;
  bool _disposed = false;
  bool _hasIssuedRecording = false;
  bool _hasIssuedTts = false;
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
      final prompt =
          spoken ?? (arabic ? ArabicLetterCatalog.nameOf(letter) : letter);
      if (arabic &&
          !kIsWeb &&
          defaultTargetPlatform == TargetPlatform.android) {
        final tts = _tts ??= FlutterTts();
        final voices = _nativeSetupTimedOut
            ? const <AndroidArabicVoice>[]
            : await _embeddedArabicVoices(tts);
        if (!current()) return;
        final preferred = voices
            .where((v) => v.quality >= AndroidArabicVoice.preferredQuality);
        if (await _tryAndroidVoices(tts, preferred, prompt, current)) return;
        if (!current() || await _playRecording(letter, arabic, current)) return;
        if (!current()) return;
        // A working but basic offline voice is preferable to silence when the
        // packaged audio fails. Never call setLanguage on Android Arabic: it
        // can implicitly select a voice that requires a network connection.
        await _tryAndroidVoices(
          tts,
          voices.where((v) => v.quality < AndroidArabicVoice.preferredQuality),
          prompt,
          current,
        );
        return;
      }

      if (await _playRecording(letter, arabic, current) || !current()) return;
      final tts = _tts ??= FlutterTts();
      await _queueSpeech(() async {
        if (!current() || !await _setLanguage(tts, arabic, current))
          return false;
        return _speakConfigured(tts, prompt, arabic ? .48 : .46, current);
      });
    } catch (error) {
      if (current()) debugPrint('Letter pronunciation failed: $error');
    }
  }

  Future<bool> _playRecording(
      String letter, bool arabic, bool Function() current) {
    if (!current()) return Future<bool>.value(false);
    _hasIssuedRecording = true;
    final fallback = recorded;
    if (fallback != null) return fallback(letter, arabic, current);
    return arabic
        ? LetterVoiceService.playArabic(letter, canStart: current)
        : LetterVoiceService.playEnglish(letter, canStart: current);
  }

  Future<List<AndroidArabicVoice>> _embeddedArabicVoices(FlutterTts tts) async {
    try {
      final inventory = await tts.getVoices.timeout(
        const Duration(milliseconds: 650),
        onTimeout: () => null,
      );
      return AndroidArabicVoice.ranked(inventory);
    } catch (_) {
      // Engines that cannot report voices still have the on-device recordings.
      return const [];
    }
  }

  Future<bool> _tryAndroidVoices(
    FlutterTts tts,
    Iterable<AndroidArabicVoice> voices,
    String prompt,
    bool Function() current,
  ) {
    if (voices.isEmpty) return Future<bool>.value(false);
    return _queueSpeech(() async {
      for (final voice in voices) {
        if (!current() || _configuringNativeVoice) return false;
        try {
          final selected =
              await _configureNative(() => tts.setVoice(voice.platformVoice));
          if (!current()) return false;
          if (!_accepted(selected)) continue;
          // Android 1.0 maps to Flutter 0.5. Use a gentle 0.86× pace for children.
          if (await _speakConfigured(tts, prompt, .43, current, focus: true)) {
            return true;
          }
        } catch (_) {
          // A voice may disappear or reject the request after discovery.
        }
      }
      return false;
    });
  }

  static Future<bool> _queueSpeech(Future<bool> Function() work) {
    final issued = _nativeVoiceQueue.then((_) => work());
    // FlutterTts state is global on Android. A stale asynchronous setVoice
    // must finish before the next request configures a different voice.
    _nativeVoiceQueue = issued.then<void>((_) {}, onError: (Object _) {});
    return issued;
  }

  // A timed-out setter cannot safely be followed by another setter until it
  // actually settles: the engine is shared and the old command may still apply.
  // Recordings are independent and remain available while this lane is busy.
  static Future<dynamic> _configureNative(Future<dynamic> Function() command) {
    if (_configuringNativeVoice) {
      return Future<dynamic>.error(StateError('Native voice setup is busy'));
    }
    _configuringNativeVoice = true;
    return Future<dynamic>.sync(command)
        .whenComplete(() {
          _configuringNativeVoice = false;
          _nativeSetupTimedOut = false;
        })
        .timeout(_nativeConfigLimit, onTimeout: () {
          _nativeSetupTimedOut = true;
          throw TimeoutException('Native voice setup', _nativeConfigLimit);
        });
  }

  Future<bool> _speakConfigured(
    FlutterTts tts,
    String prompt,
    double rate,
    bool Function() current, {
    bool focus = false,
  }) async {
    if (!current()) return false;
    await _configureNative(() => tts.setSpeechRate(rate));
    if (!current()) return false;
    await _configureNative(() => tts.setPitch(1.0));
    if (!current()) return false;
    await _configureNative(() => tts.setVolume(_sound.levelFactor));
    if (!current()) return false;
    _hasIssuedTts = true;
    return _accepted(await tts.speak(prompt, focus: focus));
  }

  static bool _accepted(Object? result) => result == true || '$result' == '1';

  Future<bool> _setLanguage(
    FlutterTts tts,
    bool arabic,
    bool Function() current,
  ) async {
    final locales = arabic ? _arabicLocales : _englishLocales;
    final unknown = <String>[];
    for (final locale in locales) {
      if (!current() || _configuringNativeVoice) return false;
      try {
        final available = await _configureNative(
          () => tts.isLanguageAvailable(locale),
        );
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
      if (!current() || _configuringNativeVoice) return false;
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
      final result = await _configureNative(() => tts.setLanguage(locale));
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
    final stopRecording = _hasIssuedRecording;
    final tts = _hasIssuedTts ? _tts : null;
    _hasIssuedRecording = false;
    _hasIssuedTts = false;
    if (!stopRecording && tts == null) return;
    _pendingStop = _pendingStop.then((_) async {
      try {
        await Future.wait([
          if (stopRecording) _sound.stopLetterAudio(),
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
