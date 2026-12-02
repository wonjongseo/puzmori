import 'dart:convert';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzmori/games/catalog.dart';
import 'package:puzmori/games/engine.dart';
import 'package:puzmori/core/store.dart';
import 'package:puzmori/core/text.dart';

void main() {
  test('50 unique catalog entries and complete localized metadata', () {
    expect(games.length, 50);
    expect(games.map((g) => g.id).toSet().length, 50);
    for (final g in games) {
      expect(g.names.length, languageCodes.length);
      expect(g.rules.length, languageCodes.length);
      expect(g.rules.every((r) => r.isNotEmpty), true);
    }
  });
  for (final g in games) {
    test('${g.id}: initialize, render, exercise, serialize and restore', () {
      for (final seed in [101, 202, 303]) {
        final p = createPuzzle(g.id, seed);
        final same = createPuzzle(g.id, seed);
        expect(p.snapshot(), same.snapshot());
        final random = Random(seed);
        for (var n = 0; n < 130; n++) {
          expect(p.b.length, p.size);
          for (var i = 0; i < p.size; i++) {
            p.label(i);
            p.tone(i);
            p.highlighted(i);
          }
          p.detail;
          p.objective;
          p.rowClues;
          p.colClues;
          if (p.ended) break;
          switch (random.nextInt(8)) {
            case 0:
              p.tap(random.nextInt(p.size));
              break;
            case 1:
              p.hold(random.nextInt(p.size));
              break;
            case 2:
              if (p.directions) p.move(random.nextInt(4));
              break;
            case 3:
              if (p.canUndo) p.undo();
              break;
            case 4:
              if (p.numbered) p.action(random.nextInt(10));
              break;
            case 5:
              final buttons = p.buttons;
              if (buttons.isNotEmpty) {
                p.action(buttons[random.nextInt(buttons.length)].code);
              }
              break;
            case 6:
              if (p.canHint) p.hint();
              break;
            case 7:
              p.tick();
              break;
          }
        }
        final s = jsonDecode(jsonEncode(p.snapshot())) as Map<String, dynamic>;
        final r = createPuzzle(g.id, seed);
        r.restore(s);
        expect(r.snapshot(), p.snapshot());
      }
    });
  }
  test('match3 starts with no matches and accepts a legal swap', () {
    final p = createPuzzle('match3', 42) as MatchPuzzle;
    expect(p.matches(), isEmpty);
    final move = p.legalSwap()!;
    p.tap(move.$1);
    p.tap(move.$2);
    expect(p.moves, 1);
    expect(p.score, greaterThan(0));
    expect(p.matches(), isEmpty);
  });
  test('2048 merges each tile only once', () {
    final p = createPuzzle('merge2048', 4);
    p.b = [2, 2, 2, 2, ...List.filled(12, 0)];
    p.move(3);
    expect(p.b[0], 4);
    expect(p.b[1], 4);
    expect(p.score, 8);
  });
  test('sudoku unique solutions for each difficulty and seed', () {
    for (var d = 0; d < 3; d++) {
      for (final seed in [7, 21, 91]) {
        final p = createPuzzle('sudoku', seed, difficulty: d) as SudokuPuzzle;
        expect(SudokuPuzzle.countSudokuSolutions(List.of(p.b), 2), 1);
        for (var i = 0; i < p.size; i++) {
          if (p.b[i] == 0) {
            p.tap(i);
            p.action(p.aux[i]);
          }
        }
        expect(p.won, true);
      }
    }
  });
  test('sort games have solvable seeded boards and legal solver paths', () {
    for (final id in ['water_sort', 'ball_sort', 'nuts_bolts', 'ring_sort']) {
      for (final seed in [3, 14, 555, 2000, 9999]) {
        final p = createPuzzle(id, seed) as SortPuzzle;
        final route = p.solution();
        expect(route, isNotNull, reason: '$id $seed');
        for (final (from, to) in route!) {
          p.tap(from);
          p.tap(to);
        }
        expect(p.won, true, reason: '$id $seed');
      }
    }
  });
  test('minesweeper protects first cell and all neighbors', () {
    final p = createPuzzle('minesweeper', 5);
    p.tap(27);
    expect(p.aux[27], 0);
    expect(p.b[27], 1);
    expect(p.aux.where((v) => v == -1).length, 11);
  });
  test('memory mismatches stay briefly then are hidden', () {
    final p = createPuzzle('memory', 2);
    final j = p.aux.indexWhere((n) => n != p.aux[0]);
    p.tap(0);
    p.tap(j);
    expect(p.path.length, 2);
    p.tap(2);
    for (var k = 0; k < 4; k++) {
      p.tick();
    }
    expect(p.path, isEmpty);
    expect(p.b.where((v) => v > 0), isEmpty);
  });
  test('nonogram solution and pipe hints complete the puzzle', () {
    final n = createPuzzle('nonogram', 31);
    for (var i = 0; i < n.size; i++) {
      if (n.aux[i] == 1) n.tap(i);
    }
    expect(n.won, true);
    final p = createPuzzle('pipe', 2);
    for (var i = 0; i < p.size && !p.ended; i++) {
      expect(p.hint(), true);
    }
    expect(p.won, true);
  });
  test('local two-player win and draw', () {
    final p = createPuzzle('tic_tac_toe', 19);
    for (final i in [0, 3, 1, 4, 2]) {
      p.tap(i);
    }
    expect(p.won, true);
    expect(p.turn, 1);
    final draw = createPuzzle('tic_tac_toe', 19);
    for (final i in [0, 1, 2, 4, 3, 5, 7, 6, 8]) {
      draw.tap(i);
    }
    expect(draw.status, 3);
  });
  test('daily challenges are deterministic, unique and solo', () {
    final date = dayKey(DateTime(2026, 12, 1));
    expect(date, '2026-12-01');
    final first = dailyGames(date);
    expect(first.map((g) => g.id).toSet().length, 3);
    expect(first.map((g) => g.id), dailyGames(date).map((g) => g.id));
    expect(first.every((g) => !g.twoPlayers && !g.live), true);
  });
  test('session JSON preserves time, hint balance and seeded state', () {
    final p = createPuzzle('sudoku', 182, difficulty: 2);
    final s = Session(
      runId: 'run',
      puzzle: p,
      difficulty: 2,
      daily: '2026-12-01',
      seconds: 11,
      hints: 1,
    );
    final restored = Session.decode(jsonEncode(s.toJson()));
    expect(restored.toJson(), s.toJson());
  });
  test('invalid saved board rejected', () {
    final p = createPuzzle('pipe', 1);
    final bad = p.snapshot()..['b'] = [0];
    expect(() => p.restore(bad), throwsFormatException);
  });
  test('mirror puzzle has a winning orientation', () {
    final p = createPuzzle('mirror', 1);
    for (final (i, orientation) in [(8, 2), (26, 2), (28, 1)]) {
      if (!p.ended && p.b[i] != orientation) p.tap(i);
    }
    expect(p.won, true);
  });
  test('maze hint reaches the goal', () {
    final p = createPuzzle('maze', 19);
    for (var i = 0; i < 100 && !p.ended; i++) {
      expect(p.hint(), true);
    }
    expect(p.won, true);
  });
  test('mahjong mirrored layout can clear from edges', () {
    final p = createPuzzle('mahjong', 31);
    for (var r = 0; r < p.rows; r++) {
      for (var c = 0; c < p.cols ~/ 2; c++) {
        p.tap(r * p.cols + c);
        p.tap((r + 1) * p.cols - 1 - c);
      }
    }
    expect(p.won, true);
  });
  test('fruit circles merge on contact and retain physical state', () {
    final p = createPuzzle('fruit_merge', 55) as FruitPuzzle;
    p.aux = [1, 500, 1000, 0, 0, 1, 500, 1090, 0, 0];
    p.tick();
    expect(p.aux.length, 5);
    expect(p.aux[0], 2);
    expect(p.score, 40);
    p.drop(.5);
    final saved = p.snapshot();
    final restored = createPuzzle('fruit_merge', 55);
    restored.restore(saved);
    expect(restored.snapshot(), saved);
  });
}
