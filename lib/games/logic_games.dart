part of 'engine.dart';

class SudokuPuzzle extends Puzzle {
  SudokuPuzzle(GameInfo info, int seed, int difficulty)
    : super(info, seed, 9, 9) {
    final nums = List.generate(9, (i) => i + 1);
    shuffle(nums);
    aux = List.generate(81, (i) => nums[(i ~/ 9 * 3 + i ~/ 27 + i % 9) % 9]);
    b = List<int>.of(aux);
    final order = List.generate(size, (i) => i);
    shuffle(order);
    final target = [34, 43, 50][difficulty.clamp(0, 2).toInt()];
    var removed = 0;
    for (final i in order) {
      final v = b[i];
      b[i] = 0;
      if (countSudokuSolutions(List<int>.of(b), 2) == 1) {
        removed++;
      } else {
        b[i] = v;
      }
      if (removed >= target) break;
    }
    meta = List<int>.of(b);
    path = List.filled(size, 0);
  }
  static bool _allowed(List<int> a, int i, int n) {
    for (var j = 0; j < 81; j++) {
      if (j != i &&
          a[j] == n &&
          (i ~/ 9 == j ~/ 9 ||
              i % 9 == j % 9 ||
              (i ~/ 27 == j ~/ 27 && i % 9 ~/ 3 == j % 9 ~/ 3))) {
        return false;
      }
    }
    return true;
  }

  static int countSudokuSolutions(List<int> a, int limit) {
    var best = -1;
    var options = <int>[];
    for (var i = 0; i < 81; i++) {
      if (a[i] != 0) continue;
      final choices = [
        for (var n = 1; n <= 9; n++)
          if (_allowed(a, i, n)) n,
      ];
      if (choices.isEmpty) return 0;
      if (best < 0 || choices.length < options.length) {
        best = i;
        options = choices;
        if (options.length == 1) break;
      }
    }
    if (best < 0) return 1;
    var count = 0;
    for (final n in options) {
      a[best] = n;
      count += countSudokuSolutions(a, limit - count);
      a[best] = 0;
      if (count >= limit) break;
    }
    return count;
  }

  @override
  bool get numbered => true;
  @override
  String get objective => '${b.where((v) => v > 0).length}/81';
  @override
  String get detail => turn == 2 ? '✎' : '';
  @override
  int tone(int i) => meta[i] > 0
      ? 7
      : b[i] == 0
      ? 0
      : _allowed(b, i, b[i])
      ? 2
      : 5;
  @override
  String label(int i) => b[i] > 0
      ? '${b[i]}'
      : [
          for (var n = 1; n <= 9; n++)
            if (path[i] & (1 << n) != 0) n,
        ].join('');
  @override
  void tap(int i) {
    if (!ended) selected = i;
  }

  @override
  List<GameButton> get buttons => [GameButton(turn == 2 ? '✎ ✓' : '✎', -1)];
  @override
  void action(int code) {
    if (ended) return;
    if (code == -1) {
      turn = turn == 2 ? 1 : 2;
      return;
    }
    if (selected < 0 || meta[selected] != 0 || code < 0 || code > 9) return;
    remember();
    moves++;
    if (turn == 2 && code > 0 && b[selected] == 0) {
      path[selected] ^= 1 << code;
      return;
    }
    b[selected] = code;
    path[selected] = 0;
    if (b.every((v) => v > 0) &&
        List.generate(size, (i) => _allowed(b, i, b[i])).every((v) => v)) {
      score = 810;
      win();
    }
  }

  @override
  bool hint() {
    final i =
        selected >= 0 && meta[selected] == 0 && b[selected] != aux[selected]
        ? selected
        : List.generate(
            size,
            (i) => i,
          ).firstWhere((i) => b[i] != aux[i], orElse: () => -1);
    if (i < 0) return false;
    selected = i;
    turn = 1;
    action(aux[i]);
    return true;
  }
}

class MinePuzzle extends Puzzle {
  MinePuzzle(GameInfo info, int seed, int difficulty)
    : super(info, seed, 8, 8) {
    aux = List.filled(size, 0);
    meta = [8 + difficulty.clamp(0, 2).toInt() * 3, 0];
  }
  @override
  String get objective => '⚑ ${meta[0] - b.where((v) => v == 2).length}';
  @override
  String label(int i) {
    if (b[i] == 2) return '⚑';
    if (b[i] == 0) return '';
    return aux[i] < 0
        ? '✹'
        : aux[i] == 0
        ? '·'
        : '${aux[i]}';
  }

