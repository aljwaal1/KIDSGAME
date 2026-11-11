import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../services/score_service.dart';
import '../services/game_audio_event.dart';
import '../services/letter_voice_service.dart';
import '../theme/game_design_system.dart';
import '../services/sound_service.dart';
import '../widgets/confetti_overlay.dart';
import '../widgets/game_header.dart';

const List<String> _arabicLetters = <String>['أ','ب','ت','ث','ج','ح','خ','د','ذ','ر','ز','س','ش','ص','ض','ط','ظ','ع','غ','ف','ق','ك','ل','م','ن','ه','و','ي'];

const Map<String, String> _arabicLetterNames = <String, String>{
  'أ': 'ألف', 'ب': 'باء', 'ت': 'تاء', 'ث': 'ثاء', 'ج': 'جيم', 'ح': 'حاء',
  'خ': 'خاء', 'د': 'دال', 'ذ': 'ذال', 'ر': 'راء', 'ز': 'زاي', 'س': 'سين',
  'ش': 'شين', 'ص': 'صاد', 'ض': 'ضاد', 'ط': 'طاء', 'ظ': 'ظاء', 'ع': 'عين',
  'غ': 'غين', 'ف': 'فاء', 'ق': 'قاف', 'ك': 'كاف', 'ل': 'لام', 'م': 'ميم',
  'ن': 'نون', 'ه': 'هاء', 'و': 'واو', 'ي': 'ياء',
};

const Map<String, String> _arabicSpokenLetterNames = <String, String>{
  'أ': 'أَلِف', 'ب': 'بَاء', 'ت': 'تَاء', 'ث': 'ثَاء', 'ج': 'جِيم', 'ح': 'حَاء',
  'خ': 'خَاء', 'د': 'دَال', 'ذ': 'ذَال', 'ر': 'رَاء', 'ز': 'زَاي', 'س': 'سِين',
  'ش': 'شِين', 'ص': 'صَاد', 'ض': 'ضَاد', 'ط': 'طَاء', 'ظ': 'ظَاء', 'ع': 'عَيْن',
  'غ': 'غَيْن', 'ف': 'فَاء', 'ق': 'قَاف', 'ك': 'كَاف', 'ل': 'لَام', 'م': 'مِيم',
  'ن': 'نُون', 'ه': 'هَاء', 'و': 'وَاو', 'ي': 'يَاء',
};

class BubbleLettersPage extends StatefulWidget {
  const BubbleLettersPage({super.key});
  @override
  State<BubbleLettersPage> createState() => _BubbleLettersPageState();
}

class _BubbleLettersPageState extends State<BubbleLettersPage> with SingleTickerProviderStateMixin {
  final Random random = Random();
  late String target;
  late List<String> bubbles;
  late AnimationController driftController;
  int score = 0;
  int mistakes = 0;
  int streak = 0;
  int? bestStreak;
  final GlobalKey<ConfettiOverlayState> confettiKey = GlobalKey<ConfettiOverlayState>();
  final FlutterTts _letterVoice = FlutterTts();
  bool _voiceDisposed = false;
  int _speechRequest = 0;
  String _voiceLanguage = 'ar-SA';

