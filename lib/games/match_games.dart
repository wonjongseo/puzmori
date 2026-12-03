part of 'engine.dart';

class MatchPuzzle extends Puzzle {
  MatchPuzzle(GameInfo info, int seed, {this.difficulty = 1})
    : super(info, seed, 8, 8) {
    _refresh();
  }
  // Transient render hint: matched cells in the most recent legal swap.
  final lastCleared = <int>{};
  bool get dice => info.id == 'dice_merge';
  final int difficulty;
  bool get endless => !dice && difficulty == 3;
  int get stage => !dice && difficulty >= 4 ? (difficulty - 3).clamp(1, 10).toInt() : 0;
  int get moveLimit => dice ? 30 : difficulty == 0 ? 35 : difficulty == 2 ? 25 : 30;
  int get target => dice ? 900 : stage > 0 ? 1000 + stage * 200 : difficulty == 0 ? 800 : difficulty == 2 ? 1800 : 1200;
  int _color(int value) => dice ? value : value % 10;
  bool _special(int value) => !dice && value >= 10;

  @override
  List<GameButton> get buttons => endless ? const [GameButton('■', -99)] : const [];
  @override
  void action(int code) {
    if (!ended && endless && code == -99 && moves > 0) {
      if (score >= target) {
        win();
      } else {
        status = 3;
      }
    }
  }
  @override
  int tone(int i) => dice ? super.tone(i) : _color(b[i]);
  @override
  String get objective => endless ? '$score / ∞' : '$score / $target';
  @override
  String get detail => endless ? '∞' : '${math.max(0, moveLimit - moves)} ↔';
  @override
  String label(int i) =>
      dice ? (b[i] == 0 ? '' : '${b[i]}') : '${b[i] >= 20 ? '✹' : _special(b[i]) ? '✦' : ''}${colorSymbol(_color(b[i]))}';
  Set<int> matches() {
    final out = <int>{};
    for (var i = 0; i < size; i++) {
      if (b[i] == 0) continue;
      for (final d in [1, 2]) {
        final a = step(i, d);
        final c = a < 0 ? -1 : step(a, d);
        if (c >= 0 && _color(b[a]) == _color(b[i]) && _color(b[c]) == _color(b[i])) out.addAll([i, a, c]);
      }
    }
    return out;
  }

  int _lineLength(int i, int forward, int backward, int value) {
    var length = 1;
    for (final d in [forward, backward]) {
      var at = step(i, d);
      while (at >= 0 && _color(b[at]) == value) {
        length++;
        at = step(at, d);
      }
    }
    return length;
  }

  void _swap(int a, int c) {
    final v = b[a];
    b[a] = b[c];
    b[c] = v;
  }

  (int, int)? legalSwap() {
    for (var i = 0; i < size; i++) {
      for (final j in neighbors(i).where((j) => j > i && (b[j] != b[i] || _special(b[i]) && _special(b[j])))) {
        _swap(i, j);
        final ok = (_special(b[i]) && _special(b[j])) || matches().isNotEmpty;
        _swap(i, j);
        if (ok) return (i, j);
      }
    }
    return null;
  }

  void _refresh() {
    do {
      for (var i = 0; i < size; i++) {
        do {
          b[i] = 1 + random(5);
        } while ((i % cols >= 2 && b[i] == b[i - 1] && b[i] == b[i - 2]) ||
            (i >= cols * 2 && b[i] == b[i - cols] && b[i] == b[i - cols * 2]));
      }
    } while (legalSwap() == null);
  }