  @override
  int tone(int i) => b[i] == 2
      ? 5
      : b[i] == 0
      ? 7
      : aux[i] < 0
      ? 5
      : 0;
  List<int> around(int i) => [
    for (
      var r = math.max(0, i ~/ cols - 1);
      r <= math.min(rows - 1, i ~/ cols + 1);
      r++
    )
      for (
        var c = math.max(0, i % cols - 1);
        c <= math.min(cols - 1, i % cols + 1);
        c++
      )
        if (r * cols + c != i) r * cols + c,
  ];
  void _generate(int i) {
    final safe = {i, ...around(i)};
    final order = [
      for (var j = 0; j < size; j++)
        if (!safe.contains(j)) j,
    ];
    shuffle(order);
    for (final j in order.take(meta[0])) {
      aux[j] = -1;
    }
    for (var j = 0; j < size; j++) {
      if (aux[j] != -1) aux[j] = around(j).where((k) => aux[k] == -1).length;
    }
    meta[1] = 1;
  }

  @override
  void hold(int i) {
    if (ended || b[i] == 1) return;
    remember();
    b[i] = b[i] == 2 ? 0 : 2;
  }

  @override
  void tap(int i) {
    if (ended || b[i] != 0) return;
    remember();
    if (meta[1] == 0) _generate(i);
    moves++;
    if (aux[i] == -1) {
      for (var j = 0; j < size; j++) {
        if (aux[j] == -1) b[j] = 1;
      }
      lose();
      return;
    }
    final queue = [i];
    b[i] = 1;
    for (var n = 0; n < queue.length; n++) {
      final j = queue[n];
      if (aux[j] != 0) continue;
      for (final k in around(j)) {
        if (b[k] == 0 && aux[k] >= 0) {
          b[k] = 1;
          queue.add(k);
        }
      }
    }
    score = b.where((v) => v == 1).length * 10;
    if (b.where((v) => v == 1).length == size - meta[0]) win();
  }
}

List<int> _runs(Iterable<int> a) {
  final result = <int>[];
  var n = 0;
  for (final v in a) {
    if (v == 1) {
      n++;
    } else if (n > 0) {
      result.add(n);
      n = 0;
    }
  }
  if (n > 0) result.add(n);
  return result.isEmpty ? [0] : result;
}

class NonogramPuzzle extends Puzzle {
  NonogramPuzzle(GameInfo info, int seed, {int difficulty = 1})
    : super(info, seed, difficulty >= 3 ? 10 : difficulty == 2 ? 7 : 5,
        difficulty >= 3 ? 10 : difficulty == 2 ? 7 : 5) {
    // Only publish a board when its exact row/column clues have one solution.
    // A bounded search refuses uncertain candidates instead of guessing.
    for (var attempt = 0; attempt < 24; attempt++) {
      final candidate = List.generate(size, (_) => random(100) < 55 ? 1 : 0);
      if (uniqueSolution(candidate, rows)) {
        aux = candidate;
        return;
      }
    }
    // Nested rows are uniquely determined by their distinct sums, even after
    // row permutations, reflection or transposition.
    final lengths = List.generate(rows, (i) => i + 1);
    shuffle(lengths);
    final mirror = random(2) == 1;
    final transpose = random(2) == 1;
    aux = List.generate(size, (i) {
      final r = transpose ? i % cols : i ~/ cols;
      final c = transpose ? i ~/ cols : i % cols;
      return (mirror ? cols - 1 - c : c) < lengths[r] ? 1 : 0;
    });
  }

  static final _patternsBySize = <int, Map<String, List<int>>>{};

  /// Exact count up to two solutions; false also means search budget exhausted.
  static bool uniqueSolution(List<int> board, int n, {int budget = 12000}) {
    if (n < 1 || n > 10 || board.length != n * n ||
        board.any((v) => v != 0 && v != 1)) return false;
    final patterns = _patternsBySize.putIfAbsent(n, () {
      final out = <String, List<int>>{};
      for (var mask = 0; mask < (1 << n); mask++) {
        final clue = _runs(List.generate(n, (i) => (mask >> i) & 1)).join(',');
        out.putIfAbsent(clue, () => []).add(mask);
      }
      return out;
    });
    final rowOptions = List.generate(n, (r) =>
      patterns[_runs(board.sublist(r * n, (r + 1) * n)).join(',')]!);
    final colOptions = List.generate(n, (c) =>
      patterns[_runs(List.generate(n, (r) => board[r * n + c])).join(',')]!);
    var count = 0, visited = 0;
    var exceeded = false;
    void search(int row, List<List<int>> columns) {
      if (count >= 2 || exceeded) return;
      if (++visited > budget) { exceeded = true; return; }
      if (row == n) { count++; return; }
      for (final mask in rowOptions[row]) {
        final next = List.generate(n, (c) => columns[c]
          .where((v) => ((v >> row) & 1) == ((mask >> c) & 1)).toList());
        if (next.any((v) => v.isEmpty)) continue;
        search(row + 1, next);
        if (count >= 2 || exceeded) return;
      }
    }
    search(0, colOptions);
    return count == 1 && !exceeded;
  }
  List<int> _row(int r, List<int> a) =>
      _runs(a.sublist(r * cols, (r + 1) * cols));
  List<int> _col(int c, List<int> a) =>
      _runs(List.generate(rows, (r) => a[r * cols + c]));
  bool _same(List<int> a, List<int> c) => a.join(',') == c.join(',');
  @override
  List<String> get rowClues =>
      List.generate(rows, (r) => _row(r, aux).join(' '));
  @override
  List<String> get colClues =>
      List.generate(cols, (c) => _col(c, aux).join('\n'));
  @override
  String label(int i) => b[i] == 2
      ? '×'
      : b[i] == 1
      ? '■'
      : '';
  @override
  int tone(int i) => b[i] == 1 ? 2 : 0;
  @override
  void hold(int i) {
    if (ended) return;
    remember();
    b[i] = b[i] == 2 ? 0 : 2;
    moves++;
    _check();
  }

