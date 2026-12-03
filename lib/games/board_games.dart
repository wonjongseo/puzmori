part of 'engine.dart';

class LinePuzzle extends Puzzle {
  LinePuzzle(GameInfo info, int seed)
    : super(
        info,
        seed,
        info.id == 'tic_tac_toe'
            ? 3
            : info.id == 'connect4'
            ? 6
            : 11,
        info.id == 'tic_tac_toe'
            ? 3
            : info.id == 'connect4'
            ? 7
            : 11,
      );
  int get target => info.id == 'tic_tac_toe'
      ? 3
      : info.id == 'connect4'
      ? 4
      : 5;
  @override
  String get objective => 'P$turn';
  @override
  String label(int i) => b[i] == 0
      ? ''
      : info.id == 'tic_tac_toe'
      ? (b[i] == 1 ? '×' : '○')
      : (b[i] == 1 ? '●' : '○');
  @override
  int tone(int i) => b[i] == 0
      ? 0
      : b[i] == 1
      ? 2
      : 5;
  @override
  void tap(int i) {
    if (ended) return;
    if (info.id == 'connect4') {
      final c = i % cols;
      i = -1;
      for (var r = rows - 1; r >= 0; r--) {
        if (b[r * cols + c] == 0) {
          i = r * cols + c;
          break;
        }
      }
      if (i < 0) return;
    }
    if (b[i] != 0) return;
    remember();
    b[i] = turn;
    moves++;
    for (final (dr, dc) in [(0, 1), (1, 0), (1, 1), (1, -1)]) {
      var n = 1;
      for (final sign in [-1, 1]) {
        var r = i ~/ cols + dr * sign, c = i % cols + dc * sign;
        while (r >= 0 &&
            r < rows &&
            c >= 0 &&
            c < cols &&
            b[r * cols + c] == turn) {
          n++;
          r += dr * sign;
          c += dc * sign;
        }
      }
      if (n >= target) {
        score = 100;
        win();
        return;
      }
    }
    if (!b.contains(0)) {
      status = 3;
      return;
    }
    turn = 3 - turn;
  }
}

class SolitairePuzzle extends Puzzle {
  SolitairePuzzle(GameInfo info, int seed, {this.difficulty = 1}) : super(info, seed, 5, 7) {
    final deck = [
      for (var s = 0; s < 4; s++)
        for (var n = 1; n <= 13; n++) s * 13 + n,
    ];
    // A 36-card rank walk from a standard 52-card deck provides a known
    // legal solution while the remaining 16 cards form the stock.
    final ranks = [
      for (var n = 1; n <= 13; n++) n,
      for (var n = 12; n >= 1; n--) n,
      for (var n = 2; n <= 13; n++) n,
      for (var n = 12; n >= 1; n--) n,
    ];
    final offset = random(ranks.length - size);
    final sequence = <int>[];
    for (final rank in ranks.skip(offset).take(size + 1)) {
      final possible = deck.where((card) => _rank(card) == rank).toList();
      final card = possible[random(possible.length)];
      deck.remove(card);
      sequence.add(card);
    }
    meta = [sequence.first];
    var k = 1;
    for (var r = rows - 1; r >= 0; r--) {
      final columns = List.generate(cols, (i) => i);
      shuffle(columns);
      for (final c in columns) {
        b[r * cols + c] = sequence[k++];
      }
    }
    shuffle(deck);
    aux = deck;
  }
  final int difficulty;
  bool get wrapsRanks => difficulty == 0;
  int _rank(int card) => (card - 1) % 13 + 1;
  String _card(int card) => card == 0
      ? ''
      : '${const ['', 'A', '2', '3', '4', '5', '6', '7', '8', '9', '10', 'J', 'Q', 'K'][_rank(card)]}${const ['♣', '♦', '♠', '♥'][(card - 1) ~/ 13]}';
  @override
  String label(int i) => _card(b[i]);
  @override
  int tone(int i) => b[i] == 0
      ? 0
      : ((b[i] - 1) ~/ 13).isOdd
      ? 5
      : 7;
  @override
  String get detail => '▱ ${_card(meta[0])}    ▤ ${aux.length}';
  @override
  String get objective => '$score/350';
  @override
  List<GameButton> get buttons => [GameButton('▤ ${aux.length}', 1)];
  bool _exposed(int i) => b[i] > 0 && (i + cols >= size || b[i + cols] == 0);
  bool _legal(int i) =>
      _exposed(i) && ((_rank(b[i]) - _rank(meta[0])).abs() == 1 ||
          (wrapsRanks && (_rank(b[i]) - _rank(meta[0])).abs() == 12));
  void _check() {
    if (b.every((v) => v == 0)) {
      win();
    } else if (aux.isEmpty && !List.generate(size, _legal).any((v) => v)) {
      lose();
    }
  }