  @override
  void tap(int i) {
    lastCleared.clear();
    if (ended) return;
    if (selected < 0 || !neighbors(selected).contains(i)) {
      selected = i;
      return;
    }
    final a = selected;
    selected = -1;
    final combination = _special(b[a]) && _special(b[i]);
    if (b[a] == b[i] && !combination) return;
    remember();
    _swap(a, i);
    var m = matches();
    if (combination) m.addAll([a, i]);
    if (m.isEmpty) {
      _swap(a, i);
      _history.removeLast();
      return;
    }
    moves++;
    var combo = 1;
    while (m.isNotEmpty && combo <= 50) {
      lastCleared.addAll(m);
      score += m.length * combo * 10;
      if (dice) {
        final values = {for (final j in m) j: b[j]};
        final remaining = Set<int>.of(m);
        while (remaining.isNotEmpty) {
          final first = remaining.first;
          final group = <int>[first];
          remaining.remove(first);
          for (var g = 0; g < group.length; g++) {
            for (final j in neighbors(group[g])) {
              if (remaining.contains(j) && values[j] == values[first]) {
                group.add(j);
                remaining.remove(j);
              }
            }
          }
          for (final j in group) {
            b[j] = 0;
          }
          b[group.contains(i) ? i : group.last] = math.min(
            9,
            values[first]! + 1,
          );
        }
      } else {
        // Four or more connected matching tiles create a star at the
        // swapped destination. Matching an existing star clears its row
        // and column, including any stars reached by the blast.
        int? created;
        var createdType = 10;
        if (combo == 1 && !combination) {
          for (final at in [i, a]) {
            if (!m.contains(at) || _special(b[at])) continue;
            final value = _color(b[at]);
            final horizontal = _lineLength(at, 1, 3, value);
            final vertical = _lineLength(at, 0, 2, value);
            if (horizontal >= 4 || vertical >= 4) {
              created = at;
              createdType = horizontal >= 5 || vertical >= 5 ? 20 : 10;
              break;
            }
          }
        }
        final cleared = Set<int>.of(m);
        final pending = m.where((j) => _special(b[j])).toList();
        final exploded = <int>{};
        while (pending.isNotEmpty) {
          final at = pending.removeLast();
          if (!exploded.add(at)) continue;
          for (var j = 0; j < size; j++) {
            final rowDistance = (j ~/ cols - at ~/ cols).abs();
            final colDistance = (j % cols - at % cols).abs();
            final blast = b[at] >= 20 ? rowDistance <= 1 && colDistance <= 1 : rowDistance == 0 || colDistance == 0;
            if (blast) {
              if (cleared.add(j) && _special(b[j])) pending.add(j);
            }
          }
        }
        if (exploded.isNotEmpty) created = null;
        final starColor = created == null ? 0 : _color(b[created]);
        score += (cleared.length - m.length) * combo * 10;
        lastCleared.addAll(cleared);
        for (final j in cleared) {
          b[j] = 0;
        }
        if (created != null) {
          b[created] = starColor + createdType;
          lastCleared.remove(created);
        }
      }
      for (var c = 0; c < cols; c++) {
        var w = rows - 1;
        for (var r = rows - 1; r >= 0; r--) {
          if (b[r * cols + c] != 0) {
            b[w * cols + c] = b[r * cols + c];
            w--;
          }
        }
        while (w >= 0) {
          b[w * cols + c] = 1 + random(5);
          w--;
        }
      }
      combo++;
      m = matches();
    }
    if (!endless && score >= target) {
      win();
    } else if (!endless && moves >= moveLimit) {
      lose();
    } else if (matches().isNotEmpty || legalSwap() == null) {
      _refresh();
    }
  }

  @override
  bool hint() {
    final p = legalSwap();
    if (p == null) return false;
    selected = p.$1;
    return true;
  }
}

/// Presentation-only record of a tile's actual path; never persisted.
typedef NumberMotion = ({int from, int to, int value});

class NumberMerge extends Puzzle {
  NumberMerge(GameInfo info, int seed) : super(info, seed, 4, 4) {
    _spawn();
    _spawn();
  }
  List<NumberMotion> lastMotion = const [];
  int motionRevision = 0, motionMove = -1;
  int? lastSpawned;
  @override
  bool get directions => true;
  @override
  String get objective => '2048';
  static int numberTone(int value) =>
      value == 0 ? 0 : (value.bitLength - 1) % 8 + 1;
  @override
  int tone(int i) => numberTone(b[i]);
  int? _spawn() {
    final empty = [
      for (var i = 0; i < size; i++)
        if (b[i] == 0) i,
    ];
    if (empty.isEmpty) return null;
    final index = empty[random(empty.length)];
    b[index] = random(10) == 0 ? 4 : 2;
    return index;
  }