  @override
  void tap(int i) {
    if (ended) return;
    remember();
    b[i] = b[i] == 1 ? 0 : 1;
    moves++;
    _check();
  }

  void _check() {
    if (List.generate(
          rows,
          (r) => _same(_row(r, b), _row(r, aux)),
        ).every((v) => v) &&
        List.generate(
          cols,
          (c) => _same(_col(c, b), _col(c, aux)),
        ).every((v) => v)) {
      score = 250;
      win();
    }
  }

  @override
  bool hint() {
    final i = List.generate(
      size,
      (i) => i,
    ).firstWhere((i) => (b[i] == 1 ? 1 : 0) != aux[i], orElse: () => -1);
    if (i < 0) return false;
    remember();
    b[i] = aux[i] == 1 ? 1 : 2;
    _check();
    return true;
  }
}

class MemoryPuzzle extends Puzzle {
  MemoryPuzzle(GameInfo info, int seed, {int difficulty = 1}) : super(info, seed, difficulty == 0 ? 2 : 4, difficulty >= 2 ? 6 : 4) {
    aux = List.generate(size, (i) => i ~/ 2 + 1);
    shuffle(aux);
  }
  @override
  bool get canUndo => false;
  @override
  bool get canHint => false;
  @override
  String label(int i) => b[i] > 0 ? (size > 16 ? '${aux[i]}' : colorSymbol(aux[i])) : '?';
  @override
  int tone(int i) => b[i] > 0 ? (aux[i] - 1) % 8 + 1 : 7;
  @override
  String get objective => '${b.where((v) => v == 2).length ~/ 2}/${size ~/ 2}';
  @override
  void tap(int i) {
    if (ended || b[i] > 0 || path.length == 2) return;
    b[i] = 1;
    path.add(i);
    if (path.length == 2) {
      moves++;
      clock = 0;
      if (aux[path[0]] == aux[path[1]]) {
        b[path[0]] = 2;
        b[path[1]] = 2;
        path.clear();
        score += 50;
        if (b.every((v) => v == 2)) win();
      }
    }
  }

  @override
  void tick() {
    if (path.length == 2 && ++clock >= 4) {
      for (final i in path) {
        b[i] = 0;
      }
      path.clear();
      clock = 0;
    }
  }
}

class PipePuzzle extends Puzzle {
  PipePuzzle(GameInfo info, int seed, {int difficulty = 1}) : super(info, seed, difficulty == 0 ? 4 : difficulty >= 2 ? 7 : 5, difficulty == 0 ? 4 : difficulty >= 2 ? 7 : 5) {
    final visited = {0};
    final stack = [0];
    while (stack.isNotEmpty) {
      final i = stack.last;
      final opts = [
        for (var d = 0; d < 4; d++)
          if (step(i, d) >= 0 && !visited.contains(step(i, d))) d,
      ];
      if (opts.isEmpty) {
        stack.removeLast();
        continue;
      }
      final d = opts[random(opts.length)], j = step(i, d);
      b[i] |= 1 << d;
      b[j] |= 1 << ((d + 2) % 4);
      visited.add(j);
      stack.add(j);
    }
    aux = List<int>.of(b);
    for (var i = 0; i < size; i++) {
      for (var n = random(4); n > 0; n--) {
        b[i] = _rotate(b[i]);
      }
    }
    if (_solved()) b[0] = _rotate(b[0]);
  }
  static int _rotate(int mask) => ((mask << 1) | (mask >> 3)) & 15;
  bool _solved() {
    for (var i = 0; i < size; i++) {
      for (var d = 0; d < 4; d++) {
        final j = step(i, d);
        final a = b[i] & (1 << d) != 0;
        final c = j >= 0 && b[j] & (1 << ((d + 2) % 4)) != 0;
        if (a != c) return false;
      }
    }
    final seen = {0};
    final queue = [0];
    for (var k = 0; k < queue.length; k++) {
      final i = queue[k];
      for (var d = 0; d < 4; d++) {
        final j = step(i, d);
        if (j >= 0 && b[i] & (1 << d) != 0 && seen.add(j)) queue.add(j);
      }
    }
    return seen.length == size;
  }

