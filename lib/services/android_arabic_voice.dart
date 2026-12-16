/// A real installed Arabic voice reported by the Android speech engine.
/// flutter_tts 4.2.5 reports quality/latency as strings and network as "0"/"1".
class AndroidArabicVoice {
  const AndroidArabicVoice._(
      this.name, this.locale, this.quality, this.latency);

  final String name;
  final String locale;
  final int quality;
  final int latency;

  static const preferredQuality = 300; // Android Voice.QUALITY_NORMAL
  static const _localePreference = ['ar-sa', 'ar', 'ar-eg', 'ar-ae'];
  static const _scores = {
    'very low': 100,
    'low': 200,
    'normal': 300,
    'high': 400,
    'very high': 500,
  };

  static List<AndroidArabicVoice> ranked(Object? inventory) {
    if (inventory is! List) return const [];
    final voices = <AndroidArabicVoice>[];
    for (final entry in inventory) {
      if (entry is! Map) continue;
      final locale = entry['locale'];
      final name = entry['name'];
      if (locale is! String || name is! String || name.trim().isEmpty) {
        continue;
      }
      final normalizedLocale = _normalizeLocale(locale);
      if (normalizedLocale != 'ar' && !normalizedLocale.startsWith('ar-')) {
        continue;
      }
      final network = entry['network_required']?.toString().toLowerCase();
      // Missing metadata is not evidence that synthesis stays on-device.
      if (network != 'false' && network != '0') continue;
      final features = (entry['features'] ?? '')
          .toString()
          .toLowerCase()
          .replaceAll(RegExp('[-_ ]'), '');
      if (features.contains('notinstalled')) continue;
      voices.add(AndroidArabicVoice._(
        name,
        locale,
        _score(entry['quality'], fallback: 0),
        _score(entry['latency'], fallback: 1000),
      ));
    }
    voices.sort((a, b) {
      final quality = b.quality.compareTo(a.quality);
      if (quality != 0) return quality;
      final locale = _localeRank(a.locale).compareTo(_localeRank(b.locale));
      if (locale != 0) return locale;
      final latency = a.latency.compareTo(b.latency);
      return latency != 0 ? latency : a.name.compareTo(b.name);
    });
    return voices;
  }

  static int _score(Object? value, {required int fallback}) {
    final text = value?.toString().trim().toLowerCase() ?? '';
    return _scores[text] ?? int.tryParse(text) ?? fallback;
  }

  static String _normalizeLocale(String locale) =>
      locale.replaceAll('_', '-').toLowerCase();

  static int _localeRank(String locale) {
    final index = _localePreference.indexOf(_normalizeLocale(locale));
    return index < 0 ? _localePreference.length : index;
  }

  Map<String, String> get platformVoice => {'name': name, 'locale': locale};
}