  @override
  void move(int d) {
    if (ended || d < 0 || d > 3) return;
    remember();
    final old = List<int>.of(b);
    final motion = <NumberMotion>[];
    for (var l = 0; l < 4; l++) {
      final ids = [
        for (var k = 0; k < 4; k++)
          switch (d) {
            0 => k * 4 + l,
            1 => l * 4 + 3 - k,
            2 => (3 - k) * 4 + l,
            _ => l * 4 + k,
          },
      ];
      final source = ids.where((i) => old[i] != 0).toList();
      final result = <int>[];
      for (var j = 0; j < source.length; j++) {
        final from = source[j], to = ids[result.length], value = old[from];
        motion.add((from: from, to: to, value: value));
        if (j + 1 < source.length && value == old[source[j + 1]]) {
          motion.add((from: source[j + 1], to: to, value: value));
          result.add(value * 2);
          score += value * 2;
          j++;
        } else {
          result.add(value);
        }
      }
      for (var j = 0; j < 4; j++) {
        b[ids[j]] = j < result.length ? result[j] : 0;
      }
    }
    if (List.generate(size, (i) => old[i] == b[i]).every((x) => x)) {
      _history.removeLast();
      return;
    }
    moves++;
    lastMotion = List.unmodifiable(motion);
    motionMove = moves;
    motionRevision++;
    lastSpawned = _spawn();
    if (b.contains(2048)) {
      win();
    } else if (!b.contains(0) &&
        !List.generate(
          size,
          (i) => neighbors(i).any((j) => b[i] == b[j]),
        ).any((x) => x)) {
      lose();
    }
  }
}

const pieces = <List<(int, int)>>[
  [(0, 0)],
  [(0, 0), (0, 1)],
  [(0, 0), (1, 0)],
  [(0, 0), (0, 1), (0, 2)],
  [(0, 0), (1, 0), (2, 0)],
  [(0, 0), (0, 1), (1, 0), (1, 1)],
  [(0, 0), (1, 0), (1, 1)],
  [(0, 0), (0, 1), (1, 1)],
  [(0, 0), (0, 1), (0, 2), (1, 1)],
  [(0, 0), (1, 0), (1, 1), (2, 1)],
  [(0, 0), (0, 1), (1, 1), (1, 2)],
];

class BlocksPuzzle extends Puzzle {
  BlocksPuzzle(GameInfo info, int seed)
    : super(
        info,
        seed,
        info.id == 'block' ? 8 : 6,
        info.id == 'block' ? 8 : 6,
      ) {
    if (isClassic) {
      aux = List.generate(3, (_) => random(pieces.length));
    } else {
      // Construct a partition from tilable 2×3 rectangles; each group contains an L and its complement.
      aux = List.generate(12, (i) => i % 2 == 0 ? 6 : 7);
      if (info.id == 'polygon_fill') aux = List.generate(9, (_) => 5);
    }
    selected = 0;
  }
  bool get isClassic => info.id == 'block';
  @override
  String get objective =>
      isClassic ? '1000' : '${aux.where((v) => v < 0).length} / ${aux.length}';
  List<(int, int)> _shape(int p) {
    var a = pieces[p].toList();
    for (var j = 0; j < (meta.isEmpty ? 0 : meta[0]); j++) {
      final maxR = a.map((e) => e.$1).reduce(math.max);
      a = a.map((e) => (e.$2, maxR - e.$1)).toList();
    }
    return a;
  }