  @override
  String label(int i) => const [
    '·',
    '╵',
    '╶',
    '└',
    '╷',
    '│',
    '┌',
    '├',
    '╴',
    '┘',
    '─',
    '┴',
    '┐',
    '┤',
    '┬',
    '┼',
  ][b[i]];
  @override
  int tone(int i) => 2;
  @override
  void tap(int i) {
    if (ended) return;
    remember();
    b[i] = _rotate(b[i]);
    moves++;
    if (_solved()) {
      score = 250;
      win();
    }
  }

  @override
  bool hint() {
    final i = List.generate(
      size,
      (i) => i,
    ).firstWhere((i) => b[i] != aux[i], orElse: () => -1);
    if (i < 0) return false;
    remember();
    b[i] = aux[i];
    if (_solved()) win();
    return true;
  }
}

class SlidePuzzle extends Puzzle {
  SlidePuzzle(GameInfo info, int seed, {int difficulty = 1}) : super(info, seed, difficulty == 0 ? 3 : difficulty >= 2 ? 5 : 4, difficulty == 0 ? 3 : difficulty >= 2 ? 5 : 4) {
    b = List.generate(size, (i) => (i + 1) % size);
    var empty = size - 1, last = -1;
    for (var k = 0; k < (difficulty == 0 ? 30 : difficulty >= 2 ? 180 : 100); k++) {
      final a = neighbors(empty).where((i) => i != last).toList();
      final next = a[random(a.length)];
      b[empty] = b[next];
      b[next] = 0;
      last = empty;
      empty = next;
    }
  }
  @override
  void tap(int i) {
    if (ended) return;
    final empty = b.indexOf(0);
    if (!neighbors(empty).contains(i)) return;
    remember();
    b[empty] = b[i];
    b[i] = 0;
    moves++;
    if (List.generate(size, (j) => b[j] == (j + 1) % size).every((v) => v)) {
      score = 150;
      win();
    }
  }

  @override
  bool get directions => true;
  @override
  void move(int d) {
    final i = step(b.indexOf(0), (d + 2) % 4);
    if (i >= 0) tap(i);
  }
}

class MazePuzzle extends Puzzle {
  MazePuzzle(GameInfo info, int seed, {int difficulty = 1})
    : super(
        info,
        seed,
        info.id == 'sokoban' ? 7 : difficulty == 0 ? 7 : difficulty >= 2 ? 13 : 9,
        info.id == 'sokoban' ? 7 : difficulty == 0 ? 7 : difficulty >= 2 ? 13 : 9,
      ) {
    if (info.id == 'sokoban') {
      b = [
        1,
        1,
        1,
        1,
        1,
        1,
        1,
        1,
        0,
        0,
        0,
        0,
        0,
        1,
        1,
        0,
        2,
        0,
        2,
        0,
        1,
        1,
        0,
        3,
        0,
        3,
        0,
        1,
        1,
        0,
        0,
        0,
        0,
        0,
        1,
        1,
        0,
        0,
        0,
        0,
        0,
        1,
        1,
        1,
        1,
        1,
        1,
        1,
        1,
      ];
      meta = [8];
      aux = [23, 25];
      return;
    }
    b = List.filled(size, 1);
    b[0] = 0;
    final stack = [0];
    while (stack.isNotEmpty) {
      final i = stack.last;
      final candidates = <(int, int)>[];
      for (var d = 0; d < 4; d++) {
        final j = step(i, d);
        if (j < 0) continue;
        final k = step(j, d);
        if (k >= 0 && b[k] == 1) candidates.add((j, k));
      }
      if (candidates.isEmpty) {
        stack.removeLast();
        continue;
      }
      final p = candidates[random(candidates.length)];
      b[p.$1] = 0;
      b[p.$2] = 0;
      stack.add(p.$2);
    }
    aux = [size - 1];
    meta = [0];
  }
  bool get crate => info.id == 'sokoban';
  @override
  bool get directions => true;
  @override
  String label(int i) => i == meta[0]
      ? '●'
      : b[i] == 1
      ? '▧'
      : crate && b[i] == 2
      ? '▣'
      : aux.contains(i)
      ? '⚑'
      : '';
  @override
  int tone(int i) => i == meta[0]
      ? 3
      : b[i] == 1
      ? 7
      : b[i] == 2
      ? 4
      : aux.contains(i)
      ? 2
      : 0;
  @override
  List<GameButton> get buttons =>
      info.id == 'rotating_maze' ? [const GameButton('↻', 1)] : [];
  @override
  void action(int code) {
    if (ended || info.id != 'rotating_maze') return;
    remember();
    int rot(int j) => (j % cols) * cols + cols - 1 - j ~/ cols;
    final a = List.filled(size, 0);
    for (var i = 0; i < size; i++) {
      a[rot(i)] = b[i];
    }
    b = a;
    meta[0] = rot(meta[0]);
    aux = aux.map(rot).toList();
    moves++;
  }

