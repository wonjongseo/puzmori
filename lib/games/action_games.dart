part of 'engine.dart';

/// Small deterministic tick-based arcade engines. The screen controls the lifecycle.
class LivePuzzle extends Puzzle {
  LivePuzzle(GameInfo info, int seed)
    : super(
        info,
        seed,
        info.id == 'reaction' || info.id == 'duel'
            ? 3
            : info.id == 'rhythm'
            ? 7
            : 12,
        info.id == 'reaction' || info.id == 'duel'
            ? 4
            : info.id == 'rhythm'
            ? 4
            : info.id == 'driving'
            ? 3
            : 9,
      ) {
    switch (info.id) {
      case 'snake':
        final head = (rows ~/ 2) * cols + cols ~/ 2;
        path = [head, head - 1, head - 2];
        meta = [1, _food()];
        turn = 0;
        break;
      case 'brick_breaker':
      case 'pinball':
        aux = List.generate(
          size,
          (i) => info.id == 'brick_breaker'
              ? (i ~/ cols >= 1 && i ~/ cols <= 3 ? 1 : 0)
              : (i ~/ cols >= 2 &&
                        i ~/ cols <= 7 &&
                        (i ~/ cols + i % cols) % 4 == 0
                    ? 1
                    : 0),
        );
        meta = [cols ~/ 2, (rows - 3) * cols + cols ~/ 2, 1, -1];
        break;
      case 'reaction':
      case 'duel':
        meta = [10 + random(15), 0, 0, 0];
        break; // countdown, signal, p1, p2
      case 'rhythm':
        meta = [0, 0];
        break;
      case 'driving':
        meta = [1, 0];
        _steerCar(1);
        break;
    }
    _render();
  }
  int _food() {
    final spaces = [
      for (var i = 0; i < size; i++)
        if (!path.contains(i)) i,
    ];
    return spaces.isEmpty ? -1 : spaces[random(spaces.length)];
  }

  @override
  bool get directions =>
      info.id == 'snake' ||
      info.id == 'driving' ||
      info.id == 'brick_breaker' ||
      info.id == 'pinball';
  @override
  String get objective => switch (info.id) {
    'snake' => '200',
    'brick_breaker' => '${aux.where((v) => v == 1).length} ▦',
    'pinball' => '100',
    'reaction' => '$moves/5',
    'duel' => 'P1 ${meta[2]} : ${meta[3]} P2',
    'rhythm' => '$score/20',
    'driving' => '${meta[1]}/50',
    _ => '',
  };
  @override
  String get detail => info.id == 'reaction' || info.id == 'duel'
      ? (meta[1] == 1 ? '● GO!' : '…')
      : '';
  @override
  bool get canHint => false;
  void _render() {
    if (info.id == 'snake') {
      b = List.filled(size, 0);
      for (final i in path) {
        b[i] = 2;
      }
      b[path.first] = 3;
      if (meta[1] >= 0) b[meta[1]] = 5;
    } else if (info.id == 'brick_breaker' || info.id == 'pinball') {
      b = List.of(aux);
      if (valid(meta[1])) b[meta[1]] = 3;
      for (
        var c = math.max(0, meta[0] - 1);
        c <= math.min(cols - 1, meta[0] + 1);
        c++
      ) {
        b[(rows - 1) * cols + c] = 2;
      }
    } else if (info.id == 'reaction' || info.id == 'duel') {
      b = List.filled(size, meta[1] == 1 ? 2 : 0);
    }
  }

  @override
  String label(int i) {
    if (info.id == 'duel') {
      return i == 5
          ? 'P1'
          : i == 7
          ? 'P2'
          : '';
    }
    if (info.id == 'reaction') {
      return i == 5
          ? '✿'
          : i == 6
          ? '✿'
          : '';
    }
    if (info.id == 'rhythm') {
      return b[i] > 0
          ? '♫'
          : i ~/ cols == rows - 1
          ? '·'
          : '';
    }
    if (info.id == 'driving') {
      return b[i] == 2
          ? '▲'
          : b[i] == 1
          ? '■'
          : '';
    }
    return b[i] == 3
        ? '●'
        : b[i] == 5
        ? '✿'
        : b[i] == 2
        ? '■'
        : b[i] == 1
        ? '▪'
        : '';
  }

  void _steerCar(int lane) {
    meta[0] = lane.clamp(0, cols - 1).toInt();
    final bottom = (rows - 1) * cols;
    for (var c = 0; c < cols; c++) {
      if (b[bottom + c] == 2) b[bottom + c] = 0;
    }
    // An obstacle is never overwritten by the visual car marker.
    final car = bottom + meta[0];
    if (b[car] != 1) b[car] = 2;
  }