  @override
  List<GameButton> get buttons => [
    for (var i = 0; i < aux.length; i++)
      if (aux[i] >= 0)
        GameButton(
          '${selected == i ? '✓ ' : ''}${i + 1}: ${pieces[aux[i]].length}▦',
          i,
        ),
    const GameButton('↻', -1),
  ];
  @override
  String get detail {
    if (selected < 0 || selected >= aux.length || aux[selected] < 0) return '';
    final a = _shape(aux[selected]);
    final h = a.map((v) => v.$1).reduce(math.max) + 1,
        w = a.map((v) => v.$2).reduce(math.max) + 1;
    return List.generate(
      h,
      (r) => List.generate(w, (c) => a.contains((r, c)) ? '■' : '·').join(),
    ).join(' / ');
  }

  @override
  void action(int code) {
    if (ended) return;
    if (code == -1) {
      meta = [((meta.isEmpty ? 0 : meta[0]) + 1) % 4];
    } else if (code >= 0 && code < aux.length && aux[code] >= 0) {
      selected = code;
      meta = [0];
    }
  }

  bool _fits(int start, List<(int, int)> a) => a.every((e) {
    final r = start ~/ cols + e.$1, c = start % cols + e.$2;
    return r < rows && c < cols && b[r * cols + c] == 0;
  });
  @override
  void tap(int i) {
    if (ended || selected < 0 || selected >= aux.length || aux[selected] < 0) {
      return;
    }
    final s = _shape(aux[selected]);
    if (!_fits(i, s)) return;
    remember();
    for (final e in s) {
      b[(i ~/ cols + e.$1) * cols + i % cols + e.$2] = aux[selected] % 8 + 1;
    }
    score += s.length * 5;
    moves++;
    if (isClassic) {
      final clear = <int>{};
      for (var r = 0; r < rows; r++) {
        if (List.generate(cols, (c) => b[r * cols + c]).every((v) => v > 0)) {
          clear.addAll(List.generate(cols, (c) => r * cols + c));
        }
      }
      for (var c = 0; c < cols; c++) {
        if (List.generate(rows, (r) => b[r * cols + c]).every((v) => v > 0)) {
          clear.addAll(List.generate(rows, (r) => r * cols + c));
        }
      }
      score += clear.length * 10;
      for (final j in clear) {
        b[j] = 0;
      }
      aux[selected] = random(pieces.length);
      meta = [0];
      if (score >= 1000) {
        win();
        return;
      }
    } else {
      aux[selected] = -1;
      selected = aux.indexWhere((v) => v >= 0);
      meta = [0];
      if (b.every((v) => v > 0)) {
        win();
        return;
      }
    }
    var legal = false;
    final saved = List<int>.of(meta);
    for (final p in aux.where((p) => p >= 0)) {
      for (var rot = 0; rot < 4; rot++) {
        meta = [rot];
        if (List.generate(size, (i) => _fits(i, _shape(p))).any((v) => v)) {
          legal = true;
        }
      }
    }
    meta = saved;
    if (!legal) lose();
  }

  @override
  String label(int i) => b[i] == 0 ? '' : '■';
}

class SortPuzzle extends Puzzle {
  SortPuzzle(GameInfo info, int seed, {int difficulty = 1}) : super(info, seed, 4, difficulty == 0 ? 5 : difficulty >= 2 ? 8 : 6) {
    // Generate only from known-solvable states: reverse transfers preserve a legal inverse.
    for (var c = 0; c < cols - 2; c++) {
      for (var r = 0; r < 4; r++) {
        b[r * cols + c] = c + 1;
      }
    }
    for (var k = 0; k < (cols - 2) * 45; k++) {
      final candidates = <(int, int)>[];
      for (var from = 0; from < cols; from++) {
        final f = _stack(from);
        if (f.isEmpty) continue;
        final top = f.last;
        if (f.length > 1 && f[f.length - 2] != top) continue;
        for (var to = 0; to < cols; to++) {
          if (from == to) continue;
          final t = _stack(to);
          if (t.length == rows) continue;
          if (t.isEmpty || t.last != top || random(4) == 0) {
            candidates.add((from, to));
          }
        }
      }
      if (candidates.isEmpty) break;
      final p = candidates[random(candidates.length)];
      _transfer(p.$1, p.$2, 1);
    }
    if (_solved() || solution() == null) {
      // A deterministic, proven fallback: full tubes, two empty;
      // swap the top colors of two tubes by using an empty buffer.
      b = List.filled(size, 0);
      for (var c = 0; c < cols - 2; c++) {
        for (var r = 0; r < rows; r++) {
          b[r * cols + c] = c + 1;
        }
      }
      b[0] = 2;
      b[1] = 1;
    }
  }