  @override
  bool hint() {
    if (crate || ended) return false;
    final start = meta[0], goal = aux[0];
    final queue = [start], parent = <int, int>{start: -1};
    for (var k = 0; k < queue.length; k++) {
      final j = queue[k];
      if (j == goal) break;
      for (final n in neighbors(j)) {
        if (b[n] != 1 && !parent.containsKey(n)) {
          parent[n] = j;
          queue.add(n);
        }
      }
    }
    if (!parent.containsKey(goal) || start == goal) return false;
    var j = goal;
    while (parent[j] != start) {
      j = parent[j]!;
    }
    tap(j);
    return true;
  }

  @override
  void tap(int i) {
    for (var d = 0; d < 4; d++) {
      if (step(meta[0], d) == i) {
        move(d);
        return;
      }
    }
  }

  @override
  void move(int d) {
    if (ended) return;
    final i = step(meta[0], d);
    if (i < 0 || b[i] == 1) return;
    if (crate && b[i] == 2) {
      final j = step(i, d);
      if (j < 0 || b[j] == 1 || b[j] == 2) return;
      remember();
      b[j] = 2;
      b[i] = aux.contains(i) ? 3 : 0;
    } else {
      remember();
    }
    meta[0] = i;
    moves++;
    if (crate ? aux.every((j) => b[j] == 2) : aux.contains(i)) {
      score = 200;
      win();
    }
  }
}

class TrailPuzzle extends Puzzle {
  TrailPuzzle(GameInfo info, int seed) : super(info, seed, 5, 5) {
    if (info.id == 'dot_connect') {
      for (var r = 0; r < rows; r++) {
        aux.add(r * cols);
        aux.add((r + 1) * cols - 1);
        b[r * cols] = r + 1;
        b[(r + 1) * cols - 1] = r + 1;
      }
    } else {
      aux = List.generate(
        size,
        (i) => i ~/ cols % 2 == 0 ? i : i ~/ cols * cols + cols - 1 - i % cols,
      );
      b[aux.first] = 1;
      path = [aux.first];
      if (random(2) == 1) {
        aux = aux.reversed.toList();
        b = List.filled(size, 0);
        b[aux.first] = 1;
        path = [aux.first];
      }
    }
  }
  bool get dots => info.id == 'dot_connect';
  @override
  String label(int i) =>
      dots ? (b[i] > 0 ? colorSymbol(b[i]) : '') : (b[i] > 0 ? '${b[i]}' : '');
  @override
  bool highlighted(int i) => path.isNotEmpty && path.last == i;
  @override
  void tap(int i) {
    if (ended) return;
    if (dots) {
      if (aux.contains(i) && path.isEmpty) {
        if (meta.contains(b[i])) return;
        path = [i];
        selected = i;
        return;
      }
      if (path.isEmpty ||
          !neighbors(path.last).contains(i) ||
          path.contains(i)) {
        return;
      }
      final c = b[path.first];
      if (b[i] != 0 && (!aux.contains(i) || b[i] != c)) return;
      remember();
      b[i] = c;
      path.add(i);
      moves++;
      if (aux.contains(i)) {
        meta.add(c);
        path.clear();
        selected = -1;
        score += 50;
        if (meta.length == rows) win();
      }
      return;
    }
    if (b[i] > 0 || !neighbors(path.last).contains(i)) return;
    remember();
    path.add(i);
    b[i] = path.length;
    moves++;
    if (path.length == size) {
      score = 250;
      win();
    } else if (neighbors(i).every((j) => b[j] > 0)) {
      lose();
    }
  }

  @override
  bool hint() {
    if (dots) return false;
    if (path.length >= aux.length ||
        !List.generate(path.length, (i) => path[i] == aux[i]).every((v) => v)) {
      return false;
    }
    tap(aux[path.length]);
    return true;
  }
}