  @override
  void action(int code) {
    if (ended || aux.isEmpty) return;
    remember();
    meta[0] = aux.removeLast();
    moves++;
    _check();
  }

  @override
  void tap(int i) {
    if (ended || !_legal(i)) return;
    remember();
    meta[0] = b[i];
    b[i] = 0;
    score += 10;
    moves++;
    _check();
  }
}

/// Pyramid solitaire: uncovered cards total thirteen; kings clear alone.
/// A seeded complementary removal sequence guarantees an initial solution.
class PyramidSolitairePuzzle extends Puzzle {
  PyramidSolitairePuzzle(GameInfo info, int seed) : super(info, seed, 7, 7) {
    final deck = List.generate(52, (i) => i + 1);
    final order = [
      for (var r = rows - 1; r >= 0; r--)
        for (var c = 0; c <= r; c++) r * cols + c,
    ];
    for (var k = 0; k < order.length; k += 2) {
      final ranks = [
        for (var n = 1; n <= 6; n++)
          if (deck.any((v) => _rank(v) == n) && deck.any((v) => _rank(v) == 13 - n)) n,
      ];
      final n = ranks[random(ranks.length)];
      for (final (slot, rank) in [(order[k], n), (order[k + 1], 13 - n)]) {
        final choices = deck.where((v) => _rank(v) == rank).toList();
        final card = choices[random(choices.length)];
        b[slot] = card;
        deck.remove(card);
      }
    }
    shuffle(deck);
    aux = deck;
    meta = [0]; // waste top
  }
  int _rank(int card) => (card - 1) % 13 + 1;
  String _card(int card) => card == 0 ? '' :
      '${const ['', 'A', '2', '3', '4', '5', '6', '7', '8', '9', '10', 'J', 'Q', 'K'][_rank(card)]}${const ['♣', '♦', '♠', '♥'][(card - 1) ~/ 13]}';
  bool exposed(int i) => valid(i) && b[i] > 0 &&
      (i ~/ cols == rows - 1 || b[i + cols] == 0 && b[i + cols + 1] == 0);
  @override
  String label(int i) => _card(b[i]);
  @override
  int tone(int i) => b[i] == 0 ? 0 : (exposed(i) ? ((b[i] - 1) ~/ 13).isOdd ? 5 : 7 : 8);
  @override
  String get objective => '${28 - b.where((v) => v > 0).length}/28';
  @override
  List<GameButton> get buttons => [
    GameButton('▤ ${aux.length}', 1),
    if (meta[0] != 0) GameButton(_card(meta[0]), 2),
  ];
  @override
  String get detail => '▱ ${_card(meta[0])}';
  void _check() {
    if (b.every((v) => v == 0)) win();
  }

  @override
  void action(int code) {
    if (ended) return;
    if (code == 1 && aux.isNotEmpty) {
      remember();
      meta[0] = aux.removeLast();
      selected = -1;
      moves++;
    } else if (code == 2 && meta[0] != 0) {
      if (_rank(meta[0]) == 13) {
        remember();
        meta[0] = 0;
        selected = -1;
      } else {
        selected = selected == -2 ? -1 : -2;
      }
    }
  }

  @override
  void tap(int i) {
    if (ended || !exposed(i)) return;
    if (_rank(b[i]) == 13) {
      remember();
      b[i] = 0;
      score += 10;
    } else if (selected == -2 && meta[0] != 0 && _rank(b[i]) + _rank(meta[0]) == 13) {
      remember();
      b[i] = 0;
      meta[0] = 0;
      score += 10;
    } else if (selected >= 0 && selected != i && exposed(selected) && _rank(b[i]) + _rank(b[selected]) == 13) {
      remember();
      b[selected] = 0;
      b[i] = 0;
      score += 20;
    } else {
      selected = selected == i ? -1 : i;
      return;
    }
    selected = -1;
    moves++;
    _check();
  }
}

