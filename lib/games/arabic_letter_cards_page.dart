import 'dart:async';

import 'package:flutter/material.dart';

import '../services/game_audio_event.dart';
import '../services/letter_pronunciation.dart';
import '../services/sound_service.dart';

class ArabicLetterCardsPage extends StatefulWidget {
  const ArabicLetterCardsPage({super.key});

  @override
  State<ArabicLetterCardsPage> createState() => _ArabicLetterCardsPageState();
}

class _ArabicLetterCardsPageState extends State<ArabicLetterCardsPage> {
  static const List<String> _letters = <String>[
    'أ',
    'ب',
    'ت',
    'ث',
    'ج',
    'ح',
    'خ',
    'د',
    'ذ',
    'ر',
    'ز',
    'س',
    'ش',
    'ص',
    'ض',
    'ط',
    'ظ',
    'ع',
    'غ',
    'ف',
    'ق',
    'ك',
    'ل',
    'م',
    'ن',
    'ه',
    'و',
    'ي',
  ];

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

  static const List<List<Color>> _gradients = <List<Color>>[
    <Color>[Color(0xFF5B21B6), Color(0xFF9D174D)],
    <Color>[Color(0xFF155E75), Color(0xFF1E40AF)],
    <Color>[Color(0xFF166534), Color(0xFF115E59)],
    <Color>[Color(0xFF9A3412), Color(0xFF78350F)],
    <Color>[Color(0xFF9F1239), Color(0xFF991B1B)],
    <Color>[Color(0xFF3730A3), Color(0xFF6B21A8)],
  ];

  final _pronunciation = LetterPronunciation();
  int _index = 0;

  String get _letter => _letters[_index];
  String get _name => _names[_letter] ?? _letter;

  @override
  void initState() {
    super.initState();
    unawaited(_speak(delay: const Duration(milliseconds: 180)));
  }

  Future<void> _speak({Duration delay = Duration.zero}) => _pronunciation.speak(
      letter: _letter, spoken: _name, arabic: true, delay: delay);

  void _go(int delta) {
    setState(
        () => _index = (_index + delta + _letters.length) % _letters.length);
    SoundService.instance.playEvent(GameSoundEvent.uiSelect);
    unawaited(_speak(delay: const Duration(milliseconds: 100)));
  }

  @override
  void dispose() {
    _pronunciation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gradient = _gradients[_index % _gradients.length];
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final count = '${_index + 1} من ${_letters.length}';
    final card = Semantics(
      liveRegion: true,
      label: 'الحرف $_name، ${_index + 1} من ${_letters.length}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragEnd: (details) {
          final velocity = details.primaryVelocity ?? 0;
          if (velocity.abs() < 140) return;
          _go((rtl ? velocity > 0 : velocity < 0) ? 1 : -1);
        },
        child: AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 200),
          child: Container(
            key: ValueKey<String>(_letter),
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              gradient: LinearGradient(
                colors: gradient,
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              boxShadow: [
                BoxShadow(
                  color: gradient.first.withAlpha(65),
                  blurRadius: 18,
                  offset: const Offset(0, 7),
                )
              ],
            ),
            child: Stack(
              children: [
                PositionedDirectional(
                  top: 14,
                  start: 18,
                  child: Icon(Icons.auto_awesome_rounded,
                      color: Colors.white.withAlpha(50), size: 38),
                ),
                PositionedDirectional(
                  bottom: 18,
                  end: 18,
                  child: Icon(Icons.circle_outlined,
                      color: Colors.white.withAlpha(36), size: 54),
                ),
                Positioned.fill(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                    child: Column(
                      children: [
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              _letter,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 162,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 18, vertical: 5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF7FAFC),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            _name,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xFF1E293B),
                              fontSize: 23,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(
        toolbarHeight:
            MediaQuery.textScalerOf(context).scale(16) > 22 ? 76 : null,
        title: const Text('بطاقات الحروف العربية',
            maxLines: 2, overflow: TextOverflow.ellipsis),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxHeight < 440 ||
                MediaQuery.textScalerOf(context).scale(16) > 22;
            final content = Column(
              mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'اقرأ الحرف واستمع إليه',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        count,
                        style: const TextStyle(
                            color: Color(0xFF334155),
                            fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (compact)
                  SizedBox(height: 220, child: card)
                else
                  Expanded(child: card),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(
                      minHeight: 56, minWidth: double.infinity),
                  child: FilledButton.icon(
                    onPressed: () => unawaited(_speak()),
                    icon: const Icon(Icons.volume_up_rounded, size: 28),
                    label: Text(
                      'استمع إلى $_name',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 48)),
                        onPressed: () => _go(-1),
                        icon: const Icon(Icons.arrow_back_rounded),
                        label: const Text('السابق'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 48)),
                        onPressed: () => _go(1),
                        icon: const Icon(Icons.arrow_forward_rounded),
                        label: const Text('التالي'),
                      ),
                    ),
                  ],
                ),
              ],
            );
            final padded = Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
              child: content,
            );
            return compact ? SingleChildScrollView(child: padded) : padded;
          },
        ),
      ),
    );
  }
}