  /// Bounded, symmetry-reduced search. Every seeded board is checked using
  /// exactly the same legal transfer and maximal-pour rules as user input.
  List<(int, int)>? solution({int maxNodes = 30000}) {
    final seen = <String>{};
    final board = List.generate(cols, _stack);
    final route = <(int, int)>[];
    bool solve(int depth) {
      if (board.every(
        (a) => a.isEmpty || (a.length == rows && a.every((v) => v == a.first)),
      )) {
        return true;
      }
      if (depth >= 120 || seen.length >= maxNodes) return false;
      final key = board.map((a) => a.join()).toList()..sort();
      if (!seen.add(key.join('|'))) return false;
      final options = <(int, int, int, int)>[];
      for (var from = 0; from < cols; from++) {
        final f = board[from];
        if (f.isEmpty || (f.length == rows && f.every((v) => v == f.first))) {
          continue;
        }
        var usedEmpty = false;
        for (var to = 0; to < cols; to++) {
          if (from == to) continue;
          final t = board[to];
          if (t.length == rows || (t.isNotEmpty && t.last != f.last)) continue;
          if (t.isEmpty) {
            if (usedEmpty || f.every((v) => v == f.first)) continue;
            usedEmpty = true;
          }
          var n = 1;
          if (info.id == 'water_sort') {
            while (n < f.length &&
                f[f.length - 1 - n] == f.last &&
                n + t.length < rows) {
              n++;
            }
          }
          options.add((from, to, n, t.isEmpty ? 0 : 1));
        }
      }
      options.sort((a, b) => b.$4.compareTo(a.$4));
      for (final (from, to, n, _) in options) {
        final f = board[from], t = board[to];
        for (var i = 0; i < n; i++) {
          t.add(f.removeLast());
        }
        route.add((from, to));
        if (solve(depth + 1)) return true;
        route.removeLast();
        for (var i = 0; i < n; i++) {
          f.add(t.removeLast());
        }
      }
      return false;
    }

    return solve(0) ? route : null;
  }

  @override
  bool hint() {
    final path = solution();
    if (path == null || path.isEmpty) return false;
    selected = path.first.$1;
    tap(path.first.$2);
    return true;
  }

  List<int> _stack(int c) => [
    for (var r = rows - 1; r >= 0; r--)
      if (b[r * cols + c] > 0) b[r * cols + c],
  ];
  void _transfer(int from, int to, int n) {
    final f = _stack(from), t = _stack(to);
    for (var j = 0; j < n; j++) {
      t.add(f.removeLast());
    }
    for (var r = 0; r < rows; r++) {
      b[(rows - 1 - r) * cols + from] = r < f.length ? f[r] : 0;
      b[(rows - 1 - r) * cols + to] = r < t.length ? t[r] : 0;
    }
  }