class CheckersPuzzle extends Puzzle {
  CheckersPuzzle(GameInfo info, int seed) : super(info, seed, 8, 8) {
    for (var i = 0; i < size; i++) {
      if ((i ~/ cols + i % cols).isOdd) {
        if (i ~/ cols < 3) {
          b[i] = 2;
        } else if (i ~/ cols > 4) {
          b[i] = 1;
        }
      }
    }
    meta = [0]; // 1 = continuation of a capture
  }
  int _owner(int v) => v == 0 ? 0 : (v - 1) % 2 + 1;
  @override
  String get objective => 'P$turn';
  @override
  int tone(int i) => b[i] > 0
      ? (_owner(b[i]) == 1 ? 2 : 5)
      : (i ~/ cols + i % cols).isOdd
      ? 7
      : 0;
  @override
  String label(int i) => b[i] == 0
      ? ''
      : b[i] > 2
      ? '♛'
      : '●';
  List<(int, int)> _options(int i, {bool captureOnly = false}) {
    if (!valid(i) || _owner(b[i]) != turn) return [];
    final out = <(int, int)>[];
    for (final dr in (b[i] > 2 ? [-1, 1] : [turn == 1 ? -1 : 1])) {
      for (final dc in [-1, 1]) {
        final r = i ~/ cols + dr, c = i % cols + dc;
        if (r < 0 || r >= rows || c < 0 || c >= cols) continue;
        final j = r * cols + c;
        if (b[j] == 0 && !captureOnly) {
          out.add((j, -1));
        } else if (_owner(b[j]) == 3 - turn) {
          final rr = r + dr, cc = c + dc;
          if (rr >= 0 &&
              rr < rows &&
              cc >= 0 &&
              cc < cols &&
              b[rr * cols + cc] == 0) {
            out.add((rr * cols + cc, j));
          }
        }
      }
    }
    return out;
  }

  bool _mustCapture() => List.generate(
    size,
    (i) => _options(i, captureOnly: true).isNotEmpty,
  ).any((v) => v);
  @override
  void tap(int i) {
    if (ended) return;
    if (meta[0] == 0 && _owner(b[i]) == turn) {
      selected = i;
      return;
    }
    if (selected < 0 || b[i] != 0) return;
    final options = _options(
      selected,
      captureOnly: meta[0] == 1 || _mustCapture(),
    );
    final p = options.where((p) => p.$1 == i).firstOrNull;
    if (p == null) return;
    remember();
    b[i] = b[selected];
    b[selected] = 0;
    if (p.$2 >= 0) b[p.$2] = 0;
    final promote =
        b[i] < 3 && (turn == 1 ? i ~/ cols == 0 : i ~/ cols == rows - 1);
    if (promote) b[i] += 2;
    moves++;
    if (p.$2 >= 0 && !promote && _options(i, captureOnly: true).isNotEmpty) {
      meta[0] = 1;
      selected = i;
      return;
    }
    meta[0] = 0;
    selected = -1;
    turn = 3 - turn;
    if (!List.generate(size, (j) => _options(j).isNotEmpty).any((v) => v)) {
      turn = 3 - turn;
      score = 100;
      win();
    }
  }
}

class ReversiPuzzle extends Puzzle {
  ReversiPuzzle(GameInfo info, int seed) : super(info, seed, 8, 8) {
    b[27] = 2;
    b[28] = 1;
    b[35] = 1;
    b[36] = 2;
  }
  @override
  String get objective => 'P$turn';
  @override
  String get detail =>
      '● ${b.where((v) => v == 1).length}   ○ ${b.where((v) => v == 2).length}';
  @override
  String label(int i) => b[i] == 0
      ? (_flips(i, turn).isNotEmpty ? '·' : '')
      : b[i] == 1
      ? '●'
      : '○';
  @override
  int tone(int i) => b[i] == 0
      ? 0
      : b[i] == 1
      ? 2
      : 5;
  List<int> _flips(int i, int player) {
    if (b[i] != 0) return [];
    final a = <int>[];
    for (var dr = -1; dr <= 1; dr++) {
      for (var dc = -1; dc <= 1; dc++) {
        if (dr == 0 && dc == 0) continue;
        var r = i ~/ cols + dr, c = i % cols + dc;
        final line = <int>[];
        while (r >= 0 && r < rows && c >= 0 && c < cols) {
          final j = r * cols + c;
          if (b[j] == 3 - player) {
            line.add(j);
          } else {
            if (b[j] == player) a.addAll(line);
            break;
          }
          r += dr;
          c += dc;
        }
      }
    }
    return a;
  }

  bool _has(int p) =>
      List.generate(size, (i) => _flips(i, p).isNotEmpty).any((v) => v);
  @override
  void tap(int i) {
    if (ended) return;
    final a = _flips(i, turn);
    if (a.isEmpty) return;
    remember();
    b[i] = turn;
    for (final j in a) {
      b[j] = turn;
    }
    moves++;
    if (_has(3 - turn)) {
      turn = 3 - turn;
    } else if (!_has(turn)) {
      final n1 = b.where((v) => v == 1).length,
          n2 = b.where((v) => v == 2).length;
      if (n1 == n2) {
        status = 3;
      } else {
        turn = n1 > n2 ? 1 : 2;
        score = math.max(n1, n2);
        win();
      }
    }
  }
}

