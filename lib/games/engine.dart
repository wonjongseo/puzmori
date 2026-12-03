import 'dart:math' as math;

import 'catalog.dart';

part 'match_games.dart';
part 'logic_games.dart';
part 'board_games.dart';
part 'action_games.dart';
part 'tangram_game.dart';

class GameButton {
  const GameButton(this.text, this.code);
  final String text;
  final int code;
}

/// All mutable game state lives here, independently of widgets and platform APIs.
abstract class Puzzle {
  Puzzle(this.info, this.seed, this.rows, this.cols)
    : rng = seed & 0x7fffffff,
      b = List.filled(rows * cols, 0);
  final GameInfo info;
  final int seed;
  final int rows, cols;
  int rng, score = 0, moves = 0, selected = -1, turn = 1, clock = 0;
  int status = 0; // 0 active, 1 win, 2 loss, 3 draw
  List<int> b, aux = [], path = [], meta = [];
  List<String> words = [];
  final List<Map<String, dynamic>> _history = [];
  int get size => rows * cols;
  bool get ended => status != 0;
  bool get won => status == 1;
  bool get canUndo => !info.live && !ended && _history.isNotEmpty;
  bool get directions => false;
  bool get numbered => false;
  bool get isHex => false;
  bool get canHint => const {
    'match3',
    'dice_merge',
    'number_connect',
    'mahjong',
    'sudoku',
    'nonogram',
    'pipe',
    'one_stroke',
    'cross_sums',
    'number_fill',
    'water_sort',
    'ball_sort',
    'nuts_bolts',
    'ring_sort',
    'maze',
    'rotating_maze',
  }.contains(info.id);
  String get objective => '';
  String get detail => '';
  List<String> get rowClues => const [];
  List<String> get colClues => const [];
  List<GameButton> get buttons => const [];
  int random(int n) {
    rng = (1103515245 * rng + 12345) & 0x7fffffff;
    return (rng >> 8) % n;
  }

  void shuffle<T>(List<T> a) {
    for (var i = a.length - 1; i > 0; i--) {
      final j = random(i + 1);
      final v = a[i];
      a[i] = a[j];
      a[j] = v;
    }
  }

  List<int> neighbors(int i) => [
    if (i >= cols) i - cols,
    if (i % cols < cols - 1) i + 1,
    if (i + cols < size) i + cols,
    if (i % cols > 0) i - 1,
  ];
  int step(int i, int d) {
    final r = i ~/ cols + const [-1, 0, 1, 0][d];
    final c = i % cols + const [0, 1, 0, -1][d];
    return r >= 0 && r < rows && c >= 0 && c < cols ? r * cols + c : -1;
  }

  bool valid(int i) => i >= 0 && i < size;
  void tap(int i) {}
  void hold(int i) => tap(i);
  void move(int d) {}
  void action(int code) {}
  void tick() {}
  bool hint() => false;
  String label(int i) => b[i] == 0 ? '' : '${b[i]}';
  int tone(int i) => b[i] == 0 ? 0 : (b[i].abs() - 1) % 8 + 1;
  bool highlighted(int i) => selected == i;
  void remember() {
    if (info.live || ended) return;
    _history.add(snapshot());
    if (_history.length > 40) _history.removeAt(0);
  }

  bool undo() {
    if (!canUndo) return false;
    restore(_history.removeLast());
    return true;
  }

  void win() {
    status = 1;
    score = math.max(score, 10);
  }

  void lose() {
    status = 2;
  }

