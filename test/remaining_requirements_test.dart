import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzmori/core/feedback.dart';
import 'package:puzmori/core/store.dart';
import 'package:puzmori/games/catalog.dart';
import 'package:puzmori/games/engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('nonogram generator rejects ambiguous clues and produces unique boards', () {
    expect(NonogramPuzzle.uniqueSolution([1, 0, 0, 1], 2), isFalse);
    expect(NonogramPuzzle.uniqueSolution([1, 1, 1, 0], 2), isTrue);
    for (final mode in [1, 2, 3]) {
      for (final seed in [17, 29, 71]) {
        final p = createPuzzle('nonogram', seed, difficulty: mode);
        expect(NonogramPuzzle.uniqueSolution(p.aux, p.rows), isTrue);
      }
    }
  });

  test('expanded tangram can be completed with its geometric solution', () {
    for (var seed = 1; seed <= 32; seed++) {
      final p = createPuzzle('tangram', seed, difficulty: 3) as TangramPuzzle;
      for (var i = 0; i < 7; i++) {
        expect(p.hint(), isTrue, reason: '$seed:$i');
      }
      expect(p.won, isTrue);
    }
  });

  test('new chess positions are unique legal mate-in-one puzzles', () {
    for (var seed = 1; seed <= 120; seed++) {
      final p = createPuzzle('chess', seed) as ChessPuzzle;
      expect(p.mateMoves(), hasLength(1), reason: 'seed $seed');
    }
  });

  test('pyramid solitaire has a known legal complementary sequence', () {
    for (final seed in [1, 17, 123]) {
      final p = createPuzzle('solitaire', seed, difficulty: 2) as PyramidSolitairePuzzle;
      final order = [for (var r = p.rows - 1; r >= 0; r--)
        for (var c = 0; c <= r; c++) r * p.cols + c];
      for (var i = 0; i < order.length; i += 2) {
        expect(p.exposed(order[i]), isTrue);
        expect(p.exposed(order[i + 1]), isTrue);
        p.tap(order[i]); p.tap(order[i + 1]);
      }
      expect(p.won, isTrue);
    }
  });

  test('three-layer mahjong preserves legal top-to-bottom solution', () {
    final p = createPuzzle('mahjong', 71, difficulty: 3) as PairPuzzle;
    for (var r = 1; r < p.rows - 1; r++) {
      p.tap(r * p.cols + 2);
      p.tap(r * p.cols + 3);
    }
    for (var r = 1; r < p.rows - 1; r++) {
      for (var c = 0; c < p.cols ~/ 2; c++) {
        p.tap(r * p.cols + c); p.tap((r + 1) * p.cols - 1 - c);
      }
    }
    for (var r = 0; r < p.rows; r++) {
      for (var c = 0; c < p.cols ~/ 2; c++) {
        p.tap(r * p.cols + c); p.tap((r + 1) * p.cols - 1 - c);
      }
    }
    expect(p.won, isTrue);
    expect(p.score, 340);
  });

  test('stage unlock and fixed stage seed', () {
    final s = PlayerStore();
    expect(s.stageUnlocked('match3', 4), isTrue);
    expect(s.stageUnlocked('match3', 5), isFalse);
    s.completedStages.add('match3:1');
    expect(s.stageUnlocked('match3', 5), isTrue);
    expect(s.stageUnlocked('match3', 6), isFalse);
    final a = s.start(gameById('match3'), difficulty: 5);
    final b = s.start(gameById('match3'), difficulty: 5);
    expect(a.puzzle.snapshot(), b.puzzle.snapshot());
    expect(a.runId, isNot(b.runId));
  });

  test('logic sizes restore in every new difficulty', () {
    for (final id in ['memory', 'pipe', 'sliding', 'maze', 'rotating_maze', 'lights']) {
      final easy = createPuzzle(id, 81, difficulty: 0);
      final hard = createPuzzle(id, 81, difficulty: 2);
      expect(hard.size, greaterThan(easy.size));
      final session = Session(runId: 'test', puzzle: hard, difficulty: 2);
      expect(Session.decode(jsonEncode(session.toJson())).puzzle.snapshot(), hard.snapshot());
    }
  });

  test('continuous arcade coordinates survive save and restore', () {
    for (final id in ['pinball', 'brick_breaker']) {
      final p = createPuzzle(id, 54) as LivePuzzle;
      p.steerPaddle(3.25);
      expect(p.paddleX, 3.25);
      final x = p.ballX;
      p.tick();
      expect(p.ballX, isNot(x));
      final session = Session(runId: 'test', puzzle: p, difficulty: 1);
      final restored = Session.decode(jsonEncode(session.toJson())).puzzle as LivePuzzle;
      expect(restored.ballX, p.ballX);
      expect(restored.ballY, p.ballY);
      expect(restored.paddleX, p.paddleX);
    }
  });

  test('special tile combination is a legal move without three equal colors', () {
    final p = createPuzzle('match3', 45, difficulty: 3) as MatchPuzzle;
    p.b[0] = 11;
    p.b[1] = 22;
    p.tap(0); p.tap(1);
    expect(p.moves, 1);
    expect(p.score, greaterThan(30));
  });

  test('game-specific cues produce different audio fingerprints', () {
    final a = GameFeedback.wave(GameCue.move, gameId: 'sudoku');
    final b = GameFeedback.wave(GameCue.move, gameId: 'pinball');
    expect(Object.hashAll(a), isNot(Object.hashAll(b)));
  });
}