  bool _solved() => List.generate(cols, _stack).every(
    (a) => a.isEmpty || (a.length == rows && a.every((v) => v == a.first)),
  );
  @override
  String get objective =>
      '${List.generate(cols, _stack).where((a) => a.length == rows && a.every((v) => v == a.first)).length} / ${cols - 2}';
  @override
  String label(int i) => b[i] == 0
      ? ''
      : switch (info.id) {
          'ring_sort' => '◎',
          'nuts_bolts' => '⬡',
          'ball_sort' => '●',
          _ => colorSymbol(b[i]),
        };
  @override
  bool highlighted(int i) => selected == i % cols;
  @override
  void tap(int i) {
    if (ended) return;
    final c = i % cols;
    if (selected < 0) {
      if (_stack(c).isNotEmpty) selected = c;
      return;
    }
    if (selected == c) {
      selected = -1;
      return;
    }
    final f = _stack(selected), t = _stack(c);
    if (f.isEmpty || t.length == rows || (t.isNotEmpty && t.last != f.last)) {
      selected = t.isEmpty ? -1 : c;
      return;
    }
    var n = 1;
    if (info.id == 'water_sort') {
      while (n < f.length &&
          f[f.length - 1 - n] == f.last &&
          n + t.length < rows) {
        n++;
      }
    }
    remember();
    _transfer(selected, c, n);
    selected = -1;
    moves++;
    score += n * 5;
    if (_solved()) win();
  }
}

/// Deterministic circle collision simulation: coordinates are integer subpixels
/// on a 1000 x 1400 playfield. Every body is [level, x, y, vx, vy].
class FruitPuzzle extends Puzzle {
  FruitPuzzle(GameInfo info, int seed) : super(info, seed, 8, 6) {
    meta = [1 + random(3), 0, 0];
  }
  static const fieldWidth = 1000, fieldHeight = 1400;
  static int radius(int kind) => 40 + kind * 13;
  @override
  String get objective => '🍉';
  @override
  String get detail => '↓ ${fruit[meta[0]]}';
  @override
  String label(int i) => '';
  @override
  void tap(int i) => drop((i % cols + .5) / cols);
  void drop(double fraction) {
    if (ended || meta[1] > 0) return;
    final kind = meta[0],
        r = radius(kind),
        x = (fraction * fieldWidth).round().clamp(r, fieldWidth - r).toInt();
    aux.addAll([kind, x, 80, 0, 0]);
    meta[0] = 1 + random(3);
    meta[1] = 20;
    moves++;
  }

  @override
  void tick() {
    if (ended) return;
    if (meta[1] > 0) meta[1]--;
    for (var i = 0; i < aux.length; i += 5) {
      final r = radius(aux[i]);
      aux[i + 4] = math.min(26, aux[i + 4] + 2);
      aux[i + 1] += aux[i + 3];
      aux[i + 2] += aux[i + 4];
      if (aux[i + 1] < r) {
        aux[i + 1] = r;
        aux[i + 3] = -(aux[i + 3] ~/ 3);
      }
      if (aux[i + 1] > fieldWidth - r) {
        aux[i + 1] = fieldWidth - r;
        aux[i + 3] = -(aux[i + 3] ~/ 3);
      }
      if (aux[i + 2] > fieldHeight - r) {
        aux[i + 2] = fieldHeight - r;
        aux[i + 4] = 0;
        aux[i + 3] = (aux[i + 3] * .85).round();
      }
    }
    // Resolve overlaps over several passes; merge equal stationary/touching bodies once per pass.
    for (var pass = 0; pass < 4; pass++) {
      var merged = false;
      for (var i = 0; i < aux.length; i += 5) {
        for (var j = i + 5; j < aux.length; j += 5) {
          final ra = radius(aux[i]), rb = radius(aux[j]);
          final dx = (aux[j + 1] - aux[i + 1]).toDouble(),
              dy = (aux[j + 2] - aux[i + 2]).toDouble();
          final distance = math.sqrt(dx * dx + dy * dy);
          if (distance >= ra + rb) continue;
          if (aux[i] == aux[j]) {
            final kind = aux[i] + 1,
                x = (aux[i + 1] + aux[j + 1]) ~/ 2,
                y = (aux[i + 2] + aux[j + 2]) ~/ 2;
            aux.removeRange(j, j + 5);
            aux.replaceRange(i, i + 5, [kind, x, y, 0, 0]);
            score += kind * 20;
            merged = true;
            if (kind >= fruit.length - 1) {
              win();
              return;
            }
            break;
          }
          final nx = distance < .1 ? 1.0 : dx / distance,
              ny = distance < .1 ? 0.0 : dy / distance;
          final overlap = (ra + rb - distance) / 2 + 0.5;
          aux[i + 1] -= (nx * overlap).round();
          aux[i + 2] -= (ny * overlap).round();
          aux[j + 1] += (nx * overlap).round();
          aux[j + 2] += (ny * overlap).round();
          final relative =
              (aux[j + 3] - aux[i + 3]) * nx + (aux[j + 4] - aux[i + 4]) * ny;
          if (relative < 0) {
            final k = -relative * .55;
            aux[i + 3] -= (k * nx).round();
            aux[i + 4] -= (k * ny).round();
            aux[j + 3] += (k * nx).round();
            aux[j + 4] += (k * ny).round();
          }
        }
        if (merged) break;
      }
      for (var i = 0; i < aux.length; i += 5) {
        final r = radius(aux[i]);
        aux[i + 1] = aux[i + 1].clamp(r, fieldWidth - r).toInt();
        aux[i + 2] = aux[i + 2].clamp(r, fieldHeight - r).toInt();
      }
    }
    final high = [
      for (var i = 0; i < aux.length; i += 5)
        if (aux[i + 2] - radius(aux[i]) < 160 && aux[i + 4].abs() < 5) i,
    ];
    meta[2] = high.isEmpty ? 0 : meta[2] + 1;
    if (meta[2] > 100 || aux.length > 240) lose();
  }
}

