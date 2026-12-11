import 'dart:math';

import 'package:flutter/material.dart';

import '../services/score_service.dart';
import '../services/game_audio_event.dart';
import '../services/sound_service.dart';

class QuickMathPage extends StatefulWidget {
  const QuickMathPage({super.key});
  @override
  State<QuickMathPage> createState() => _QuickMathPageState();
}

class _QuickMathPageState extends State<QuickMathPage> {
  final Random _random = Random();
  int a = 2;
  int b = 3;
  bool plus = true;
  int score = 0;
  late List<int> options;

  int get answer => plus ? a + b : a - b;

  @override
  void initState() {
    super.initState();
    _round();
  }

  void _round() {
    a = 2 + _random.nextInt(9);
    b = 1 + _random.nextInt(8);
    plus = _random.nextBool();
    if (!plus && b > a) {
      final int t = a;
      a = b;
      b = t;
    }
    final Set<int> set = <int>{answer};
    while (set.length < 4) {
      set.add((answer + _random.nextInt(7) - 3).clamp(0, 20));
    }
    options = set.toList()..shuffle(_random);
    setState(() {});
  }

  bool _answerPending = false;

  Future<void> _pick(int value) async {
    if (_answerPending) return;
    _answerPending = true;
    try {
      if (value == answer) {
        await SoundService.instance.playEvent(GameSoundEvent.correctAnswer);
        await ScoreService.instance.addStars(1);
        if (!mounted) return;
        setState(() => score++);
        _round();
      } else {
        await SoundService.instance.playEvent(GameSoundEvent.wrongAnswer);
        if (!mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('حاول مرة أخرى')));
      }
    } finally {
      _answerPending = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الحساب السريع')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
        children: <Widget>[
          Container(
            constraints: const BoxConstraints(minHeight: 150),
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              gradient: const LinearGradient(
                colors: <Color>[Color(0xFF7C3AED), Color(0xFF0EA5E9)],
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                const Icon(
                  Icons.calculate_rounded,
                  color: Colors.white,
                  size: 38,
                ),
                const SizedBox(height: 6),
                Text(
                  '$a ${plus ? '+' : '-'} $b = ؟',
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 40,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'النقاط: $score',
                  style: const TextStyle(color: Color(0xFFFFF7D6)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: options.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.35,
            ),
            itemBuilder: (BuildContext context, int index) =>
                FilledButton.tonal(
              onPressed: () => _pick(options[index]),
              child: Text(
                '${options[index]}',
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