class RectanglePuzzle extends Puzzle {
  RectanglePuzzle(GameInfo info, int seed) : super(info, seed, 6, 6) {
    aux = List.filled(size, 0);
    for (var r = 0; r < rows; r += 2) {
      for (var c = 0; c < cols; c += 3) {
        aux[(r + random(2)) * cols + c + random(3)] = 6;
      }
    }
    if (random(2) == 1) {
      final old = List<int>.of(aux);
      aux = List.generate(size, (i) => old[(i % cols) * cols + i ~/ cols]);
    }
  }
  @override
  String label(int i) => aux[i] > 0
      ? '${aux[i]}'
      : b[i] > 0
      ? '■'
      : '';
  @override
  void tap(int i) {
    if (ended || b[i] > 0) return;
    if (selected < 0) {
      selected = i;
      return;
    }
    final r1 = math.min(selected ~/ cols, i ~/ cols),
        r2 = math.max(selected ~/ cols, i ~/ cols);
    final c1 = math.min(selected % cols, i % cols),
        c2 = math.max(selected % cols, i % cols);
    final cells = [
      for (var r = r1; r <= r2; r++)
        for (var c = c1; c <= c2; c++) r * cols + c,
    ];
    final clues = cells.where((j) => aux[j] > 0).toList();
    if (cells.any((j) => b[j] > 0) ||
        clues.length != 1 ||
        aux[clues.first] != cells.length) {
      selected = i;
      return;
    }
    remember();
    moves++;
    for (final j in cells) {
      b[j] = moves;
    }
    selected = -1;
    score += cells.length * 5;
    if (b.every((v) => v > 0)) win();
  }
}

class WordPuzzle extends Puzzle {
  WordPuzzle(GameInfo info, int seed) : super(info, seed, 6, 6) {
    final p = const [
      ['GARDEN', 'FLOWER', 'LEAF', 'SEED', 'RAIN', 'ROOT'],
      ['ORANGE', 'MELON', 'PEAR', 'PLUM', 'GRAPE', 'APPLE'],
      ['FOREST', 'RIVER', 'STONE', 'CLOUD', 'BIRD', 'MOSS'],
    ][random(3)];
    words = List.of(p);
    aux = List.generate(size, (_) => 65 + random(26));
    meta = List.filled(words.length, 0);
    for (var r = 0; r < rows; r++) {
      final w = words[r];
      final start = random(cols - w.length + 1);
      final reverse = random(2) == 1;
      for (var j = 0; j < w.length; j++) {
        aux[r * cols + start + j] = w.codeUnitAt(
          reverse ? w.length - 1 - j : j,
        );
      }
    }
  }
  bool get trace => info.id == 'word_connect';
  @override
  String label(int i) => String.fromCharCode(aux[i]);
  @override
  int tone(int i) => path.contains(i)
      ? 4
      : b[i] > 0
      ? 2
      : 0;
  @override
  String get objective => '${meta.where((v) => v > 0).length}/${words.length}';
  @override
  String get detail => [
    for (var i = 0; i < words.length; i++)
      '${meta[i] > 0 ? '✓' : ''}${words[i]}',
  ].join('  ');
  @override
  List<GameButton> get buttons =>
      trace ? [const GameButton('✓', 1), const GameButton('×', 0)] : [];
  @override
  void action(int code) {
    if (ended) return;
    if (code == 0) {
      path.clear();
      return;
    }
    if (path.isNotEmpty) _submit(List.of(path));
    path.clear();
  }

  void _submit(List<int> a) {
    final word = String.fromCharCodes(a.map((i) => aux[i]));
    final index = words.indexOf(word);
    final j = index >= 0
        ? index
        : words.indexOf(String.fromCharCodes(a.reversed.map((i) => aux[i])));
    if (j < 0 || meta[j] > 0) return;
    remember();
    meta[j] = 1;
    for (final i in a) {
      b[i] = 1;
    }
    moves++;
    score += word.length * 10;
    if (meta.every((v) => v > 0)) win();
  }

  @override
  void tap(int i) {
    if (ended) return;
    if (trace) {
      if (path.isEmpty ||
          (neighbors(path.last).contains(i) && !path.contains(i))) {
        path.add(i);
      } else {
        path = [i];
      }
      return;
    }
    if (selected < 0) {
      selected = i;
      return;
    }
    final a = selected;
    selected = -1;
    final dr = i ~/ cols - a ~/ cols, dc = i % cols - a % cols;
    if (dr != 0 && dc != 0 && dr.abs() != dc.abs()) return;
    final n = math.max(dr.abs(), dc.abs());
    _submit([
      for (var k = 0; k <= n; k++)
        (a ~/ cols + k * dr.sign) * cols + a % cols + k * dc.sign,
    ]);
  }
}