class MancalaPuzzle extends Puzzle {
  MancalaPuzzle(GameInfo info, int seed) : super(info, seed, 2, 7) {
    b = List.filled(size, 4);
    b[0] = 0;
    b[13] = 0;
  }
  // Visually: second player's store | six reversed pits; six first-player pits | first-player store.
  final List<int> ring = [7, 8, 9, 10, 11, 12, 13, 6, 5, 4, 3, 2, 1, 0];
  List<int> _side(int p) => p == 1 ? [7, 8, 9, 10, 11, 12] : [1, 2, 3, 4, 5, 6];
  int _store(int p) => p == 1 ? 13 : 0;
  @override
  String get objective => 'P$turn';
  @override
  int tone(int i) => i == 0 || i == 13
      ? 4
      : _side(turn).contains(i)
      ? 2
      : 7;
  @override
  String label(int i) => '${b[i]}';
  @override
  String get detail => 'P1 ${b[13]}   P2 ${b[0]}';
  @override
  void tap(int i) {
    if (ended || !_side(turn).contains(i) || b[i] == 0) return;
    remember();
    var n = b[i];
    b[i] = 0;
    var k = ring.indexOf(i);
    var j = i;
    while (n > 0) {
      k = (k + 1) % 14;
      j = ring[k];
      if (j == _store(3 - turn)) continue;
      b[j]++;
      n--;
    }
    if (_side(turn).contains(j) && b[j] == 1) {
      final opposite = 13 - j;
      if (b[opposite] > 0) {
        b[_store(turn)] += b[opposite] + b[j];
        b[opposite] = 0;
        b[j] = 0;
      }
    }
    moves++;
    if (_side(1).every((x) => b[x] == 0) || _side(2).every((x) => b[x] == 0)) {
      for (final p in [1, 2]) {
        for (final x in _side(p)) {
          b[_store(p)] += b[x];
          b[x] = 0;
        }
      }
      if (b[13] == b[0]) {
        status = 3;
      } else {
        turn = b[13] > b[0] ? 1 : 2;
        score = math.max(b[13], b[0]);
        win();
      }
    } else if (j != _store(turn)) {
      turn = 3 - turn;
    }
  }
}

/// Curated original K+Q mating positions: only legal, non-discovered checkmates score.
class ChessPuzzle extends Puzzle {
  ChessPuzzle(GameInfo info, int seed) : super(info, seed, 8, 8) {
    // Each base position has exactly one legal mate in one. Reflect/rotate
    // it deterministically for variety; saved boards still restore unchanged.
    const positions = [
      (0, 2, 3, 2), (0, 16, 46, 2), (0, 18, 57, 2),
      (1, 16, 13, 2), (1, 17, 34, 2), (1, 18, 16, 2),
      (2, 17, 8, 2), (2, 18, 41, 2), (2, 19, 63, 2),
      (3, 18, 8, 2), (3, 19, 36, 2), (3, 20, 57, 2),
      (0, 2, 17, 3), (0, 10, 63, 3), (0, 17, 63, 3),
      (1, 17, 11, 3), (1, 17, 37, 3), (1, 17, 63, 3),
      (2, 18, 8, 3), (2, 18, 37, 3), (2, 18, 63, 3),
      (3, 19, 8, 3), (3, 19, 37, 3), (3, 19, 63, 3),
    ];
    const advanced = [
      (7, 23, 38, 30, 4),
      (7, 23, 46, 24, 4),
      (56, 58, 51, 39, 4),
      (0, 16, 41, 22, 4),
      (7, 5, 8, 53, 4),
      (56, 58, 54, 17, 4),
      (7, 5, 13, 53, 4),
      (0, 2, 11, 38, 4),
      (56, 58, 52, 60, 4),
      (7, 23, 38, 39, 4),
      (0, 16, 25, 13, 4),
      (56, 40, 9, 5, 4),
      (56, 40, 41, 33, 5),
      (40, 56, 33, 44, 5),
      (3, 13, 10, 5, 5),
      (63, 53, 60, 62, 5),
      (0, 10, 5, 3, 5),
      (0, 10, 9, 11, 5),
      (8, 2, 56, 24, 5),
      (7, 23, 38, 30, 5),
      (0, 17, 9, 4, 5),
      (63, 47, 14, 36, 5),
      (16, 33, 9, 11, 5),
    ];
    final variant = random(positions.length + advanced.length);
    final position = positions[variant % positions.length];
    final tactical = variant >= positions.length ? advanced[variant - positions.length] : null;
    final transform = random(8);
    int square(int i) {
      var r = i ~/ 8, c = i % 8;
      if ((transform & 1) != 0) r = 7 - r;
      if ((transform & 2) != 0) c = 7 - c;
      if ((transform & 4) != 0) return c * 8 + r;
      return r * 8 + c;
    }
    if (tactical != null) {
      b[square(tactical.$1)] = -1;
      b[square(tactical.$2)] = 1;
      b[square(tactical.$3)] = 3;
      b[square(tactical.$4)] = tactical.$5;
    } else {
      b[square(position.$1)] = -1;
      b[square(position.$2)] = 1;
      b[square(position.$3)] = position.$4;
    }
  }
  @override
  String label(int i) => switch (b[i]) {
    1 => '♔',
    2 => '♕',
    3 => '♖',
    4 => '♗',
    5 => '♘',
    -1 => '♚',
    _ => '',
  };
  @override
  int tone(int i) => b[i] == 0
      ? ((i ~/ 8 + i % 8).isOdd ? 7 : 0)
      : b[i] < 0
      ? 5
      : 2;
  bool _adjacent(int a, int c) =>
      math.max((a ~/ 8 - c ~/ 8).abs(), (a % 8 - c % 8).abs()) == 1;
  bool _line(int from, int to, List<int> a, {bool rook = false}) {
    if (from == to) return false;
    final dr = to ~/ 8 - from ~/ 8, dc = to % 8 - from % 8;
    if (dr != 0 && dc != 0 && (rook || dr.abs() != dc.abs())) return false;
    final n = math.max(dr.abs(), dc.abs());
    for (var k = 1; k < n; k++) {
      if (a[(from ~/ 8 + dr.sign * k) * 8 + from % 8 + dc.sign * k] != 0) {
        return false;
      }
    }
    return true;
  }