class TrioPuzzle extends Puzzle {
  TrioPuzzle(GameInfo info, int seed) : super(info, seed, 6, 6) {
    b = List.generate(size, (i) => i ~/ 3 % 6 + 1);
    shuffle(b);
  }
  @override
  String label(int i) => colorSymbol(b[i]);
  @override
  String get detail => '▱ ${aux.map(colorSymbol).join(' ')}';
  @override
  String get objective => '${b.where((v) => v == 0).length}/$size';
  @override
  void tap(int i) {
    if (ended || b[i] == 0) return;
    remember();
    final v = b[i];
    aux.add(v);
    b[i] = 0;
    moves++;
    if (aux.where((x) => x == v).length == 3) {
      aux.removeWhere((x) => x == v);
      score += 30;
    }
    if (b.every((v) => v == 0)) {
      win();
    } else if (aux.length >= 7) {
      lose();
    }
  }
}

class PairPuzzle extends Puzzle {
  PairPuzzle(GameInfo info, int seed, {this.difficulty = 1}) : super(info, seed, 6, 6) {
    if (mahjong) {
      // Mirrored rows are removable from both edges, one pair at a time.
      for (var r = 0; r < rows; r++) {
        for (var c = 0; c < cols ~/ 2; c++) {
          final v = 1 + random(8);
          b[r * cols + c] = v;
          b[(r + 1) * cols - 1 - c] = v;
        }
      }
      if (difficulty >= 3) {
        aux = List.filled(size, 0);
        path = List.filled(size, 0);
        // A centered three-tier pyramid: four rows x six tiles, then
        // four rows x two tiles. Every tier has mirrored removable pairs.
        for (var r = 1; r < rows - 1; r++) {
          for (var c = 0; c < cols ~/ 2; c++) {
            final a = r * cols + c, z = (r + 1) * cols - 1 - c;
            final value = 1 + random(8);
            aux[a] = b[a]; aux[z] = b[z];
            b[a] = value; b[z] = value;
          }
          final a = r * cols + 2, z = a + 1;
          final value = 1 + random(8);
          path[a] = b[a]; path[z] = b[z];
          b[a] = value; b[z] = value;
        }
      } else if (layered) {
        aux = List<int>.of(b);
        for (var r = 0; r < rows; r++) {
          for (var c = 0; c < cols ~/ 2; c++) {
            final v = 1 + random(8);
            b[r * cols + c] = v;
            b[(r + 1) * cols - 1 - c] = v;
          }
        }
      }
    } else {
      for (var i = 0; i < size; i += 2) {
        final a = 1 + random(8);
        b[i] = a;
        b[i + 1] = 10 - a;
      }
    }
  }
  final int difficulty;
  bool get mahjong => info.id == 'mahjong';
  bool get layered => mahjong && difficulty >= 2;
  int height(int i) => b[i] == 0 ? 0 : 1 + (layered && aux.length == size && aux[i] > 0 ? 1 : 0) + (layered && path.length == size && path[i] > 0 ? 1 : 0);
  bool stacked(int i) => height(i) > 1;
  bool _neighborBlocked(int from, int neighbor) {
    if (!valid(neighbor) || b[neighbor] == 0) return false;
    return height(neighbor) >= height(from);
  }
  bool _free(int i) =>
      b[i] > 0 &&
      (!mahjong ||
          i % cols == 0 ||
          i % cols == cols - 1 ||
          !_neighborBlocked(i, i - 1) ||
          !_neighborBlocked(i, i + 1));
  bool _pair(int a, int c) =>
      a != c &&
      _free(a) &&
      _free(c) &&
      (mahjong ? b[a] == b[c] : neighbors(a).contains(c) && b[a] + b[c] == 10);
  @override
  String label(int i) => mahjong ? '${height(i) == 3 ? '³' : stacked(i) ? '²' : ''}${colorSymbol(b[i])}' : super.label(i);
  @override
  String get objective => '${score ~/ 10} / ${mahjong && difficulty >= 3 ? 34 : layered ? size : size ~/ 2}';
  @override
  void tap(int i) {
    if (ended || !_free(i)) return;
    if (selected < 0 || !_pair(selected, i)) {
      selected = i;
      return;
    }
    remember();
    for (final at in [selected, i]) {
      if (layered && path.length == size && path[at] > 0) {
        b[at] = path[at];
        path[at] = 0;
      } else if (stacked(at)) {
        b[at] = aux[at];
        aux[at] = 0;
      } else {
        b[at] = 0;
      }
    }
    selected = -1;
    score += 10;
    moves++;
    if (b.every((v) => v == 0)) {
      win();
    } else if (!List.generate(
      size,
      (a) => List.generate(size, (c) => _pair(a, c)).any((v) => v),
    ).any((v) => v)) {
      lose();
    }
  }

