/// One ordered catalog for the displayed glyph, standalone MSA letter name,
/// and matching bundled recording. Reordering affects the legacy WAV keys.
class ArabicLetterCatalog {
  const ArabicLetterCatalog._();

  static const Map<String, String> _names = <String, String>{
    'أ': 'أَلِف',
    'ب': 'بَاء',
    'ت': 'تَاء',
    'ث': 'ثَاء',
    'ج': 'جِيم',
    'ح': 'حَاء',
    'خ': 'خَاء',
    'د': 'دَال',
    'ذ': 'ذَال',
    'ر': 'رَاء',
    'ز': 'زَاي',
    'س': 'سِين',
    'ش': 'شِين',
    'ص': 'صَاد',
    'ض': 'ضَاد',
    'ط': 'طَاء',
    'ظ': 'ظَاء',
    'ع': 'عَيْن',
    'غ': 'غَيْن',
    'ف': 'فَاء',
    'ق': 'قَاف',
    'ك': 'كَاف',
    'ل': 'لَام',
    'م': 'مِيم',
    'ن': 'نُون',
    'ه': 'هَاء',
    'و': 'وَاو',
    'ي': 'يَاء',
  };

  static final glyphs = List<String>.unmodifiable(_names.keys);

  static String nameOf(String letter) => _names[letter] ?? letter;

  static String? recordingFor(String letter) {
    final index = glyphs.indexOf(letter);
    if (index == -1) return null;
    final slot = (index + 1).toString().padLeft(2, '0');
    return 'letter_ar_$slot.wav';
  }
}
