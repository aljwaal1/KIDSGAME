import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/score_service.dart';
import '../services/game_audio_event.dart';
import '../services/arabic_letter_catalog.dart';
import '../services/letter_pronunciation.dart';
import '../services/sound_service.dart';
import '../widgets/confetti_overlay.dart';
import '../widgets/game_header.dart';

final _arabicLetters = ArabicLetterCatalog.glyphs;

class BubbleLettersPage extends StatefulWidget {
  const BubbleLettersPage({super.key, this.random});

  final Random? random;
  @override
  State<BubbleLettersPage> createState() => _BubbleLettersPageState();
}

class _BubbleLettersPageState extends State<BubbleLettersPage>
    with SingleTickerProviderStateMixin {
  late final Random random = widget.random ?? Random();
  late String target;
  late List<String> bubbles;
  late AnimationController driftController;
  int score = 0;
  int mistakes = 0;
  int streak = 0;
  int? bestStreak;
  final GlobalKey<ConfettiOverlayState> confettiKey =
      GlobalKey<ConfettiOverlayState>();
  final _pronunciation = LetterPronunciation();

  @override
  void initState() {
    super.initState();
    driftController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 3200))
      ..repeat(reverse: true);
    createRound(resetScore: true);
    _loadBest();
    unawaited(_speakTarget(delay: const Duration(milliseconds: 220)));
  }

  Future<void> _loadBest() async {
    final value = await ScoreService.instance.getBestStreak('bubbles');
    if (mounted) setState(() => bestStreak = value);
  }

  @override
  void dispose() {
    _pronunciation.dispose();
    driftController.dispose();
    super.dispose();
  }

  Future<void> _speakLetter(String value, {Duration delay = Duration.zero}) =>
      _pronunciation.speak(
        letter: value,
        arabic: true,
        delay: delay,
      );

  Future<void> _speakTarget({Duration delay = Duration.zero}) =>
      _speakLetter(target, delay: delay);

  int _round = 0;
  bool _resolved = false;

  void createRound({bool resetScore = false}) {
    _round++;
    _resolved = false;
    if (resetScore) {
      score = 0;
      mistakes = 0;
      streak = 0;
    }

    target = _arabicLetters[random.nextInt(_arabicLetters.length)];
    final count = (3 + (score ~/ 5)).clamp(3, 6).toInt();
    final distractors = _arabicLetters
        .where((letter) => letter != target)
        .toList()
      ..shuffle(random);
    bubbles = <String>[target, ...distractors.take(count - 1)]..shuffle(random);
  }

  void newRound({bool resetScore = false}) {
    setState(() => createRound(resetScore: resetScore));
    unawaited(_speakTarget(delay: const Duration(milliseconds: 180)));
  }

  void pop(int index, int expectedRound) {
    if (_round != expectedRound ||
        _resolved ||
        index < 0 ||
        index >= bubbles.length) {
      return;
    }
    final selectedLetter = bubbles[index];
    HapticFeedback.lightImpact();
    if (selectedLetter != target) {
      setState(() {
        mistakes++;
        streak = 0;
      });
      SoundService.instance.playEvent(GameSoundEvent.wrongAnswer);
      unawaited(_speakLetter(selectedLetter,
          delay: const Duration(milliseconds: 260)));
      return;
    }

    // Commit the round before feedback and storage so rapid taps cannot
    // change the score, break the streak or replace the answer pronunciation.
    setState(() {
      _resolved = true;
      score++;
      streak++;
      bubbles[index] = '';
    });
    SoundService.instance.playEvent(GameSoundEvent.bubblePop);
    SoundService.instance.playEvent(GameSoundEvent.roundComplete);
    confettiKey.currentState?.burst(count: 16);
    ScoreService.instance.addStars(1);
    final earnedStreak = streak;
    ScoreService.instance.reportStreak('bubbles', earnedStreak).then((ok) {
      if (ok && mounted && earnedStreak > (bestStreak ?? 0)) {
        setState(() => bestStreak = earnedStreak);
      }
    });
    unawaited(
        _speakLetter(selectedLetter, delay: const Duration(milliseconds: 480)));
    Future<void>.delayed(const Duration(milliseconds: 1350), () {
      if (mounted && expectedRound == _round) newRound();
    });
  }

  @override
  Widget build(BuildContext context) {
    final bestText =
        bestStreak != null && bestStreak! > 0 ? '  •  أفضل: $bestStreak' : '';
    final displayedRound = _round;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return ConfettiOverlay(
      key: confettiKey,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
        child: Column(
          children: <Widget>[
            GameHeader(
                title: 'فقاعات الحروف',
                subtitle: 'النقاط: $score  •  متتالية: $streak$bestText',
                color: const Color(0xFF06B6D4),
                onReset: () => newRound(resetScore: true)),
            const SizedBox(height: 8),
            Container(
              height: 116,
              width: double.infinity,
              decoration: BoxDecoration(
                  color: const Color(0xFFE0F7FA),
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: const Color(0xFF67E8F9), width: 2)),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => unawaited(_speakTarget()),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            const Text('اضغط نفس الحرف',
                                style: TextStyle(
                                    color: Color(0xFF0E7490),
                                    fontWeight: FontWeight.w800)),
                            const SizedBox(height: 5),
                            Row(
                              children: <Widget>[
                                const Icon(Icons.volume_up_rounded,
                                    color: Color(0xFF0891B2), size: 20),
                                const SizedBox(width: 5),
                                Text(ArabicLetterCatalog.nameOf(target),
                                    style: const TextStyle(
                                        color: Color(0xFF0891B2),
                                        fontWeight: FontWeight.w900)),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(width: 18),
                        Text(target,
                            style: const TextStyle(
                                color: Color(0xFF155E75),
                                fontSize: 76,
                                fontWeight: FontWeight.w900,
                                height: 1)),
                      ]),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text('الأخطاء: $mistakes',
                    style: const TextStyle(color: Color(0xFF64748B)))),
            const SizedBox(height: 8),
            Expanded(
              child: AnimatedBuilder(
                animation: driftController,
                builder: (context, _) => GridView.builder(
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: bubbles.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10),
                  itemBuilder: (context, index) {
                    final letter = bubbles[index];
                    final hidden = letter.isEmpty;
                    final offset = reduceMotion
                        ? 0.0
                        : sin(driftController.value * pi * 2 + index) *
                            10 *
                            (index.isEven ? 1 : -1);
                    return Transform.translate(
                      offset: Offset(offset, 0),
                      child: AnimatedOpacity(
                        duration: reduceMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 180),
                        opacity: hidden ? 0.12 : 1,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: hidden || _resolved
                              ? null
                              : () => pop(index, displayedRound),
                          child: Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                  colors: hidden
                                      ? const <Color>[
                                          Color(0xFFE2E8F0),
                                          Color(0xFFCBD5E1)
                                        ]
                                      : const <Color>[
                                          Color(0xFFA5F3FC),
                                          Color(0xFF22D3EE)
                                        ],
                                  begin: Alignment.topRight,
                                  end: Alignment.bottomLeft),
                              border: Border.all(color: Colors.white, width: 4),
                              boxShadow: const <BoxShadow>[
                                BoxShadow(
                                    color: Color(0x3306B6D4),
                                    blurRadius: 14,
                                    offset: Offset(0, 6))
                              ],
                            ),
                            child: Center(
                                child: Text(letter,
                                    style: const TextStyle(
                                        color: Color(0xFF164E63),
                                        fontSize: 42,
                                        fontWeight: FontWeight.w900))),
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
    );
  }
}