class NumberFillPuzzle extends Puzzle {
  NumberFillPuzzle(GameInfo info, int seed)
    : super(
        info,
        seed,
        info.id == 'cross_sums' ? 4 : 5,
        info.id == 'cross_sums' ? 4 : 5,
      ) {
    if (cross) {
      final n = List.generate(9, (i) => i + 1);
      shuffle(n);
      aux = List.generate(size, (i) => n[(i ~/ cols + i % cols * 2) % 9]);
      for (var i = 0; i < size; i++) {
        if (random(3) == 0) b[i] = aux[i];
      }
    } else {
      aux = List.generate(
        size,
        (i) =>
            i ~/ cols * cols +
            (i ~/ cols % 2 == 0 ? i % cols : cols - 1 - i % cols) +
            1,
      );
      if (random(2) == 1) aux = aux.reversed.toList();
      for (var i = 0; i < size; i++) {
        if (aux[i] == 1 || aux[i] == size || random(4) == 0) b[i] = aux[i];
      }
    }
    meta = List.of(b);
  }
  bool get cross => info.id == 'cross_sums';
  @override
  bool get numbered => true;
  int get maxNumber => cross ? 9 : size;
  @override
  List<String> get rowClues => cross
      ? List.generate(
          rows,
          (r) =>
              '${aux.sublist(r * cols, (r + 1) * cols).reduce((a, b) => a + b)}',
        )
      : [];
  @override
  List<String> get colClues => cross
      ? List.generate(
          cols,
          (c) =>
              '${List.generate(rows, (r) => aux[r * cols + c]).reduce((a, b) => a + b)}',
        )
      : [];
  @override
  List<GameButton> get buttons =>
      cross ? [] : [for (var i = 10; i <= size; i++) GameButton('$i', i)];
  @override
  int tone(int i) => meta[i] > 0 ? 7 : super.tone(i);
  @override
  void tap(int i) {
    if (!ended) selected = i;
  }

  @override
  void action(int code) {
    if (ended ||
        selected < 0 ||
        meta[selected] > 0 ||
        code < 0 ||
        code > maxNumber) {
      return;
    }
    remember();
    b[selected] = code;
    moves++;
    _check();
  }

  void _check() {
    if (b.contains(0)) return;
    if (cross) {
      for (var r = 0; r < rows; r++) {
        final a = b.sublist(r * cols, (r + 1) * cols);
        if (a.toSet().length != cols ||
            a.reduce((a, b) => a + b).toString() != rowClues[r]) {
          return;
        }
      }
      for (var c = 0; c < cols; c++) {
        final a = List.generate(rows, (r) => b[r * cols + c]);
        if (a.toSet().length != rows ||
            a.reduce((a, b) => a + b).toString() != colClues[c]) {
          return;
        }
      }
    } else {
      if (b.toSet().length != size) return;
      for (var n = 1; n < size; n++) {
        if (!neighbors(b.indexOf(n)).contains(b.indexOf(n + 1))) return;
      }
    }
    score = size * 10;
    win();
  }

  @override
  bool hint() {
    final i = List.generate(
      size,
      (i) => i,
    ).firstWhere((i) => b[i] != aux[i], orElse: () => -1);
    if (i < 0) return false;
    selected = i;
    action(aux[i]);
    return true;
  }
}

class LightsPuzzle extends Puzzle {
  LightsPuzzle(GameInfo info, int seed, {int difficulty = 1}) : super(info, seed, difficulty == 0 ? 4 : difficulty >= 2 ? 6 : 5, difficulty == 0 ? 4 : difficulty >= 2 ? 6 : 5) {
    for (var i = 0; i < (difficulty == 0 ? 5 : difficulty >= 2 ? 20 : 12); i++) {
      _toggle(random(size));
    }
    if (b.every((v) => v == 0)) _toggle(0);
  }
  void _toggle(int i) {
    for (final j in [i, ...neighbors(i)]) {
      b[j] ^= 1;
    }
  }

  @override
  String label(int i) => b[i] == 1 ? '✦' : '·';
  @override
  int tone(int i) => b[i] == 1 ? 4 : 0;
  @override
  void tap(int i) {
    if (ended) return;
    remember();
    _toggle(i);
    moves++;
    if (b.every((v) => v == 0)) {
      score = 250;
      win();
    }
  }
}

class BridgesPuzzle extends Puzzle {
  BridgesPuzzle(GameInfo info, int seed) : super(info, seed, 5, 5) {
    aux = [0, 2, 4, 10, 12, 14, 20, 22, 24];
    for (var i = 0; i < aux.length; i++) {
      for (var j = i + 1; j < aux.length; j++) {
        if ((aux[i] ~/ cols == aux[j] ~/ cols ||
                aux[i] % cols == aux[j] % cols) &&
            (aux[i] - aux[j]).abs() <= cols * 2 &&
            ((aux[i] - aux[j]).abs() == 2 || (aux[i] - aux[j]).abs() == 10)) {
          final n = 1 + random(2);
          path.addAll([aux[i], aux[j], 0]);
          b[aux[i]] += n;
          b[aux[j]] += n;
        }
      }
    }
  }
  @override
  String label(int i) {
    if (aux.contains(i)) {
      var used = 0;
      for (var k = 0; k < path.length; k += 3) {
        if (path[k] == i || path[k + 1] == i) used += path[k + 2];
      }
      return '$used/${b[i]}';
    }
    for (var k = 0; k < path.length; k += 3) {
      if (path[k + 2] == 0) continue;
      final a = path[k], c = path[k + 1];
      if (a ~/ cols == c ~/ cols && i ~/ cols == a ~/ cols && i > a && i < c) {
        return path[k + 2] == 1 ? '─' : '═';
      }
      if (a % cols == c % cols && i % cols == a % cols && i > a && i < c) {
        return path[k + 2] == 1 ? '│' : '║';
      }
    }
    return '';
  }