  bool _legalPiece(int from, int to, List<int> a) {
    final v = a[from];
    if (from == to || v <= 0) return false;
    final dr = (from ~/ 8 - to ~/ 8).abs();
    final dc = (from % 8 - to % 8).abs();
    return switch (v) {
      1 => _adjacent(from, to),
      4 => dr > 0 && dr == dc && _line(from, to, a),
      5 => dr * dc == 2,
      _ => _line(from, to, a, rook: v == 3),
    };
  }

  bool _attacked(int i, List<int> a) {
    for (var from = 0; from < size; from++) {
      if (a[from] > 0 && _legalPiece(from, i, a)) return true;
    }
    return false;
  }

  bool _mate(List<int> a) {
    final k = a.indexOf(-1);
    if (!_attacked(k, a)) return false;
    for (var r = math.max(0, k ~/ 8 - 1); r <= math.min(7, k ~/ 8 + 1); r++) {
      for (var c = math.max(0, k % 8 - 1); c <= math.min(7, k % 8 + 1); c++) {
        final i = r * 8 + c;
        if (i == k || a[i] == 1) continue;
        final next = List.of(a);
        next[k] = 0;
        next[i] = -1;
        if (!_attacked(i, next)) return false;
      }
    }
    return true;
  }

  @override
  bool get canHint => true;

  List<(int, int)> mateMoves() {
    final result = <(int, int)>[];
    for (var from = 0; from < size; from++) {
      final v = b[from];
      if (v <= 0) continue;
      for (var to = 0; to < size; to++) {
        if (b[to] != 0) continue;
        final legal = v == 1
            ? _adjacent(from, to) && !_adjacent(to, b.indexOf(-1))
            : _legalPiece(from, to, b);
        if (!legal) continue;
        final next = List<int>.of(b);
        next[from] = 0;
        next[to] = v;
        if (_mate(next)) result.add((from, to));
      }
    }
    return result;
  }

  @override
  bool hint() {
    if (ended) return false;
    final solutions = mateMoves();
    if (solutions.isEmpty) return false;
    selected = solutions.first.$1;
    return true;
  }

  @override
  void tap(int i) {
    if (ended) return;
    if (b[i] > 0) {
      selected = i;
      return;
    }
    if (selected < 0 || b[i] != 0) return;
    final v = b[selected];
    final ok = v == 1
        ? _adjacent(selected, i) && !_adjacent(i, b.indexOf(-1))
        : _legalPiece(selected, i, b);
    if (!ok) return;
    remember();
    b[i] = v;
    b[selected] = 0;
    selected = -1;
    moves++;
    if (_mate(b)) {
      score = 100;
      win();
    } else {
      lose();
    }
  }
}
