part of 'engine.dart';

/// Seven genuine tangram polygons on an integer grid. Each unit square is
/// split into four equal triangles, allowing exact diagonal-edge occupancy.
class TangramPuzzle extends Puzzle {
  TangramPuzzle(GameInfo info, int seed, {int difficulty = 2}) : super(info, seed, 7, 7) {
    final layouts = [
      _canonical,
      [
        ..._canonical.take(2),
        [(0, 4), (2, 4), (0, 6)],
        ..._canonical.skip(3),
      ],
      [
        ..._canonical.take(3),
        [(4, 2), (4, 4), (5, 3)],
        ..._canonical.skip(4),
      ],
      [
        ..._canonical.take(5),
        [(4, 4), (2, 4), (1, 5), (3, 5)],
        _canonical[6],
      ],
    ];
    if (difficulty >= 3) layouts.addAll(const [
      [
        [(3, 1), (3, 5), (1, 3)],
        [(3, 5), (5, 3), (3, 1)],
        [(4, 0), (4, 2), (2, 0)],
        [(2, 4), (2, 6), (3, 5)],
        [(5, 5), (4, 6), (3, 5), (4, 4)],
        [(0, 2), (2, 2), (3, 1), (1, 1)],
        [(2, 5), (1, 6), (2, 7)],
      ],
      [
        [(4, 2), (0, 2), (2, 4)],
        [(4, 2), (2, 0), (0, 2)],
        [(0, 0), (0, 2), (2, 0)],
        [(5, 1), (3, 1), (4, 2)],
        [(5, 1), (4, 2), (5, 3), (6, 2)],
        [(4, 1), (6, 1), (7, 0), (5, 0)],
        [(0, 4), (1, 3), (0, 2)],
      ],
      [
        [(1, 2), (1, 6), (3, 4)],
        [(6, 3), (4, 5), (2, 3)],
        [(3, 6), (3, 4), (5, 6)],
        [(3, 6), (3, 4), (2, 5)],
        [(5, 4), (6, 5), (7, 4), (6, 3)],
        [(4, 3), (6, 3), (7, 2), (5, 2)],
        [(2, 6), (3, 7), (4, 6)],
      ],
      [
        [(2, 3), (6, 3), (4, 1)],
        [(3, 3), (5, 5), (7, 3)],
        [(3, 3), (3, 5), (1, 3)],
        [(4, 6), (4, 4), (5, 5)],
        [(2, 3), (3, 2), (2, 1), (1, 2)],
        [(5, 0), (5, 2), (6, 3), (6, 1)],
        [(1, 5), (2, 4), (3, 5)],
      ],
      [
        [(3, 4), (7, 4), (5, 2)],
        [(1, 2), (3, 4), (5, 2)],
        [(0, 2), (0, 0), (2, 2)],
        [(2, 3), (0, 3), (1, 2)],
        [(2, 3), (1, 4), (2, 5), (3, 4)],
        [(3, 1), (1, 1), (0, 0), (2, 0)],
        [(0, 5), (1, 4), (2, 5)],
      ],
      [
        [(0, 6), (0, 2), (2, 4)],
        [(1, 5), (3, 3), (5, 5)],
        [(4, 5), (6, 5), (4, 7)],
        [(2, 2), (2, 4), (1, 3)],
        [(4, 4), (5, 5), (6, 4), (5, 3)],
        [(1, 6), (3, 6), (4, 5), (2, 5)],
        [(4, 6), (3, 7), (2, 6)],
      ],
      [
        [(1, 4), (5, 4), (3, 6)],
        [(3, 6), (5, 4), (7, 6)],
        [(6, 3), (6, 5), (4, 3)],
        [(6, 3), (4, 3), (5, 2)],
        [(6, 3), (7, 2), (6, 1), (5, 2)],
        [(1, 3), (3, 3), (4, 4), (2, 4)],
        [(4, 1), (5, 2), (4, 3)],
      ],
      [
        [(2, 6), (6, 6), (4, 4)],
        [(7, 3), (5, 5), (7, 7)],
        [(2, 4), (4, 4), (2, 6)],
        [(6, 4), (4, 4), (5, 5)],
        [(5, 3), (6, 4), (7, 3), (6, 2)],
        [(1, 3), (1, 5), (2, 6), (2, 4)],
        [(1, 2), (0, 3), (1, 4)],
      ],
    ]);
    final layout = layouts[random(layouts.length)];
    solutionLayout = layout;
    target = List.filled(size, 0);
    for (final polygon in layout) {
      final mask = _mask(polygon);
      if (mask == null) throw StateError('Invalid tangram target');
      for (var i = 0; i < size; i++) {
        if ((target[i] & mask[i]) != 0) throw StateError('Overlapping target');
        target[i] |= mask[i];
      }
    }
    aux = List.filled(7, -1); // anchor cell, -1 = unplaced
    meta = List.generate(7, (_) => random(4)); // quarter turns
    selected = 0;
  }

