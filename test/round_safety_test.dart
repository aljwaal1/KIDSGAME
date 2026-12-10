import 'package:flutter/services.dart';
import 'package:kids_games_arena/services/game_audio_catalog.dart';
import 'package:kids_games_arena/services/game_audio_event.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kids_games_arena/games/capital_letter_coloring_page.dart';
import 'package:kids_games_arena/games/seega_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every in-game sound cue is bundled and contains PCM WAV data',
      () async {
    for (final event in GameSoundEvent.values) {
      final cue = GameAudioCatalog.cueFor(event);
      final data = await rootBundle.load('assets/sounds/${cue.asset}');
      expect(data.lengthInBytes, greaterThan(44), reason: event.name);
      expect(
          String.fromCharCodes(data.buffer.asUint8List(data.offsetInBytes, 4)),
          'RIFF',
          reason: event.name);
    }
  });
  test('Seega neither moves nor captures across a row boundary', () {
    expect(SeegaGeometry.adjacent(4, 5), isFalse);
    expect(SeegaGeometry.adjacent(4, 9), isTrue);
    expect(SeegaGeometry.adjacent(-1, 0), isFalse);
    final board = List<int>.filled(25, 0);
    board[4] = board[6] = 1;
    board[5] = 2;
    expect(SeegaGeometry.captures(board, 4, 1), isEmpty);
    board[8] = 1;
    board[7] = 2;
    expect(SeegaGeometry.captures(board, 6, 1), [7]);
    board[11] = board[13] = 1;
    board[12] = 2;
    expect(SeegaGeometry.captures(board, 11, 1), isEmpty);
  });

  test('capital letter trace rejects skipping to a later stroke', () {
    const size = Size(400, 400);
    final path = LetterTraceMath.pathFor('A', size);
    final metrics = path.computeMetrics().toList();
    expect(metrics.length, greaterThan(1));
    final last =
        metrics.last.getTangentForOffset(metrics.last.length)!.position;
    final jump = LetterTraceMath.hitProgress('A', size, last);
    expect(jump.accepted, isFalse);
    final total = LetterTraceMath.totalLength(path);
    double progress = 0;
    for (final metric in metrics) {
      for (int i = 0; i <= 100; i++) {
        final p = metric.getTangentForOffset(metric.length * i / 100)!.position;
        final hit = LetterTraceMath.hitProgress('A', size, p, from: progress);
        if (hit.accepted && hit.progress > progress) progress = hit.progress;
      }
    }
    expect(total, greaterThan(0));
    expect(progress, closeTo(1, .001));
  });
}