  @override
  void move(int d) {
    if (ended) return;
    switch (info.id) {
      case 'snake':
        if (d != (meta[0] + 2) % 4 && turn == 0) {
          meta[0] = d;
          turn = 1;
        }
        break;
      case 'driving':
        if (d == 1 || d == 3) {
          _steerCar(meta[0] + (d == 1 ? 1 : -1));
        }
        break;
      case 'brick_breaker':
      case 'pinball':
        if (d == 1 || d == 3) {
          meta[0] = (meta[0] + (d == 1 ? 1 : -1)).clamp(0, cols - 1).toInt();
        }
        _render();
        break;
    }
  }

  @override
  void tap(int i) {
    if (ended) return;
    switch (info.id) {
      case 'snake':
        for (var d = 0; d < 4; d++) {
          if (step(path.first, d) == i) {
            move(d);
            break;
          }
        }
        break;
      case 'brick_breaker':
      case 'pinball':
        meta[0] = i % cols;
        _render();
        break;
      case 'driving':
        _steerCar(i % cols);
        break;
      case 'reaction':
      case 'duel':
        if (meta[1] == 0 && info.id == 'reaction') {
          score = math.max(0, score - 10);
          meta[0] = 10 + random(15);
          break;
        }
        if (info.id == 'duel') {
          final p = i % cols < cols ~/ 2 ? 1 : 2;
          final winner = meta[1] == 1 ? p : 3 - p;
          meta[1 + winner]++;
          if (meta[1 + winner] >= 5) {
            turn = winner;
            score = 500;
            win();
            return;
          }
        } else {
          moves++;
          score += math.max(1, 100 - clock * 8);
          if (moves >= 5) {
            win();
            return;
          }
        }
        meta[0] = 10 + random(15);
        meta[1] = 0;
        clock = 0;
        _render();
        break;
      case 'rhythm':
        final j = (rows - 1) * cols + i % cols;
        if (b[j] > 0) {
          b[j] = 0;
          score++;
          if (score >= 20) win();
        } else {
          meta[1]++;
          if (meta[1] >= 10) lose();
        }
        break;
    }
  }

  @override
  void tick() {
    if (ended) return;
    clock++;
    switch (info.id) {
      case 'snake':
        final head = step(path.first, meta[0]);
        turn = 0;
        if (head < 0 || (path.contains(head) && head != path.last)) {
          lose();
          break;
        }
        path.insert(0, head);
        if (head == meta[1]) {
          score += 10;
          meta[1] = _food();
          if (score >= 200 || meta[1] < 0) {
            win();
            break;
          }
        } else {
          path.removeLast();
        }
        moves++;
        _render();
        break;
      case 'brick_breaker':
      case 'pinball':
        var r = meta[1] ~/ cols, c = meta[1] % cols, dx = meta[2], dy = meta[3];
        if (c + dx < 0 || c + dx >= cols) dx = -dx;
        if (r + dy < 0) dy = -dy;
        if (r + dy >= rows - 1) {
          if ((c + dx - meta[0]).abs() <= 1) {
            dy = -1;
          } else {
            lose();
            break;
          }
        }
        final next = (r + dy) * cols + c + dx;
        if (valid(next) && aux[next] > 0) {
          if (info.id == 'brick_breaker') {
            aux[next] = 0;
          }
          score += 10;
          dy = -dy;
        }
        r += dy;
        c += dx;
        if (r < 0 || r >= rows - 1) {
          r = r.clamp(0, rows - 2).toInt();
          dy = -dy;
        }
        meta[1] = r * cols + c;
        meta[2] = dx;
        meta[3] = dy;
        moves++;
        _render();
        if (info.id == 'brick_breaker'
            ? aux.every((v) => v == 0)
            : score >= 100) {
          win();
        }
        break;
      case 'reaction':
      case 'duel':
        if (meta[1] == 0 && --meta[0] <= 0) {
          meta[1] = 1;
          clock = 0;
          _render();
        }
        break;
      case 'rhythm':
        meta[0]++;
        if (meta[0] % 2 == 0) {
          for (var c = 0; c < cols; c++) {
            if (b[(rows - 1) * cols + c] > 0) meta[1]++;
          }
          for (var i = size - 1; i >= cols; i--) {
            b[i] = b[i - cols];
          }
          for (var c = 0; c < cols; c++) {
            b[c] = 0;
          }
          if (meta[0] % 4 == 0) b[random(cols)] = 1;
          if (meta[1] >= 10) lose();
        }
        break;
      case 'driving':
        if (clock % 2 != 0) break;
        for (var i = size - 1; i >= cols; i--) {
          b[i] = b[i - cols] == 1 ? 1 : 0;
        }
        for (var c = 0; c < cols; c++) {
          b[c] = 0;
        }
        if (meta[1] % 2 == 0) b[random(cols)] = 1;
        final car = (rows - 1) * cols + meta[0];
        if (b[car] == 1) {
          lose();
          break;
        }
        b[car] = 2;
        meta[1]++;
        score = meta[1];
        if (meta[1] >= 50) win();
        break;
    }
  }
}