  static const _canonical = <List<(int, int)>>[
    [(0, 0), (4, 0), (2, 2)],
    [(0, 0), (2, 2), (0, 4)],
    [(4, 4), (2, 4), (4, 2)],
    [(4, 0), (4, 2), (3, 1)],
    [(2, 2), (3, 1), (4, 2), (3, 3)],
    [(0, 4), (2, 4), (3, 3), (1, 3)],
    [(1, 3), (2, 2), (3, 3)],
  ];
  late final List<int> target;
  late final List<List<(int, int)>> solutionLayout;

  List<(int, int)> piece(int index, {int? rotation, bool? flipped}) {
    final turns = rotation ?? meta[index] % 4;
    final flip = flipped ?? meta[index] >= 4;
    var vertices = _canonical[index]
        .map((v) => (flip ? -v.$1 : v.$1, v.$2))
        .toList();
    for (var i = 0; i < turns; i++) {
      vertices = vertices.map((v) => (-v.$2, v.$1)).toList();
    }
    final minX = vertices.map((p) => p.$1).reduce(math.min);
    final minY = vertices.map((p) => p.$2).reduce(math.min);
    return vertices.map((v) => (v.$1 - minX, v.$2 - minY)).toList();
  }

  List<(int, int)> positioned(int index) {
    final anchor = aux[index];
    if (anchor < 0) return [];
    return piece(index).map((v) => (v.$1 + anchor % cols, v.$2 + anchor ~/ cols)).toList();
  }

  bool _inside(List<(int, int)> polygon, double x, double y) {
    var positive = false, negative = false;
    for (var i = 0; i < polygon.length; i++) {
      final a = polygon[i], b = polygon[(i + 1) % polygon.length];
      final cross = (b.$1 - a.$1) * (y - a.$2) - (b.$2 - a.$2) * (x - a.$1);
      if (cross > 0) positive = true;
      if (cross < 0) negative = true;
      if (positive && negative) return false;
    }
    return true;
  }

  List<int>? _mask(List<(int, int)> polygon) {
    if (polygon.any((p) => p.$1 < 0 || p.$2 < 0 || p.$1 > cols || p.$2 > rows)) return null;
    const samples = [(0.5, 1 / 6), (5 / 6, 0.5), (0.5, 5 / 6), (1 / 6, 0.5)];
    return List.generate(size, (i) {
      var mask = 0;
      for (var n = 0; n < 4; n++) {
        final p = samples[n];
        if (_inside(polygon, i % cols + p.$1, i ~/ cols + p.$2)) mask |= 1 << n;
      }
      return mask;
    });
  }

  @override
  List<GameButton> get buttons => [
    for (var i = 0; i < 7; i++)
      if (aux[i] < 0) GameButton('${selected == i ? '✓ ' : ''}${i + 1}', i),
    const GameButton('↻', -1),
    const GameButton('⇋', -2),
  ];
  @override
  String get objective => '${aux.where((v) => v >= 0).length}/7';
  @override
  String label(int i) => '';
  @override
  int tone(int i) => b[i] == 0 ? 0 : 2;
  @override
  void action(int code) {
    if (ended) return;
    if (code >= 0 && code < 7 && aux[code] < 0) {
      selected = code;
    } else if (selected >= 0 && code == -1) {
      meta[selected] = meta[selected] ~/ 4 * 4 + (meta[selected] + 1) % 4;
    } else if (selected >= 0 && code == -2) {
      meta[selected] = (meta[selected] + 4) % 8;
    }
  }

  @override
  bool get canHint => true;

  @override
  bool hint() {
    if (ended) return false;
    final oldSelection = selected;
    final oldMeta = List<int>.of(meta);
    for (var index = 0; index < 7; index++) {
      if (aux[index] >= 0) continue;
      final points = solutionLayout[index];
      final x = points.map((v) => v.$1).reduce(math.min);
      final y = points.map((v) => v.$2).reduce(math.min);
      final expected = points.map((v) => (v.$1 - x, v.$2 - y)).toSet();
      for (var mode = 0; mode < 8; mode++) {
        final shape = piece(index, rotation: mode % 4, flipped: mode >= 4);
        if (!shape.every(expected.contains)) continue;
        selected = index;
        meta[index] = mode;
        final before = moves;
        tap(y * cols + x);
        if (moves > before) return true;
        break;
      }
    }
    selected = oldSelection;
    meta = oldMeta;
    return false;
  }

  @override
  void tap(int i) {
    if (ended || !valid(i) || selected < 0 || aux[selected] >= 0) return;
    final polygon = piece(selected)
        .map((v) => (v.$1 + i % cols, v.$2 + i ~/ cols))
        .toList();
    final mask = _mask(polygon);
    if (mask == null) return;
    for (var j = 0; j < size; j++) {
      if ((mask[j] & ~target[j]) != 0 || (mask[j] & b[j]) != 0) return;
    }
    remember();
    for (var j = 0; j < size; j++) {
      b[j] |= mask[j];
    }
    aux[selected] = i;
    selected = aux.indexOf(-1);
    moves++;
    score += 50;
    if (selected < 0 && List.generate(size, (i) => b[i] == target[i]).every((v) => v)) win();
  }
}