  @override
  void initState() {
    super.initState();
    driftController = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200))..repeat(reverse: true);
    createRound(resetScore: true);
    _loadBest();
    unawaited(_prepareVoice());
  }

  Future<void> _loadBest() async {
    final value = await ScoreService.instance.getBestStreak('bubbles');
    if (mounted) setState(() => bestStreak = value);
  }

  @override
  void dispose() {
    _voiceDisposed = true;
    _speechRequest++;
    unawaited(_letterVoice.stop());
    driftController.dispose();
    super.dispose();
  }

  Future<void> _selectArabicLanguage() async {
    for (final candidate in const <String>['ar-SA', 'ar-EG', 'ar-AE', 'ar']) {
      try {
        final dynamic available = await _letterVoice.isLanguageAvailable(candidate);
        if (available == true || available == 1 || available?.toString() == '1') {
          await _letterVoice.setLanguage(candidate);
          _voiceLanguage = candidate;
          return;
        }
      } catch (_) {
        // Some older Android TTS engines do not implement this query.
      }
    }
    try {
      await _letterVoice.setLanguage('ar-SA');
      _voiceLanguage = 'ar-SA';
    } catch (_) {
      await _letterVoice.setLanguage('ar');
      _voiceLanguage = 'ar';
    }
  }

  Future<void> _prepareVoice() async {
    try {
      await _selectArabicLanguage();
      await _letterVoice.setSpeechRate(0.48);
      await _letterVoice.setPitch(1.0);
      await _letterVoice.setVolume(1.0);
      await _letterVoice.awaitSpeakCompletion(true);
      await Future<void>.delayed(const Duration(milliseconds: 220));
      await _speakTarget();
    } catch (error) {
      debugPrint('تعذر إعداد نطق الحروف العربية: $error');
    }
  }

  double get _voiceVolume {
    switch (SoundService.instance.levelNotifier.value) {
      case SoundLevel.high:
      case SoundLevel.medium:
        return 1.0;
      case SoundLevel.low:
        return 0.72;
      case SoundLevel.muted:
        return 0.0;
    }
  }

  Future<void> _speakLetter(String value, {Duration delay = Duration.zero}) async {
    final request = ++_speechRequest;
    final volume = _voiceVolume;
    if (_voiceDisposed || volume == 0 || value.isEmpty) return;
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (_voiceDisposed || _voiceVolume == 0) return;
    final name = _arabicSpokenLetterNames[value] ?? _arabicLetterNames[value] ?? value;
    if (_voiceDisposed || _voiceVolume == 0 || request != _speechRequest) return;
    if (await LetterVoiceService.playArabic(value)) return;
    if (_voiceDisposed || _voiceVolume == 0 || request != _speechRequest) return;
    try {
      await _letterVoice.stop();
      await _letterVoice.setLanguage(_voiceLanguage);
      await _letterVoice.setSpeechRate(0.48);
      await _letterVoice.setPitch(1.0);
      await _letterVoice.setVolume(_voiceVolume);
      if (_voiceDisposed || _voiceVolume == 0 || request != _speechRequest) return;
      await _letterVoice.speak(name);
    } catch (error) {
      debugPrint('تعذر نطق الحرف $name: $error');
      try {
        await _selectArabicLanguage();
        await _letterVoice.setVolume(_voiceVolume);
        if (_voiceDisposed || _voiceVolume == 0 || request != _speechRequest) return;
        await _letterVoice.speak(name);
      } catch (retryError) {
        debugPrint('فشل إعادة محاولة نطق $name: $retryError');
      }
    }
  }

  Future<void> _speakTarget({Duration delay = Duration.zero}) => _speakLetter(target, delay: delay);

  int _roundGeneration = 0;

  void createRound({bool resetScore = false}) {
    _roundGeneration++;
    _speechRequest++;
    if (resetScore) { score = 0; mistakes = 0; streak = 0; }
    target = _arabicLetters[random.nextInt(_arabicLetters.length)];
    final count = (3 + (score ~/ 5)).clamp(3, 6).toInt();
    bubbles = List<String>.generate(count, (_) => _arabicLetters[random.nextInt(_arabicLetters.length)]);
    bubbles[random.nextInt(count)] = target;
  }

  void newRound({bool resetScore = false}) {
    createRound(resetScore: resetScore);
    setState(() {});
    unawaited(_speakTarget(delay: const Duration(milliseconds: 180)));
  }

  void pop(int index) {
    final selectedLetter = bubbles[index];
    if (selectedLetter.isEmpty || !bubbles.contains(target)) return;
    final generation = _roundGeneration;
    var next = false;
    setState(() {
      if (selectedLetter == target) {
        SoundService.instance.playEvent(GameSoundEvent.bubblePop);
        HapticFeedback.lightImpact();
        score++;
        streak++;
        bubbles[index] = '';
        if (!bubbles.contains(target)) next = true;
      } else {
        SoundService.instance.playEvent(GameSoundEvent.wrongAnswer);
        HapticFeedback.lightImpact();
        mistakes++;
        streak = 0;
      }
    });

    // Let the tap sound finish first so it does not steal Android audio focus from TTS.
    unawaited(_speakLetter(selectedLetter, delay: const Duration(milliseconds: 260)));

    if (next) {
      SoundService.instance.playEvent(GameSoundEvent.roundComplete);
      confettiKey.currentState?.burst(count: 16);
      ScoreService.instance.addStars(1);
      ScoreService.instance.reportStreak('bubbles', streak).then((ok) {
        if (ok && mounted) setState(() => bestStreak = streak);
      });
      Future<void>.delayed(const Duration(milliseconds: 980), () {
        if (mounted && generation == _roundGeneration) newRound();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bestText = bestStreak != null && bestStreak! > 0 ? '  •  أفضل: $bestStreak' : '';
    return ConfettiOverlay(
      key: confettiKey,
      child: GameBackdrop(
        palette: GamePalettes.learning,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
          child: Column(
          children: <Widget>[
            GameHeader(title: 'فقاعات الحروف', subtitle: 'النقاط: $score  •  متتالية: $streak$bestText', color: const Color(0xFF06B6D4), onReset: () => newRound(resetScore: true)),
            const SizedBox(height: 8),
            Container(
              height: 116,
              width: double.infinity,
              decoration: BoxDecoration(color: const Color(0xFFE0F7FA), borderRadius: BorderRadius.circular(26), border: Border.all(color: const Color(0xFF67E8F9), width: 2)),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => unawaited(_speakTarget()),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: <Widget>[
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        const Text('اضغط نفس الحرف', style: TextStyle(color: Color(0xFF0E7490), fontWeight: FontWeight.w800, fontFamily: 'Changa')),
                        const SizedBox(height: 5),
                        Row(
                          children: <Widget>[
                            const Icon(Icons.volume_up_rounded, color: Color(0xFF0891B2), size: 20),
                            const SizedBox(width: 5),
                            Text(_arabicLetterNames[target] ?? target, style: const TextStyle(color: Color(0xFF0891B2), fontWeight: FontWeight.w900, fontFamily: 'Changa')),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(width: 18),
                    Text(target, style: const TextStyle(color: Color(0xFF155E75), fontSize: 76, fontWeight: FontWeight.w900, height: 1)),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Align(alignment: AlignmentDirectional.centerStart, child: Text('الأخطاء: $mistakes', style: const TextStyle(color: Color(0xFF64748B)))),
            const SizedBox(height: 8),
            Expanded(
              child: AnimatedBuilder(
                animation: driftController,
                builder: (context, _) => GridView.builder(
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: bubbles.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 10, mainAxisSpacing: 10),
                  itemBuilder: (context, index) {
                    final letter = bubbles[index];
                    final hidden = letter.isEmpty;
                    final offset = sin(driftController.value * pi * 2 + index) * 10 * (index.isEven ? 1 : -1);
                    return Transform.translate(
                      offset: Offset(offset, 0),
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 180),
                        opacity: hidden ? 0.12 : 1,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: hidden ? null : () => pop(index),
                          child: Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(colors: hidden ? const <Color>[Color(0xFFE2E8F0), Color(0xFFCBD5E1)] : const <Color>[Color(0xFFA5F3FC), Color(0xFF22D3EE)], begin: Alignment.topRight, end: Alignment.bottomLeft),
                              border: Border.all(color: Colors.white, width: 4),
                              boxShadow: const <BoxShadow>[BoxShadow(color: Color(0x3306B6D4), blurRadius: 14, offset: Offset(0, 6))],
                            ),
                            child: Center(child: Text(letter, style: const TextStyle(color: Color(0xFF164E63), fontSize: 42, fontWeight: FontWeight.w900))),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
          ),
        ),
      ),
    );
  }
}