  @override
  bool hint() {
    for (var i = 0; i < size; i++) {
      for (var j = 0; j < size; j++) {
        if (_pair(i, j)) {
          selected = i;
          return true;
        }
      }
    }
    return false;
  }
}

class HexPuzzle extends Puzzle {
  HexPuzzle(GameInfo info, int seed) : super(info, seed, 6, 6) {
    b = List.generate(size, (_) => 1 + random(3));
  }
  @override
  bool get isHex => true;
  @override
  List<int> neighbors(int i) {
    final a = super.neighbors(i);
    final c = i % cols;
    for (final dr in [-1, 1]) {
      final r = i ~/ cols + dr;
      final x = c + (i ~/ cols % 2 == 0 ? -1 : 1);
      if (r >= 0 && r < rows && x >= 0 && x < cols) a.add(r * cols + x);
    }
    return a;
  }

  @override
  String get objective => '8';
  @override
  void tap(int i) {
    if (ended) return;
    if (selected < 0 ||
        !neighbors(selected).contains(i) ||
        b[selected] != b[i]) {
      selected = i;
      return;
    }
    remember();
    b[selected] = 1 + random(3);
    b[i]++;
    score += b[i] * 10;
    moves++;
    selected = -1;
    if (b[i] >= 8) {
      win();
    } else if (!List.generate(
      size,
      (j) => neighbors(j).any((k) => b[j] == b[k]),
    ).any((v) => v)) {
      lose();
    }
  }
}
