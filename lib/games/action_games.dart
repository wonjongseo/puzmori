part of 'engine.dart';

/// Small deterministic tick-based arcade engines. The screen controls the lifecycle.
class LivePuzzle extends Puzzle {
  LivePuzzle(GameInfo info, int seed, {this.difficulty = 1})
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
        aux = List.generate(size, (i) {
          final row = i ~/ cols, col = i % cols;
          if (info.id == 'brick_breaker') {
            if (row < 1 || row > difficulty.clamp(1, 3).toInt() + 2) return 0;
            if (difficulty >= 2 && (row + col + seed % 3) % 5 == 0) return 0;
            if ((row * 3 + col + seed % 17) % 17 == 0) return 4;
            if ((row * 3 + col + seed % 11) % 11 == 0) return 3;
            return row == 1 || difficulty >= 3 && row <= 2 ? 2 : 1;
          }
          if (row < 2 || row > 7 || (row + col + seed % 4) % 4 != 0) return 0;
          return (row + col) % 3 == 0 ? 2 : 1;
        });
        meta = [cols ~/ 2, (rows - 3) * cols + cols ~/ 2, 1, -1, 3, 0];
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
    if (paddleGame) _ensurePhysics();
    _render();
  }
  final int difficulty;
  bool get paddleGame => info.id == 'brick_breaker' || info.id == 'pinball';
  int get paddleHalfWidth => meta.length >= 6 && meta[5] > 0 ? 2 : 1;
  int get lives => meta.length >= 5 ? meta[4] : 1;
  int get pinTarget => difficulty >= 3 ? 180 : difficulty == 2 ? 140 : 100;

  static const units = 1000;
  static const ballRadius = 160;
  double get ballX => meta.length >= 11 ? meta[6] / units : meta[1] % cols + .5;
  double get ballY => meta.length >= 11 ? meta[7] / units : meta[1] ~/ cols + .5;
  double get paddleX => meta.length >= 11 ? meta[10] / units : meta[0] + .5;

  void _ensurePhysics() {
    if (meta.length < 6) meta.addAll([1, 0]);
    if (meta.length >= 11) return;
    // Migrate older grid snapshots without losing score, lives or blocks.
    meta.addAll([
      (meta[1] % cols) * units + units ~/ 2,
      (meta[1] ~/ cols) * units + units ~/ 2,
      meta[2].sign * 92,
      meta[3].sign * 128,
      meta[0] * units + units ~/ 2,
    ]);
  }

  void steerPaddle(double x) {
    if (!paddleGame || ended) return;
    _ensurePhysics();
    meta[10] = (x * units).round().clamp(units ~/ 2, cols * units - units ~/ 2).toInt();
    meta[0] = (meta[10] ~/ units).clamp(0, cols - 1).toInt();
    _render();
  }

  int _hitBlock(int x, int y) {
    for (var r = ((y - ballRadius) ~/ units).clamp(0, rows - 2).toInt();
        r <= ((y + ballRadius) ~/ units).clamp(0, rows - 2); r++) {
      for (var c = ((x - ballRadius) ~/ units).clamp(0, cols - 1).toInt();
          c <= ((x + ballRadius) ~/ units).clamp(0, cols - 1); c++) {
        final at = r * cols + c;
        if (aux[at] == 0) continue;
        final nearestX = x.clamp(c * units + 45, (c + 1) * units - 45).toInt();
        final nearestY = y.clamp(r * units + 75, (r + 1) * units - 75).toInt();
        final dx = x - nearestX, dy = y - nearestY;
        if (dx * dx + dy * dy <= ballRadius * ballRadius) return at;
      }
    }
    return -1;
  }

  void _physicsTick() {
    _ensurePhysics();
    if (meta[5] > 0) meta[5]--;
    var x = meta[6], y = meta[7], vx = meta[8], vy = meta[9];
    final hit = <int>{};
    void damage(int at) {
      if (at < 0 || !hit.add(at)) return;
      final kind = aux[at];
      if (info.id == 'pinball') {
        score += kind == 2 ? 20 : 10;
      } else if (kind == 3 || kind == 4) {
        aux[at] = 0;
        score += 30;
        if (kind == 3) meta[5] = 360;
        if (kind == 4) meta[4] = math.min(3, meta[4] + 1);
      } else {
        aux[at]--;
        score += 10;
      }
    }
    // Two bounded substeps prevent tunnelling through thin walls.
    for (var step = 0; step < 2 && !ended; step++) {
      var nx = x + vx, ny = y + vy;
      if (nx < ballRadius || nx > cols * units - ballRadius) {
        vx = -vx;
        nx = nx.clamp(ballRadius, cols * units - ballRadius).toInt();
      }
      if (ny < ballRadius) {
        vy = vy.abs();
        ny = ballRadius;
      }
      final side = _hitBlock(nx, y);
      if (side >= 0) {
        damage(side);
        vx = -vx;
        nx = x;
      }
      final top = _hitBlock(nx, ny);
      if (top >= 0) {
        damage(top);
        vy = -vy;
        ny = y;
      }
      final line = (rows - 1) * units - ballRadius;
      if (vy > 0 && y <= line && ny >= line) {
        final distance = nx - meta[10];
        final half = (paddleHalfWidth + .5) * units;
        if (distance.abs() <= half + ballRadius) {
          vy = -math.max(100, vy.abs());
          vx = (distance / half * 175).round().clamp(-175, 175).toInt();
          if (vx.abs() < 35) vx = distance < 0 ? -35 : 35;
          ny = line - 1;
        }
      }
      if (ny > rows * units + ballRadius) {
        meta[4]--;
        if (meta[4] <= 0) { lose(); break; }
        nx = meta[10];
        ny = (rows - 3) * units + units ~/ 2;
        vx = random(2) == 0 ? -92 : 92;
        vy = -128;
      }
      x = nx; y = ny;
      if (info.id == 'brick_breaker' ? aux.every((v) => v == 0) : score >= pinTarget) win();
    }
    meta[6] = x; meta[7] = y; meta[8] = vx; meta[9] = vy;
    meta[1] = (y ~/ units).clamp(0, rows - 2).toInt() * cols + (x ~/ units).clamp(0, cols - 1).toInt();
    meta[2] = vx.sign; meta[3] = vy.sign;
    if (clock % 8 == 0) moves++;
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
    'brick_breaker' => '${aux.where((v) => v > 0).length} ▦',
    'pinball' => '$score/$pinTarget',
    'reaction' => '$moves/5',
    'duel' => 'P1 ${meta[2]} : ${meta[3]} P2',
    'rhythm' => '$score/20',
    'driving' => '${meta[1]}/50',
    _ => '',
  };
  @override
  String get detail => info.id == 'reaction' || info.id == 'duel'
      ? (meta[1] == 1 ? '● GO!' : '…')
      : paddleGame ? '${List.filled(lives.clamp(0, 3).toInt(), '♥').join()}${paddleHalfWidth > 1 ? '  ↔' : ''}' : '';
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
        var c = math.max(0, meta[0] - paddleHalfWidth);
        c <= math.min(cols - 1, meta[0] + paddleHalfWidth);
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
    if (paddleGame) {
      if (i == meta[1]) return '●';
      if (i ~/ cols == rows - 1 && (i % cols - meta[0]).abs() <= paddleHalfWidth) return '▬';
      return switch (aux[i]) { 1 => '▪', 2 => '◆', 3 => '✦', _ => '' };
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
          steerPaddle(paddleX + (d == 1 ? 1 : -1));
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
        steerPaddle(i % cols + .5);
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
        _physicsTick();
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