  Map<String, dynamic> snapshot() => {
    'v': 1,
    'id': info.id,
    'seed': seed,
    'b': List<int>.of(b),
    'aux': List<int>.of(aux),
    'path': List<int>.of(path),
    'meta': List<int>.of(meta),
    'words': List<String>.of(words),
    'rng': rng,
    'score': score,
    'moves': moves,
    'selected': selected,
    'turn': turn,
    'clock': clock,
    'status': status,
  };
  void restore(Map<String, dynamic> data) {
    if (data['v'] != 1 || data['id'] != info.id || data['seed'] != seed) {
      throw const FormatException('Invalid puzzle version');
    }
    final board = List<int>.from(data['b'] as List);
    if (board.length != size) throw const FormatException('Invalid board size');
    b = board;
    aux = List<int>.from(data['aux'] as List);
    path = List<int>.from(data['path'] as List);
    meta = List<int>.from(data['meta'] as List);
    words = List<String>.from(data['words'] as List);
    rng = data['rng'] as int;
    score = data['score'] as int;
    moves = data['moves'] as int;
    selected = data['selected'] as int;
    turn = data['turn'] as int;
    clock = data['clock'] as int;
    status = data['status'] as int;
  }
}

const symbols = ['', '✿', '◆', '●', '▲', '★', '☾', '✚', '⬢'];
const fruit = ['', '●', '🍒', '🍓', '🍇', '🍊', '🍎', '🍐', '🍑', '🍍', '🍉'];
String colorSymbol(int n) => n == 0 ? '' : symbols[(n - 1) % 8 + 1];

Puzzle createPuzzle(String id, int seed, {int difficulty = 1}) {
  final info = gameById(id);
  return switch (id) {
    'match3' || 'dice_merge' => MatchPuzzle(info, seed, difficulty: difficulty),
    'tangram' when difficulty >= 2 => TangramPuzzle(info, seed, difficulty: difficulty),
    'block' || 'polygon_fill' || 'tangram' => BlocksPuzzle(info, seed),
    'merge2048' => NumberMerge(info, seed),
    'water_sort' ||
    'ball_sort' ||
    'nuts_bolts' ||
    'ring_sort' => SortPuzzle(info, seed, difficulty: difficulty),
    'fruit_merge' => FruitPuzzle(info, seed),
    'triple_tile' => TrioPuzzle(info, seed),
    'mahjong' || 'number_connect' => PairPuzzle(info, seed, difficulty: difficulty),
    'hex_merge' => HexPuzzle(info, seed),
    'sudoku' => SudokuPuzzle(info, seed, difficulty),
    'minesweeper' => MinePuzzle(info, seed, difficulty),
    'nonogram' => NonogramPuzzle(info, seed, difficulty: difficulty),
    'memory' => MemoryPuzzle(info, seed, difficulty: difficulty),
    'pipe' => PipePuzzle(info, seed, difficulty: difficulty),
    'sliding' => SlidePuzzle(info, seed, difficulty: difficulty),
    'maze' || 'rotating_maze' || 'sokoban' => MazePuzzle(info, seed, difficulty: difficulty),
    'dot_connect' || 'one_stroke' => TrailPuzzle(info, seed),
    'shikaku' => RectanglePuzzle(info, seed),
    'word_search' || 'word_connect' => WordPuzzle(info, seed),
    'cross_sums' || 'number_fill' => NumberFillPuzzle(info, seed),
    'lights' => LightsPuzzle(info, seed, difficulty: difficulty),
    'bridges' => BridgesPuzzle(info, seed),
    'block_escape' => EscapePuzzle(info, seed),
    'mirror' => MirrorPuzzle(info, seed),
    'gomoku' || 'tic_tac_toe' || 'connect4' => LinePuzzle(info, seed),
    'solitaire' when difficulty >= 2 => PyramidSolitairePuzzle(info, seed),
    'solitaire' => SolitairePuzzle(info, seed, difficulty: difficulty),
    'checkers' => CheckersPuzzle(info, seed),
    'othello' => ReversiPuzzle(info, seed),
    'mancala' => MancalaPuzzle(info, seed),
    'chess' => ChessPuzzle(info, seed),
    'snake' ||
    'brick_breaker' ||
    'reaction' ||
    'rhythm' ||
    'pinball' ||
    'duel' ||
    'driving' => LivePuzzle(info, seed, difficulty: difficulty),
    _ => throw ArgumentError.value(id),
  };
}