  @override
  void tap(int i) {
    if (ended || !aux.contains(i)) return;
    if (selected < 0) {
      selected = i;
      return;
    }
    final a = math.min(selected, i), c = math.max(selected, i);
    selected = -1;
    for (var k = 0; k < path.length; k += 3) {
      if (path[k] == a && path[k + 1] == c) {
        remember();
        path[k + 2] = (path[k + 2] + 1) % 3;
        moves++;
        break;
      }
    }
    final degrees = {for (final j in aux) j: 0};
    final seen = {aux.first};
    var changed = true;
    for (var k = 0; k < path.length; k += 3) {
      degrees[path[k]] = degrees[path[k]]! + path[k + 2];
      degrees[path[k + 1]] = degrees[path[k + 1]]! + path[k + 2];
    }
    while (changed) {
      changed = false;
      for (var k = 0; k < path.length; k += 3) {
        if (path[k + 2] == 0) continue;
        if (seen.contains(path[k]) && seen.add(path[k + 1])) changed = true;
        if (seen.contains(path[k + 1]) && seen.add(path[k])) changed = true;
      }
    }
    if (seen.length == aux.length && aux.every((j) => degrees[j] == b[j])) {
      score = 300;
      win();
    }
  }
}

class EscapePuzzle extends Puzzle {
  EscapePuzzle(GameInfo info, int seed) : super(info, seed, 6, 6) {
    b = [
      0,
      0,
      2,
      0,
      0,
      0,
      0,
      0,
      2,
      3,
      3,
      0,
      1,
      1,
      2,
      0,
      0,
      0,
      0,
      0,
      0,
      4,
      0,
      0,
      5,
      5,
      0,
      4,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
    ];
    selected = 1;
  }
  @override
  bool get directions => true;
  @override
  bool highlighted(int i) => b[i] == selected && selected > 0;
  @override
  void tap(int i) {
    if (!ended && b[i] > 0) selected = b[i];
  }

  @override
  String label(int i) => b[i] == 1
      ? '◆'
      : b[i] > 0
      ? '■'
      : i == 17
      ? '→'
      : '';
  @override
  void move(int d) {
    if (ended || selected <= 0) return;
    final ids = [
      for (var i = 0; i < size; i++)
        if (b[i] == selected) i,
    ];
    if (ids.isEmpty) return;
    final horizontal = ids[0] ~/ cols == ids[1] ~/ cols;
    if (horizontal != (d % 2 == 1)) return;
    if (selected == 1 && d == 1 && ids.last % cols == cols - 1) {
      score = 300;
      win();
      return;
    }
    final next = ids.map((i) => step(i, d)).toList();
    if (next.any((j) => j < 0 || (b[j] != 0 && b[j] != selected))) return;
    remember();
    for (final i in ids) {
      b[i] = 0;
    }
    for (final j in next) {
      b[j] = selected;
    }
    moves++;
  }
}

class MirrorPuzzle extends Puzzle {
  MirrorPuzzle(GameInfo info, int seed) : super(info, seed, 6, 6) {
    // Source (1,0) -> (1,2) -> (4,2) -> (4,4) -> target (0,4).
    aux = [6, 4];
    meta = [8, 26, 28];
    b[8] = 2;
    b[26] = 2;
    b[28] = 1;
    for (final i in meta) {
      if (random(2) == 1) b[i] = 3 - b[i];
    }
    _beam();
    if (path.contains(aux[1])) {
      b[8] = 3 - b[8];
      _beam();
    }
  }
  void _beam() {
    path = [aux[0]];
    var p = aux[0], d = 1;
    final seen = <(int, int)>{};
    while (seen.add((p, d))) {
      p = step(p, d);
      if (p < 0) break;
      path.add(p);
      if (p == aux[1]) break;
      if (b[p] == 1) d = const [1, 0, 3, 2][d];
      if (b[p] == 2) d = const [3, 2, 1, 0][d];
    }
  }

  @override
  String label(int i) => i == aux[0]
      ? '☀'
      : i == aux[1]
      ? '◎'
      : b[i] == 1
      ? '╱'
      : b[i] == 2
      ? '╲'
      : path.contains(i)
      ? '·'
      : '';
  @override
  int tone(int i) => path.contains(i) ? 4 : 0;
  @override
  void tap(int i) {
    if (ended || !meta.contains(i)) return;
    remember();
    b[i] = 3 - b[i];
    moves++;
    _beam();
    if (path.contains(aux[1])) {
      score = 150;
      win();
    }
  }
}
