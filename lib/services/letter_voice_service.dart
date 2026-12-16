import 'arabic_letter_catalog.dart';
import 'sound_service.dart';

class LetterVoiceService {
  const LetterVoiceService._();

  static Future<bool> playArabic(String letter, {bool Function()? canStart}) {
    final file = ArabicLetterCatalog.recordingFor(letter);
    if (file == null) return Future<bool>.value(false);
    return SoundService.instance.playVoiceAsset(file, canStart: canStart);
  }

  static Future<bool> playEnglish(String letter, {bool Function()? canStart}) {
    final value = letter.trim().toUpperCase();
    if (value.length != 1 ||
        value.codeUnitAt(0) < 65 ||
        value.codeUnitAt(0) > 90) {
      return Future<bool>.value(false);
    }
    return SoundService.instance
        .playVoiceAsset('letter_en_$value.wav', canStart: canStart);
  }
}
