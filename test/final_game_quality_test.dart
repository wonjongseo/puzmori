import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzmori/core/feedback.dart';
import 'package:puzmori/core/store.dart';
import 'package:puzmori/games/engine.dart';

void main() {
  test('nonogram sizes solve and restore', () {
    for (final mode in [1, 2, 3]) {
      for (var seed = 1; seed <= 8; seed++) {
        final p = createPuzzle('nonogram', seed, difficulty: mode);
        expect(p.rows, [5, 7, 10][mode - 1]);
        for (var i = 0; i < p.size && !p.ended; i++) {
          if (p.aux[i] == 1) p.tap(i);
        }
        expect(p.won, isTrue);
        final session = Session(runId: 'test', puzzle: p, difficulty: mode);
        final restored = Session.decode(jsonEncode(session.toJson()));
        expect(restored.puzzle.snapshot(), p.snapshot());
      }
    }
  });

  test('chess generated positions have a unique mate', () {
    for (var seed = 1; seed <= 64; seed++) {
      final p = createPuzzle('chess', seed) as ChessPuzzle;
      final solutions = p.mateMoves();
      expect(solutions.length, 1, reason: 'seed $seed');
      p.tap(solutions.single.$1);
      p.tap(solutions.single.$2);
      expect(p.won, isTrue);
    }
  });

  test('all geometric tangram layouts have a solution and restore', () {
    for (var seed = 1; seed <= 24; seed++) {
      final p = createPuzzle('tangram', seed, difficulty: 2) as TangramPuzzle;
      for (var i = 0; i < 7; i++) {
        expect(p.hint(), isTrue, reason: 'seed $seed piece $i');
      }
      expect(p.won, isTrue);
      final session = Session(runId: 'test', puzzle: p, difficulty: 2);
      final restored = Session.decode(jsonEncode(session.toJson()));
      expect(restored.puzzle.snapshot(), p.snapshot());
    }
  });

  test('layered mahjong can clear both layers', () {
    final p = createPuzzle('mahjong', 42, difficulty: 2) as PairPuzzle;
    for (var layer = 0; layer < 2; layer++) {
      for (var r = 0; r < p.rows; r++) {
        for (var c = 0; c < p.cols ~/ 2; c++) {
          p.tap(r * p.cols + c);
          p.tap((r + 1) * p.cols - 1 - c);
        }
      }
    }
    expect(p.won, isTrue);
    expect(p.score, 360);
  });

  test('sorting difficulty creates playable color counts', () {
    for (final id in ['water_sort', 'ball_sort', 'nuts_bolts', 'ring_sort']) {
      for (final mode in [0, 1, 2]) {
        final p = createPuzzle(id, 57, difficulty: mode) as SortPuzzle;
        expect(p.b.where((v) => v != 0).toSet().length, [3, 4, 6][mode]);
        expect(p.solution(), isNotNull);
      }
    }
  });

  test('match modes have distinct targets and endless can end', () {
    expect(
      (createPuzzle('match3', 5, difficulty: 0) as MatchPuzzle).target,
      800,
    );
    expect(
      (createPuzzle('match3', 5, difficulty: 13) as MatchPuzzle).target,
      3000,
    );
    final p = createPuzzle('match3', 5, difficulty: 3) as MatchPuzzle;
    final move = p.legalSwap()!;
    p.tap(move.$1);
    p.tap(move.$2);
    expect(p.ended, isFalse);
    p.action(-99);
    expect(p.ended, isTrue);
  });

  test('paddle games have lives and stage-dependent goals', () {
    for (final id in ['pinball', 'brick_breaker']) {
      final p = createPuzzle(id, 45, difficulty: 3) as LivePuzzle;
      expect(p.lives, 3);
      expect(p.pinTarget, 180);
      for (var i = 0; i < 30 && !p.ended; i++) {
        p.tick();
      }
      expect(p.lives, inInclusiveRange(0, 3));
    }
  });

  test('procedural themes are distinct PCM wave files', () {
    final logic = GameFeedback.composeMusic('logic');
    final board = GameFeedback.composeMusic('board');
    for (final bytes in [logic, board]) {
      expect(String.fromCharCodes(bytes.take(4)), 'RIFF');
      expect(String.fromCharCodes(bytes.skip(8).take(4)), 'WAVE');
      final data = ByteData.sublistView(bytes);
      expect(data.getUint32(4, Endian.little), bytes.length - 8);
      expect(data.getUint32(40, Endian.little), bytes.length - 44);
    }
    expect(logic.length, isNot(board.length));
  });
}
