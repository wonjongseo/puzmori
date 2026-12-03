import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/semantics.dart';
import 'package:get/get.dart';

import '../core/ads.dart';
import '../core/feedback.dart';
import '../core/garden_art.dart';
import '../core/store.dart';
import '../core/text.dart';
import '../multiplayer/match.dart';
import 'board_swipe.dart';
import 'engine.dart';
import 'guide.dart';

const _tones = [
  Color(0xff2a4139),
  Color(0xfff2b465),
  Color(0xff9cdda3),
  Color(0xff8ed6ea),
  Color(0xffffdf83),
  Color(0xffff9fae),
  Color(0xffb5abed),
  Color(0xff486057),
  Color(0xffecaa9d),
];

class PlayScreen extends StatefulWidget {
  const PlayScreen({
    super.key,
    required this.session,
    required this.store,
    required this.ads,
    this.multiplayer,
    this.onLeaveMatch,
    this.practice = false,
  });
  final Session session;
  final PlayerStore store;
  final Ads ads;
  final MultiplayerMatch? multiplayer;
  final bool practice;
  final Future<void> Function()? onLeaveMatch;
  @override
  State<PlayScreen> createState() => _PlayScreenState();
}

class _PlayScreenState extends State<PlayScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late Session session;
  Puzzle get p => session.puzzle;
  MultiplayerMatch? get room => widget.multiplayer;
  bool get networkGame => room != null;
  void _networkChanged() {
    if (!mounted || !networkGame) return;
    if (room!.sharedBoard &&
        room!.board != null &&
        room!.gameId == p.info.id &&
        room!.seed == p.seed) {
      final before = p.moves;
      p.restore(room!.board!);
      if (p.moves != before) _cue(GameCue.move);
    }
    setState(() {});
    _syncMusic();
  }

  void _tapCell(int i, {bool hold = false}) {
    if (room?.sharedBoard == true) {
      if (_canInteract) room!.tap(i, p.moves);
    } else {
      _interact(() => hold ? p.hold(i) : p.tap(i));
    }
  }

  PlayerStore get s => widget.store;
  Ads get ads => widget.ads;
  String t(String k) => tr(k, s.language.value);
  Timer? timer;
  bool paused = false,
      foreground = true,
      busy = false,
      recorded = false,
      resultReady = false;
  int earned = 0, ticks = 0;
  bool practiceInput = false, practiceAction = false;
  int get freeHints => session.hints;
  set freeHints(int v) => session.hints = v;
  Duration elapsed = Duration.zero;
  final Stopwatch watch = Stopwatch();
  late final AnimationController effects;
  int scoreDelta = 0;
  bool celebrate = false;
  int tileEpoch = 0;
  final tileVersions = <int, int>{};
  double? fruitAim;
  bool _laneSoundPlayed = false;
  Worker? _audioWorker;
  bool _musicRequested = false;
  bool _musicSilent = true;
  void _syncMusic() {
    if (!mounted) return;
    final enabled = _canInteract && s.music.value;
    if (!enabled) {
      if (_musicRequested) {
        _musicRequested = false;
        unawaited(GameFeedback.stopMusic());
      }
      return;
    }
    final silent = s.soundInSilent.value;
    if (_musicRequested && _musicSilent == silent) return;
    _musicRequested = true;
    _musicSilent = silent;
    unawaited(
      GameFeedback.startMusic(
        arcade: p.info.live && p is! FruitPuzzle,
        theme: '${p.info.genre.name}:${p.info.id}',
        playInSilent: silent,
      ),
    );
  }

  bool get _laneControl =>
      const {'brick_breaker', 'pinball', 'driving'}.contains(p.info.id);
  bool get _canSwipe =>
      p.directions ||
      p is MatchPuzzle ||
      p is SortPuzzle ||
      p is FruitPuzzle ||
      p.info.id == 'connect4';
  bool get _canInteract =>
      !paused &&
      !busy &&
      foreground &&
      !p.ended &&
      !ads.overlay.value &&
      (room == null || (room!.phase == RoomPhase.playing && room!.myTurn));
  String get _swipeHint => p is FruitPuzzle
      ? 'aimDrop'
      : _laneControl
      ? 'dragLane'
      : p is MatchPuzzle
      ? 'swipeTile'
      : p is SortPuzzle
      ? 'dragSort'
      : p is SlidePuzzle
      ? 'slideTile'
      : p is EscapePuzzle
      ? 'dragBlock'
      : p.info.id == 'connect4'
      ? 'dropDisc'
      : 'flickAny';

  void _cue(GameCue cue) {
    if (!foreground || ads.overlay.value) return;
    unawaited(
      GameFeedback.play(
        cue,
        sound: s.sound.value,
        haptic: s.haptic.value,
        gameId: p.info.id,
        playInSilent: s.soundInSilent.value,
      ),
    );
  }

  void _burst(int delta, {bool win = false}) {
    if (!mounted || MediaQuery.disableAnimationsOf(context)) return;
    setState(() {
      scoreDelta = delta;
      celebrate = win;
    });
    effects.forward(from: 0);
  }

  @override
  void initState() {
    super.initState();
    effects = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 690),
    );
    session = widget.session;
    paused = !networkGame && p.info.live;
    if (room?.sharedBoard == true && room!.board != null) {
      p.restore(room!.board!);
    }
    room?.addListener(_networkChanged);
    WidgetsBinding.instance.addObserver(this);
    _audioWorker = everAll([s.music, s.soundInSilent, ads.overlay], (_) {
      if (ads.overlay.value) {
        _musicRequested = false;
        unawaited(GameFeedback.stop());
      } else {
        _syncMusic();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncMusic();
    });
    watch.start();
    if (paused) watch.stop();
    timer = Timer.periodic(
      Duration(
        milliseconds: const {'fruit_merge', 'brick_breaker', 'pinball'}.contains(p.info.id)
            ? 16
            : p.info.id == 'snake'
            ? 240
            : 120,
      ),
      _tick,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    if (!foreground) {
      watch.stop();
      fruitAim = null;
      _musicRequested = false;
      unawaited(GameFeedback.stop());
      if (!p.ended) {
        if (!networkGame) paused = true;
        _save();
      }
    }
    if (foreground && networkGame && !p.ended) watch.start();
    if (mounted) {
      setState(() {});
      _syncMusic();
    }
  }

  void _tick(Timer _) {
    if (!mounted ||
        paused ||
        !foreground ||
        busy ||
        p.ended ||
        ads.overlay.value) {
      return;
    }
    if (networkGame && room!.phase != RoomPhase.playing) return;
    final before = watch.elapsed.inSeconds;
    if (p.info.live || p.info.id == 'memory') {
      final oldScore = p.score;
      final bounce = p.info.id == 'brick_breaker' || p.info.id == 'pinball';
      final oldDx = bounce ? p.meta[2] : 0, oldDy = bounce ? p.meta[3] : 0;
      final signal = p.info.id == 'reaction' || p.info.id == 'duel';
      final oldSignal = signal ? p.meta[1] : 0;
      setState(() => p.tick());
      if (!p.ended && p.score > oldScore) {
        if (p.info.id != 'driving' || p.score % 10 == 0) {
          _cue(GameCue.match);
          _burst(p.score - oldScore);
        }
      } else if (!p.ended &&
          bounce &&
          (oldDx != p.meta[2] || oldDy != p.meta[3])) {
        _cue(GameCue.bounce);
      } else if (!p.ended && signal && oldSignal == 0 && p.meta[1] == 1) {
        _cue(GameCue.ready);
      }
      if (p.ended) {
        unawaited(_finish());
        return;
      }
    }
    if (before > elapsed.inSeconds) {
      elapsed = watch.elapsed;
      setState(() => session.seconds++);
      room?.report(p, force: true);
      if (++ticks % 2 == 0) _save();
    }
  }

  void _save() {
    if (!networkGame && !widget.practice && !p.ended) unawaited(s.save(session));
  }

  void _interact(
    VoidCallback fn, {
    GameCue? cue,
    bool feedback = true,
    bool save = true,
  }) {
    if (!_canInteract) return;
    final m = p.moves, score = p.score;
    final before = widget.practice ? p.snapshot().toString() : '';
    setState(() {
      fn();
      if (widget.practice && p.snapshot().toString() != before) {
        practiceInput = true;
        if (p.moves > m || p.score > score || p.info.live) practiceAction = true;
      }
      final game = p;
      if (game is MatchPuzzle && p.moves > m && p.score > score) {
        tileEpoch++;
        // Animate the cells above each match as well as the cleared cells.
        for (final i in game.lastCleared) {
          for (var r = 0; r <= i ~/ p.cols; r++) {
            tileVersions[r * p.cols + i % p.cols] = tileEpoch;
          }
        }
      }
    });
    if (p.ended) {
      unawaited(_finish());
      return;
    }
    final delta = p.score - score;
    if (feedback) {
      _cue(
        delta > 0
            ? GameCue.match
            : cue ?? (p.moves != m ? GameCue.move : GameCue.select),
      );
    }
    if (delta > 0) _burst(delta);
    room?.report(p);
    if (save) _save();
  }

  void _matchSwipe(int i, int direction) {
    final j = p.step(i, direction);
    if (j < 0) return;
    _interact(() {
      p.selected = i;
      p.tap(j);
    }, cue: GameCue.swipe);
  }

  int _boardIndex(Offset point, double cell) =>
      (point.dy ~/ cell).clamp(0, p.rows - 1).toInt() * p.cols +
      (point.dx ~/ cell).clamp(0, p.cols - 1).toInt();

  void _dragLane(Offset point, double cell, {required bool first}) {
    if (!_canInteract) return;
    if (first) _laneSoundPlayed = false;
    final column = (point.dx ~/ cell).clamp(0, p.cols - 1).toInt();
    final game = p;
    if (game is LivePuzzle && game.paddleGame) {
      final target = (point.dx / cell).clamp(.5, game.cols - .5).toDouble();
      if ((game.paddleX - target).abs() < .02) return;
      _interact(() => game.steerPaddle(target), cue: GameCue.swipe, feedback: !_laneSoundPlayed, save: false);
      _laneSoundPlayed = true;
      return;
    }
    if (p.meta[0] == column) return;
    // Real-time controls follow the finger. Only the first step plays a cue;
    // do not enqueue a SQLite write for every pixel/column crossed.
    _interact(
      () => p.tap(column),
      cue: GameCue.swipe,
      feedback: !_laneSoundPlayed,
      save: false,
    );
    _laneSoundPlayed = true;
  }

  void _directionMove(int direction) =>
      _interact(() => p.move(direction), cue: GameCue.swipe);

  void _boardFlick(Offset start, Offset end, int direction, double cell) {
    if (!_canInteract) return;
    final first = _boardIndex(start, cell), last = _boardIndex(end, cell);
    final game = p;
    if (_laneControl || game.info.id == 'snake') {
      _save(); // already handled during the gesture
    } else if (game is MatchPuzzle) {
      _matchSwipe(first, direction);
    } else if (game is SlidePuzzle) {
      if (game.b[first] != 0 &&
          game.step(first, direction) == game.b.indexOf(0)) {
        _interact(() => game.tap(first), cue: GameCue.swipe);
      }
    } else if (game is EscapePuzzle) {
      if (game.b[first] > 0) {
        _interact(() {
          game.tap(first);
          game.move(direction);
        }, cue: GameCue.swipe);
      }
    } else if (game is SortPuzzle) {
      if (first % game.cols != last % game.cols &&
          game.b[(game.rows - 1) * game.cols + first % game.cols] != 0) {
        _interact(() {
          game.selected = -1;
          game.tap(first);
          if (game.selected >= 0) game.tap(last);
        }, cue: GameCue.swipe);
      }
    } else if (game.info.id == 'connect4') {
      if (direction == 2) _tapCell(first);
    } else if (game.directions) {
      _directionMove(direction);
    }
  }

  Widget _swipeGrid(double cell, Widget child) {
    final isSnake = p.info.id == 'snake';
    if (!_canSwipe) return child;
    final surface = BoardSwipeSurface(
      key: const ValueKey('gesture-board'),
      horizontalOnly: _laneControl || p is SortPuzzle,
      onDrag: (start, end, first) {
        if (_laneControl) {
          _dragLane(end, cell, first: first);
        } else if (isSnake && first) {
          final direction = swipeDirection(end - start);
          if (direction != null) _directionMove(direction);
        }
      },
      onSwipe: (start, end, direction) =>
          _boardFlick(start, end, direction, cell),
      onCancel: () {
        if (_laneControl || isSnake) _save();
      },
      child: child,
    );
    if (!p.directions) return surface;
    // Visible direction buttons are unnecessary. Keyboard and screen-reader
    // custom actions retain an alternative to a physical swipe.
    final keys = [
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowLeft,
    ];
    final directions = _laneControl ? [1, 3] : [0, 1, 2, 3];
    return CallbackShortcuts(
      bindings: {
        for (final d in directions)
          SingleActivator(keys[d]): () => _directionMove(d),
      },
      child: Focus(
        autofocus: true,
        child: Semantics(
          label: t(_swipeHint),
          customSemanticsActions: {
            for (final d in directions)
              CustomSemanticsAction(
                label: t(['moveUp', 'moveRight', 'moveDown', 'moveLeft'][d]),
              ): () =>
                  _directionMove(d),
          },
          child: surface,
        ),
      ),
    );
  }

  Widget _numberBoard(NumberMerge game, double cell) {
    Widget number(
      int index,
      int value, {
      double? x,
      double? y,
      double scale = 1,
    }) {
      final tone = NumberMerge.numberTone(value);
      return Positioned(
        left: (x ?? (index % game.cols).toDouble()) * cell,
        top: (y ?? (index ~/ game.cols).toDouble()) * cell,
        width: cell,
        height: cell,
        child: Transform.scale(
          scale: scale,
          child: Container(
            margin: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: _tones[tone],
              borderRadius: BorderRadius.circular(math.min(14, cell * .18)),
              border: Border.all(
                color: Colors.white.withValues(alpha: value == 0 ? .05 : .16),
              ),
              boxShadow: value == 0
                  ? null
                  : [
                      const BoxShadow(
                        color: Color(0x25000000),
                        offset: Offset(0, 2),
                        blurRadius: 3,
                      ),
                    ],
            ),
            child: value == 0
                ? null
                : Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '$value',
                        style: TextStyle(
                          color: tone == 7
                              ? Colors.white
                              : const Color(0xff183228),
                          fontSize: cell * (value >= 1000 ? .38 : .48),
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
          ),
        ),
      );
    }

    final motion = game.lastMotion;
    final animate =
        !MediaQuery.disableAnimationsOf(context) &&
        motion.isNotEmpty &&
        game.motionMove == game.moves;
    final merged = <int, int>{};
    for (final m in motion) {
      merged[m.to] = (merged[m.to] ?? 0) + 1;
    }
    return TweenAnimationBuilder<double>(
      key: ValueKey((game, game.motionRevision, animate)),
      tween: Tween(begin: animate ? 0.0 : 1.0, end: 1.0),
      duration: animate ? const Duration(milliseconds: 175) : Duration.zero,
      builder: (context, progress, _) {
        final slide = Curves.easeOutCubic.transform(
          (progress / .78).clamp(0.0, 1.0).toDouble(),
        );
        final pop = ((progress - .78) / .22).clamp(0.0, 1.0).toDouble();
        return Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            for (var i = 0; i < game.size; i++) number(i, 0),
            if (animate && progress < .78)
              for (final m in motion)
                number(
                  m.from,
                  m.value,
                  x:
                      (m.from % game.cols).toDouble() +
                      ((m.to % game.cols) - (m.from % game.cols)) * slide,
                  y:
                      (m.from ~/ game.cols).toDouble() +
                      ((m.to ~/ game.cols) - (m.from ~/ game.cols)) * slide,
                )
            else
              for (var i = 0; i < game.size; i++)
                if (game.b[i] != 0)
                  number(
                    i,
                    game.b[i],
                    scale: animate
                        ? i == game.lastSpawned
                              ? .28 + .72 * pop
                              : (merged[i] ?? 0) > 1
                              ? 1 + .10 * math.sin(pop * math.pi)
                              : 1
                        : 1,
                  ),
          ],
        );
      },
    );
  }

  Future<void> _finish() async {
    if (recorded) return;
    recorded = true;
    if (networkGame) {
      watch.stop();
      room!.report(p, force: true);
      if (mounted) {
        setState(() {});
        _syncMusic();
        _cue(p.won ? GameCue.win : GameCue.loss);
      }
      return;
    }
    watch.stop();
    if (mounted) setState(() => busy = true);
    _syncMusic();
    final xp = widget.practice ? 0 : await s.finish(session);
    if (!widget.practice) ads.recordRound();
    if (!mounted) return;
    setState(() {
      earned = xp;
      resultReady = true;
      busy = false;
    });
    _cue(
      p.won
          ? GameCue.win
          : p.status == 3
          ? GameCue.move
          : GameCue.loss,
    );
    if (p.won) _burst(0, win: true);
    if (!widget.practice) unawaited(_requestReviewIfEligible());
  }

  void _togglePause() {
    if (p.ended || busy) return;
    setState(() {
      paused = !paused;
      fruitAim = null;
    });
    if (paused) {
      watch.stop();
      _musicRequested = false;
      unawaited(GameFeedback.stop());
      _save();
    } else {
      watch.start();
      _cue(GameCue.ready);
    }
    _syncMusic();
  }

  Future<void> _help() async {
    final wasPaused = paused;
    if (!paused && !p.ended) _togglePause();
    await showGameGuide(context, p.info, s.language.value);
    if (mounted && !wasPaused && paused && foreground && !p.ended) {
      _togglePause();
    }
  }

  Future<void> _hint() async {
    if (busy || paused || p.ended || !p.canHint) return;
    if (freeHints <= 0 && !widget.practice && !ads.adFree.value) {
      if (!ads.rewardReady.value) {
        _message(t('noAd'));
        return;
      }
      setState(() => busy = true);
      watch.stop();
      _syncMusic();
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(t('adHint')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(t('cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(t('confirm')),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (confirmed != true || p.ended) {
        setState(() => busy = false);
        if (!paused && foreground) watch.start();
        _syncMusic();
        return;
      }
      final rewarded = await ads.reward();
      if (!mounted) return;
      setState(() => busy = false);
      if (!paused && foreground) watch.start();
      _syncMusic();
      if (!rewarded) {
        _message(t('noAd'));
        return;
      }
      freeHints++;
    }
    var ok = false;
    _interact(() => ok = p.hint(), cue: GameCue.hint);
    if (ok) {
      if (!widget.practice && !ads.adFree.value) setState(() => freeHints--);
      _save();
    } else {
      _message(t('noHint'));
    }
  }

  void _message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> _restart({bool finished = false, int? difficulty}) async {
    if (busy) return;
    if (!finished) {
      final wasPaused = paused;
      if (!paused) _togglePause();
      final yes = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          content: Text(t('restartConfirm')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(t('cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(t('confirm')),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (yes != true) {
        if (!wasPaused && paused && foreground) _togglePause();
        return;
      }
    }
    setState(() => busy = true);
    _syncMusic();
    if (finished && !widget.practice) await ads.transition();
    if (!mounted) return;
    final next = s.start(
      p.info,
      daily: session.daily,
      difficulty: difficulty ?? session.difficulty,
    );
    effects.reset();
    fruitAim = null;
    tileVersions.clear();
    setState(() {
      session = next;
      recorded = false;
      resultReady = false;
      practiceInput = false;
      practiceAction = false;
      earned = 0;
      freeHints = 3;
      ticks = 0;
      paused = p.info.live;
      busy = false;
      elapsed = Duration.zero;
      watch.reset();
      if (paused) {
        watch.stop();
      } else {
        watch.start();
      }
    });
    _syncMusic();
    _save();
  }

  bool get _logicDifficulty => const {'memory', 'pipe', 'sliding', 'maze', 'rotating_maze', 'lights'}.contains(p.info.id);
  List<int> get _availableModes {
    if (_logicDifficulty) return [0, 1, 2];
    if (p.info.id == 'mahjong') return [1, 2, 3];
    if (p.info.id == 'solitaire') return [0, 1, 2];
    if (p is SortPuzzle) return [0, 1, 2];
    if (const {'brick_breaker', 'pinball'}.contains(p.info.id)) return [1, 2, 3];
    return List.generate(14, (i) => i);
  }

  String _modeLabel(int difficulty) {
    if (_logicDifficulty) return t(['easy', 'normal', 'hard'][difficulty.clamp(0, 2).toInt()]);
    if (p.info.id == 'mahjong') return t(difficulty >= 3 ? 'threeLayers' : difficulty >= 2 ? 'twoLayers' : 'oneLayer');
    if (p.info.id == 'solitaire') return t(difficulty >= 2 ? 'pyramidMode' : difficulty == 0 ? 'relaxedMode' : 'normal');
    if (p is SortPuzzle) return '${t(['easy', 'normal', 'hard'][difficulty.clamp(0, 2).toInt()])} · ${difficulty == 0 ? 3 : difficulty >= 2 ? 6 : 4}';
    if (const {'brick_breaker', 'pinball'}.contains(p.info.id)) return '${t('stageMode')} $difficulty';
    return difficulty == 3
        ? t('endlessMode')
        : difficulty >= 4
        ? '${t('stageMode')} ${difficulty - 3}'
        : t(['easy', 'normal', 'hard'][difficulty.clamp(0, 2).toInt()]);
  }

  Future<void> _chooseMatchMode() async {
    if (busy || networkGame || session.daily != null) return;
    final wasPaused = paused;
    if (!p.ended && !paused) _togglePause();
    final choice = await showDialog<int>(
      context: context,
      builder: (c) => SimpleDialog(
        title: Text(t('difficulty')),
        children: [
          for (final i in _availableModes)
            SimpleDialogOption(
              onPressed: widget.practice || s.stageUnlocked(p.info.id, i) ? () => Navigator.pop(c, i) : null,
              child: Row(children: [
                Expanded(child: Text(_modeLabel(i))),
                if (s.stageCleared(p.info.id, i)) const Icon(Icons.check_circle_outline_rounded)
                else if (!widget.practice && !s.stageUnlocked(p.info.id, i)) const Icon(Icons.lock_outline_rounded),
              ]),
            ),
        ],
      ),
    );
    if (!mounted) return;
    if (!wasPaused && paused && !p.ended && foreground) _togglePause();
    if (choice != null && choice != session.difficulty) {
      await _restart(finished: p.ended, difficulty: choice);
    }
  }

  Future<void> _requestReviewIfEligible() async {
    if (s.reviewRequested.value || s.total.value < 20 || networkGame) return;
    s.reviewRequested.value = true;
    await s.setting('reviewRequested', 'true');
    if (!mounted || !foreground || ads.overlay.value) return;
    try {
      await const MethodChannel('puzmori/support').invokeMethod<void>('requestReview');
    } on PlatformException {
      // The store controls availability and display frequency.
    } on MissingPluginException {
      // No review prompt on unsupported platforms.
    }
  }

  Future<void> _copyResult() async {
    final text = 'Puzmori · ${p.info.name(s.language.value)}\n'
        '${t('score')}: ${p.score} · ${t('moves')}: ${p.moves}\n'
        'https://wonjongseo.github.io/puzmori/';
    try {
      var opened = false;
      try {
        opened = await const MethodChannel('puzmori/support').invokeMethod<bool>('shareResult', {'text': text}) ?? false;
      } on PlatformException {
        // Clipboard remains available if sharing is unsupported.
      } on MissingPluginException {
        // Clipboard remains available if sharing is unsupported.
      }
      if (opened) return;
      await Clipboard.setData(ClipboardData(text: text));
      _message(t('resultCopied'));
    } on PlatformException {
      _message(t('supportCopyFailed'));
    } on MissingPluginException {
      _message(t('supportCopyFailed'));
    }
  }

  Future<void> _leave() async {
    if (busy) return;
    if (networkGame) {
      await widget.onLeaveMatch?.call();
      return;
    }
    setState(() => busy = true);
    watch.stop();
    _musicRequested = false;
    unawaited(GameFeedback.stop());
    if (!widget.practice) {
      if (p.ended) {
        await ads.transition();
      } else {
        await s.save(session);
      }
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    timer?.cancel();
    room?.removeListener(_networkChanged);
    _audioWorker?.dispose();
    effects.dispose();
    unawaited(GameFeedback.stop());
    watch.stop();
    WidgetsBinding.instance.removeObserver(this);
    _save();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !busy && !networkGame,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && !p.ended) _save();
        if (!didPop && networkGame && !busy) unawaited(_leave());
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            onPressed: busy ? null : _leave,
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          title: Text(
            p.info.name(s.language.value),
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          actions: [
            if (!networkGame) ...[
              IconButton(
                onPressed: busy ? null : _help,
                icon: const Icon(Icons.help_outline_rounded),
                tooltip: t('help'),
              ),
              IconButton(
                onPressed: busy || p.ended ? null : _togglePause,
                icon: Icon(
                  paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                ),
                tooltip: t('pause'),
              ),
              IconButton(
                onPressed: busy || p.ended ? null : () => _restart(),
                icon: const Icon(Icons.refresh_rounded),
                tooltip: t('restart'),
              ),
            ],
          ],
        ),
        body: SafeArea(
          top: false,
          child: LayoutBuilder(
            builder: (context, box) => Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 22),
                  child: Column(
                    children: [
                      if (networkGame) _matchHeader(),
                      if (widget.practice)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              children: [
                                Text(t('practiceNote'), style: const TextStyle(fontWeight: FontWeight.w800)),
                                const SizedBox(height: 6),
                                Text(guideTips[p.info.id]?[s.language.value] ?? p.info.help(s.language.value)),
                                const SizedBox(height: 8),
                                _practiceStep('practiceInput', practiceInput),
                                _practiceStep('practiceAction', practiceAction),
                                _practiceStep('practiceComplete', p.won),
                                LinearProgressIndicator(value: ((practiceInput ? 1 : 0) + (practiceAction ? 1 : 0) + (p.won ? 1 : 0)) / 3),
                              ],
                            ),
                          ),
                        ),
                      if (!networkGame && session.daily == null && (_logicDifficulty || p.info.id == 'match3' || p.info.id == 'mahjong' || p is SortPuzzle || p.info.id == 'solitaire' || const {'brick_breaker', 'pinball'}.contains(p.info.id)))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: OutlinedButton.icon(
                            onPressed: busy ? null : _chooseMatchMode,
                            icon: const Icon(Icons.tune_rounded),
                            label: Text(_modeLabel(session.difficulty)),
                          ),
                        ),
                      Row(
                        children: [
                          Expanded(
                            child: _metric(
                              t('score'),
                              '${p.score}',
                              Icons.auto_awesome_rounded,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _metric(
                              t('moves'),
                              '${p.moves}',
                              Icons.swap_horiz_rounded,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _metric(
                              t('time'),
                              '${session.seconds ~/ 60}:${(session.seconds % 60).toString().padLeft(2, '0')}',
                              Icons.schedule_rounded,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (p is FruitPuzzle)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(t('goal')),
                            const SizedBox(width: 8),
                            const GardenArt(kind: 9, size: 44),
                            const Text('10'),
                          ],
                        )
                      else if (p.objective.isNotEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            vertical: 10,
                            horizontal: 14,
                          ),
                          decoration: BoxDecoration(
                            color: color.primary.withValues(alpha: .12),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            p.objective == 'P1' || p.objective == 'P2'
                                ? '${t('player')} ${p.turn}'
                                : '${t('goal')}  ${p.objective}',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: color.primary,
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1,
                            ),
                          ),
                        ),
                      if (p is FruitPuzzle)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(t('nextFruit')),
                            const SizedBox(width: 8),
                            GardenArt(kind: p.meta[0] - 1, size: 40),
                          ],
                        )
                      else if (p is TrioPuzzle)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Text(
                                t('tray'),
                                textAlign: TextAlign.center,
                              ),
                            ),
                            for (var index = 0; index < 7; index++)
                              Container(
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 2,
                                ),
                                width: 27,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: color.surface,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.white24),
                                ),
                                child: index < p.aux.length
                                    ? GardenArt(
                                        kind: p.aux[index] - 1,
                                        size: 28,
                                      )
                                    : null,
                              ),
                            const SizedBox(width: 6),
                          ],
                        )
                      else if (p.detail.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            p.detail == '● GO!'
                                ? '● ${t('go')}'
                                : p is MatchPuzzle
                                ? ((p as MatchPuzzle).endless ? t('endlessMode') : '${t('movesLeft')}: ${math.max(0, (p as MatchPuzzle).moveLimit - p.moves)}')
                                : p.detail,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      const SizedBox(height: 12),
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          AbsorbPointer(
                            absorbing: !_canInteract,
                            child: Semantics(
                              label: p.info.name(s.language.value),
                              child: LayoutBuilder(
                                builder: (context, c) {
                                  final maxWidth = math.min(
                                    c.maxWidth,
                                    math.max(
                                      200.0,
                                      math.min(
                                        560.0,
                                        box.maxHeight * .60 * p.cols / p.rows,
                                      ),
                                    ),
                                  );
                                  return SizedBox(
                                    width: maxWidth,
                                    child: _board(),
                                  );
                                },
                              ),
                            ),
                          ),
                          if (paused && !p.ended)
                            Positioned.fill(
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Theme.of(context)
                                      .scaffoldBackgroundColor
                                      .withValues(alpha: .92),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const GardenArt(kind: 2, size: 64),
                                      const SizedBox(height: 12),
                                      Text(
                                        t(p.info.live ? 'ready' : 'pause'),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 23,
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      FilledButton.icon(
                                        onPressed: busy ? null : _togglePause,
                                        icon: const Icon(
                                          Icons.play_arrow_rounded,
                                        ),
                                        label: Text(t('play')),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          Positioned.fill(
                            child: IgnorePointer(
                              child: AnimatedBuilder(
                                animation: effects,
                                builder: (context, _) {
                                  final v = effects.value;
                                  if (v <= 0 || v >= 1) {
                                    return const SizedBox.shrink();
                                  }
                                  return Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      Positioned.fill(
                                        child: CustomPaint(
                                          painter: GardenBurstPainter(
                                            v,
                                            celebrate,
                                          ),
                                        ),
                                      ),
                                      if (scoreDelta > 0)
                                        Transform.translate(
                                          offset: Offset(0, -60 * v),
                                          child: Opacity(
                                            opacity: (1 - v)
                                                .clamp(0.0, 1.0)
                                                .toDouble(),
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 15,
                                                    vertical: 7,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: color.primary,
                                                borderRadius:
                                                    BorderRadius.circular(24),
                                              ),
                                              child: Text(
                                                '+$scoreDelta',
                                                style: TextStyle(
                                                  color: color.onPrimary,
                                                  fontSize: 25,
                                                  fontWeight: FontWeight.w900,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  );
                                },
                              ),
                            ),
                          ),
                          if (busy)
                            const Center(child: CircularProgressIndicator()),
                        ],
                      ),
                      const SizedBox(height: 14),
                      if (!p.ended) ...[
                        if (_canSwipe)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.swipe_rounded,
                                  color: color.primary,
                                  size: 23,
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    t(_swipeHint),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: color.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (p.numbered)
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final compact = constraints.maxWidth < 9 * 48 + 8 * 4;
                              final keys = [
                                for (var n = 1; n <= 9; n++)
                                  _key('$n', () => _interact(() => p.action(n)), numeric: true),
                              ];
                              return Column(
                                children: [
                                  if (compact)
                                    Row(
                                      children: [
                                        for (var i = 0; i < keys.length; i++) ...[
                                          if (i > 0) const SizedBox(width: 3),
                                          Expanded(child: keys[i]),
                                        ],
                                      ],
                                    )
                                  else
                                    Wrap(spacing: 4, children: keys),
                                  const SizedBox(height: 6),
                                  _key('⌫', () => _interact(() => p.action(0))),
                                ],
                              );
                            },
                          ),
                        if (p.buttons.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 5,
                              alignment: WrapAlignment.center,
                              children: [
                                for (final k in p.buttons)
                                  _key(
                                    p is MatchPuzzle && k.code == -99 ? t('finishRun') : k.text,
                                    () => _interact(() => p.action(k.code)),
                                  ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (!networkGame && p.canUndo)
                              FilledButton.tonalIcon(
                                onPressed: paused || busy
                                    ? null
                                    : () => _interact(() => p.undo()),
                                icon: const Icon(Icons.undo_rounded),
                                label: Text(t('undo')),
                              ),
                            if (!networkGame && p.canHint)
                              Flexible(
                                child: Obx(
                                  () => FilledButton.tonalIcon(
                                    onPressed: paused || busy ? null : _hint,
                                    icon: Icon(
                                      (freeHints > 0 || ads.adFree.value || widget.practice)
                                          ? Icons.lightbulb_outline
                                          : Icons.ondemand_video,
                                    ),
                                    label: Text(
                                      (freeHints > 0 || ads.adFree.value || widget.practice)
                                          ? '${t('hint')} ($freeHints)'
                                          : ads.rewardReady.value
                                          ? t('adHint')
                                          : t('hint'),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const Divider(),
                        if (!networkGame)
                          FilledButton.tonalIcon(
                            onPressed: busy ? null : _help,
                            icon: const Icon(Icons.menu_book_rounded),
                            label: Text(t('help')),
                          ),
                        Text(
                          p.info.help(s.language.value),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white70,
                            height: 1.4,
                          ),
                        ),
                      ] else if (networkGame)
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(t('mpWaitOthers')),
                        )
                      else if (resultReady)
                        _result(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _practiceStep(String key, bool complete) => Row(
    children: [
      Icon(complete ? Icons.check_circle_rounded : Icons.radio_button_unchecked, size: 18),
      const SizedBox(width: 8),
      Expanded(child: Text(t(key), style: Theme.of(context).textTheme.bodySmall)),
    ],
  );

  Widget _matchHeader() {
    final m = room!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Text(
                m.isParty
                    ? '${t('mpParty')}  ${m.round + 1}/${m.schedule.length}'
                    : t('mpMatch'),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                '${m.seconds}s  ·  ${m.sharedBoard ? (m.myTurn ? t('mpYourTurn') : t('mpTheirTurn')) : t('mpRace')}',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final player in m.players)
                    Chip(
                      label: Text(
                        '${player.name}${player.id == m.localId ? " • ${t('mpYou')}" : ""}  ${m.sharedBoard ? "P${m.players.indexOf(player) + 1}" : player.score}',
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _metric(String title, String value, IconData icon) => Container(
    height: 65,
    padding: const EdgeInsets.all(8),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            height: 1.0,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 5),
        FittedBox(
          child: Row(
            children: [
              Icon(icon, size: 12, color: Colors.white60),
              const SizedBox(width: 3),
              Text(
                title,
                style: const TextStyle(fontSize: 11, color: Colors.white60),
              ),
            ],
          ),
        ),
      ],
    ),
  );
  Widget _fruitBoard(FruitPuzzle fruitGame) {
    return AspectRatio(
      aspectRatio: FruitPuzzle.fieldWidth / FruitPuzzle.fieldHeight,
      child: LayoutBuilder(
        builder: (context, c) {
          void drop(Offset point) {
            if (fruitAim != null) setState(() => fruitAim = null);
            if (fruitGame.meta[1] > 0) return;
            _interact(
              () => fruitGame.drop(
                (point.dx / c.maxWidth).clamp(0.0, 1.0).toDouble(),
              ),
              cue: GameCue.drop,
            );
          }

          return BoardSwipeSurface(
            key: const ValueKey('gesture-board'),
            onDrag: (_, end, _) {
              if (_canInteract) {
                setState(
                  () => fruitAim = (end.dx / c.maxWidth)
                      .clamp(0.0, 1.0)
                      .toDouble(),
                );
              }
            },
            onSwipe: (_, end, _) => drop(end),
            onCancel: () {
              if (fruitAim != null && mounted) setState(() => fruitAim = null);
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) => drop(d.localPosition),
              child: Semantics(
                label: fruitGame.info.help(s.language.value),
                child: CustomPaint(
                  painter: _FruitPainter(
                    List.of(fruitGame.aux),
                    fruitGame.meta[1],
                    fruitGame.meta[2],
                    aim: fruitAim,
                    nextKind: fruitGame.meta[0],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _hexBoard() {
    return LayoutBuilder(
      builder: (context, c) {
        final width = c.maxWidth / (p.cols + .5), height = width * .96;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var r = 0; r < p.rows; r++)
              Padding(
                padding: EdgeInsets.only(
                  left: r.isOdd ? width / 2 : 0,
                  right: r.isEven ? width / 2 : 0,
                ),
                child: Row(
                  children: [
                    for (var col = 0; col < p.cols; col++)
                      SizedBox(
                        width: width,
                        height: height,
                        child: ClipPath(
                          clipper: _HexClipper(),
                          child: _tile(r * p.cols + col, width),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _tangramBoard(TangramPuzzle game) => Column(
    children: [
      if (game.selected >= 0)
        SizedBox(
          height: 68,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('${t('piece')} ${game.selected + 1}'),
              const SizedBox(width: 12),
              Draggable<int>(
                data: game.selected,
                maxSimultaneousDrags: _canInteract ? 1 : 0,
                dragAnchorStrategy: pointerDragAnchorStrategy,
                feedback: SizedBox.square(
                  dimension: 60,
                  child: CustomPaint(painter: _TangramPreview(game.piece(game.selected), gardenColors[game.selected])),
                ),
                child: SizedBox.square(
                  dimension: 60,
                  child: CustomPaint(painter: _TangramPreview(game.piece(game.selected), gardenColors[game.selected])),
                ),
              ),
            ],
          ),
        ),
      AspectRatio(
        aspectRatio: 1,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(painter: _TangramPainter(game, Theme.of(context).colorScheme)),
            GridView.builder(
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: game.cols),
              itemCount: game.size,
              itemBuilder: (context, i) => Semantics(
                button: true,
                label: '${i ~/ game.cols + 1}, ${i % game.cols + 1}',
                child: DragTarget<int>(
                  onWillAcceptWithDetails: (details) => _canInteract && details.data == game.selected,
                  onAcceptWithDetails: (_) => _tapCell(i),
                  builder: (context, candidates, rejected) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _tapCell(i),
                    child: ColoredBox(color: candidates.isEmpty ? Colors.transparent : Theme.of(context).colorScheme.primary.withValues(alpha: .22)),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _paddleBoard(LivePuzzle game) => LayoutBuilder(
    builder: (context, c) {
      final cell = c.maxWidth / game.cols;
      return _swipeGrid(cell, SizedBox(
        width: c.maxWidth,
        height: cell * game.rows,
        child: Semantics(
          label: '${t('score')} ${game.score} · ♥ ${game.lives}',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (event) => _interact(() => game.steerPaddle(event.localPosition.dx / cell)),
            child: RepaintBoundary(child: CustomPaint(
              painter: _PaddlePainter(game, Theme.of(context).colorScheme),
              size: Size(c.maxWidth, cell * game.rows),
            )),
          ),
        ),
      ));
    },
  );

  Widget _board() {
    final game = p;
    if (game is LivePuzzle && game.paddleGame) return _paddleBoard(game);
    if (p is TangramPuzzle) return _tangramBoard(p as TangramPuzzle);
    if (p is FruitPuzzle) return _fruitBoard(p as FruitPuzzle);
    if (p.isHex) return _hexBoard();
    final rows = p.rowClues, cols = p.colClues;
    final showRows = rows.length == p.rows, showCols = cols.length == p.cols;
    final inset = showRows ? 40.0 : 0.0;
    return LayoutBuilder(
      builder: (context, c) {
        final width = c.maxWidth - inset, cell = width / p.cols;
        final height = cell * p.rows;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showCols)
              Row(
                children: [
                  if (showRows) SizedBox(width: inset),
                  for (var i = 0; i < p.cols; i++)
                    SizedBox(
                      width: cell,
                      height: 52,
                      child: Center(
                        child: Text(
                          cols[i],
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: math.min(12, cell * .3),
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showRows)
                  SizedBox(
                    width: inset,
                    child: Column(
                      children: [
                        for (var r = 0; r < p.rows; r++)
                          SizedBox(
                            height: cell,
                            child: Center(
                              child: Text(
                                rows[r],
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                SizedBox(
                  width: width,
                  height: height,
                  child: _swipeGrid(
                    cell,
                    RepaintBoundary(
                      child: p is NumberMerge
                          ? _numberBoard(p as NumberMerge, cell)
                          : GridView.builder(
                              padding: EdgeInsets.zero,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: p.size,
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: p.cols,
                                  ),
                              itemBuilder: (c, i) => _tile(i, cell),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _tile(int i, double cell) {
    final tone = p.tone(i).clamp(0, _tones.length - 1).toInt(),
        label = p.label(i),
        selected = p.highlighted(i);
    final fg = tone == 0 || tone == 7 ? Colors.white : const Color(0xff142b24);
    final sudoku = p.info.id == 'sudoku';
    final spacing = sudoku
        ? EdgeInsets.only(
            top: i ~/ p.cols % 3 == 0 ? 2 : 0.6,
            left: i % p.cols % 3 == 0 ? 2 : 0.6,
            right: i % p.cols == 8 ? 2 : .6,
            bottom: i ~/ p.cols == 8 ? 2 : .6,
          )
        : const EdgeInsets.all(1.6);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final match = p is MatchPuzzle;
    final visualSymbol = symbols.indexOf(label.replaceAll(RegExp('[²³✦✹]'), ''));
    final cute =
        (p.info.id == 'match3' ||
            p.info.id == 'memory' ||
            p.info.id == 'triple_tile' ||
            p.info.id == 'mahjong' ||
            p.info.id == 'water_sort') &&
        visualSymbol > 0;
    final tileHeight = p is PairPuzzle && p.info.id == 'mahjong' ? (p as PairPuzzle).height(i) : 0;
    final mechanical = p.info.id == 'nuts_bolts' || p.info.id == 'ring_sort' || p.info.id == 'ball_sort';
    final baseChild = mechanical && p.b[i] > 0
        ? CustomPaint(painter: _SortPiecePainter(p.info.id, _tones[tone]), size: Size.square(cell * .85))
        : cute
        ? Stack(alignment: Alignment.center, children: [
            GardenArt(kind: visualSymbol - 1, size: cell * .86),
            if (tileHeight > 1 || (label.startsWith('✦') || label.startsWith('✹'))) Positioned(top: 0, right: 0, child: Text(tileHeight > 1 ? '$tileHeight' : label.substring(0, 1), style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white))),
          ])
        : Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.clip,
            style: TextStyle(
              fontSize: math.min(
                28,
                cell *
                    (label.length > 3
                        ? .29
                        : label.length > 2
                        ? .33
                        : .57),
              ),
              height: 1,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          );
    final numberedColor = s.highContrast.value && tone > 0 && label.isNotEmpty &&
        (p is SortPuzzle || const {'match3', 'memory', 'triple_tile', 'mahjong'}.contains(p.info.id));
    final child = numberedColor ? Stack(
      fit: StackFit.expand,
      children: [
        Center(child: baseChild),
        Positioned(
          top: 0,
          right: 0,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(4)),
            child: Text('$tone', style: TextStyle(color: Colors.white, fontSize: math.min(12, cell * .3), fontWeight: FontWeight.w900)),
          ),
        ),
      ],
    ) : baseChild;
    final visual = p.info.live || reduceMotion
        ? child
        : AnimatedSwitcher(
            duration: Duration(milliseconds: match ? 280 : 180),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInQuad,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: match
                  ? SlideTransition(
                      position: Tween(
                        begin: const Offset(0, -.72),
                        end: Offset.zero,
                      ).animate(animation),
                      child: ScaleTransition(
                        scale: Tween(begin: .66, end: 1.0).animate(animation),
                        child: child,
                      ),
                    )
                  : ScaleTransition(
                      scale: Tween(begin: .65, end: 1.0).animate(animation),
                      child: child,
                    ),
            ),
            child: KeyedSubtree(
              key: ValueKey((label, tone, tileVersions[i] ?? 0)),
              child: child,
            ),
          );
    final tile = AnimatedContainer(
      duration: Duration(
        milliseconds: reduceMotion
            ? 0
            : p.info.live
            ? 45
            : 150,
      ),
      curve: Curves.easeOutCubic,
      margin: spacing,
      decoration: BoxDecoration(
        color: cute
            ? Color.lerp(_tones[tone], const Color(0xff2b4339), .74)
            : _tones[tone],
        borderRadius: BorderRadius.circular(math.min(10, cell * .18)),
        border: Border.all(
          color: selected
              ? Colors.white
              : Colors.white.withValues(alpha: s.highContrast.value ? .85 : tone == 0 ? .05 : .12),
          width: selected ? 2.3 : s.highContrast.value ? 1.6 : tileHeight > 1 ? 1.8 : 1,
        ),
        boxShadow: selected
            ? [
                BoxShadow(
                  color: _tones[tone].withValues(alpha: .45),
                  blurRadius: 8,
                ),
              ]
            : null,
      ),
      child: ClipRect(
        child: Center(
          child: AnimatedScale(
            duration: Duration(milliseconds: reduceMotion ? 0 : 140),
            scale: selected ? .84 : 1,
            child: Padding(padding: const EdgeInsets.all(2), child: visual),
          ),
        ),
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      label: '${i ~/ p.cols + 1}, ${i % p.cols + 1}, $label${numberedColor ? ', $tone' : ''}',
      child: InkWell(
        onTap: () => _tapCell(i),
        onLongPress: () => _tapCell(i, hold: true),
        borderRadius: BorderRadius.circular(8),
        child: tile,
      ),
    );
  }

  Widget _key(String label, VoidCallback onTap, {bool numeric = false}) =>
      _GameControlKey(
        label: label,
        numeric: numeric,
        onPressed: _canInteract ? onTap : null,
      );
  Widget _result() => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          SizedBox(
            width: 100,
            height: 100,
            child: GardenHero(kind: p.won ? 5 : 2, celebrate: p.won),
          ),
          const SizedBox(height: 10),
          Text(
            t(
              p.status == 3
                  ? 'draw'
                  : p.won
                  ? 'win'
                  : 'loss',
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
          ),
          if (p.won && p.info.twoPlayers) Text('${t('winner')}: P${p.turn}'),
          const SizedBox(height: 7),
          Text(widget.practice ? t('practiceNote') : '+$earned XP   ·   ${t('best')} ${s.records[p.info.id]?['best'] ?? p.score}'),
          const SizedBox(height: 15),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: busy ? null : () => _restart(finished: true),
              child: Text(t('again')),
            ),
          ),
          if (p.won && ((p is MatchPuzzle && (p as MatchPuzzle).stage > 0 && (p as MatchPuzzle).stage < 10) || (const {'brick_breaker', 'pinball'}.contains(p.info.id) && session.difficulty < 3)))
            FilledButton.tonalIcon(
              onPressed: busy ? null : () => _restart(finished: true, difficulty: session.difficulty + 1),
              icon: const Icon(Icons.arrow_forward_rounded),
              label: Text(t('nextStage')),
            ),
          OutlinedButton.icon(
            onPressed: busy ? null : _copyResult,
            icon: const Icon(Icons.share_rounded),
            label: Text(t('shareResult')),
          ),
          TextButton(onPressed: busy ? null : _leave, child: Text(t('back'))),
        ],
      ),
    ),
  );
}

Path _polygonPath(List<(int, int)> points, double unit, Offset origin) {
  final path = Path();
  for (var i = 0; i < points.length; i++) {
    final point = origin + Offset(points[i].$1 * unit, points[i].$2 * unit);
    if (i == 0) {
      path.moveTo(point.dx, point.dy);
    } else {
      path.lineTo(point.dx, point.dy);
    }
  }
  return path..close();
}

class _SortPiecePainter extends CustomPainter {
  const _SortPiecePainter(this.id, this.color);
  final String id;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.shortestSide * .42;
    final paint = Paint()..isAntiAlias = true;
    if (id == 'nuts_bolts') {
      final path = Path();
      for (var i = 0; i < 6; i++) {
        final a = math.pi / 3 * i - math.pi / 6;
        final q = c + Offset(math.cos(a) * r, math.sin(a) * r);
        if (i == 0) path.moveTo(q.dx, q.dy); else path.lineTo(q.dx, q.dy);
      }
      path.close();
      canvas.drawPath(path, paint..color = const Color(0xff354448));
      canvas.drawPath(path.shift(Offset(0, -r * .12)), paint..color = color);
      canvas.drawCircle(c.translate(0, -r * .12), r * .45, paint..color = const Color(0xff172927));
      canvas.drawCircle(c.translate(0, -r * .12), r * .28, paint..color = const Color(0xff7c8e89));
    } else if (id == 'ring_sort') {
      canvas.drawOval(Rect.fromCenter(center: c.translate(0, r * .16), width: 2 * r, height: 1.35 * r), paint..color = const Color(0xff283d39));
      canvas.drawOval(Rect.fromCenter(center: c, width: 2 * r, height: 1.35 * r), paint..color = color);
      canvas.drawOval(Rect.fromCenter(center: c, width: r, height: .62 * r), paint..color = const Color(0xff172927));
    } else {
      canvas.drawCircle(c, r, paint..shader = RadialGradient(center: const Alignment(-.35, -.35), colors: [Colors.white, color, const Color(0xff263a36)], stops: const [0, .45, 1]).createShader(Rect.fromCircle(center: c, radius: r)));
    }
  }
  @override
  bool shouldRepaint(covariant _SortPiecePainter oldDelegate) => oldDelegate.id != id || oldDelegate.color != color;
}

class _PaddlePainter extends CustomPainter {
  const _PaddlePainter(this.game, this.colors);
  final LivePuzzle game;
  final ColorScheme colors;
  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / game.cols;
    final paint = Paint()..isAntiAlias = true;
    final field = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(14));
    canvas.drawRRect(field, paint..color = const Color(0xff142b32));
    canvas.save();
    canvas.clipRRect(field);
    for (var i = 0; i < game.size; i++) {
      final type = game.aux[i];
      if (type == 0) continue;
      final center = Offset((i % game.cols + .5) * cell, (i ~/ game.cols + .5) * cell);
      final color = gardenColors[(type + i ~/ game.cols) % gardenColors.length];
      if (game.info.id == 'pinball') {
        canvas.drawCircle(center, cell * .43, paint..color = color);
        canvas.drawCircle(center, cell * .29, paint..color = const Color(0xff27383b));
        canvas.drawCircle(center, cell * .14, paint..color = color);
      } else {
        final rect = Rect.fromCenter(center: center, width: cell * .91, height: cell * .85);
        canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(cell * .14)), paint..color = color);
        canvas.drawRRect(RRect.fromRectAndRadius(rect.deflate(cell * .09), Radius.circular(cell * .1)),
          paint..color = Colors.white.withValues(alpha: .22));
        if (type >= 2) {
          final label = type == 2 ? 'Ⅱ' : type == 3 ? '↔' : '♥';
          final text = TextPainter(text: TextSpan(text: label, style: TextStyle(fontSize: cell * .42, color: const Color(0xff183029), fontWeight: FontWeight.w900)), textDirection: TextDirection.ltr)..layout();
          text.paint(canvas, center - Offset(text.width / 2, text.height / 2));
        }
      }
    }
    final y = (game.rows - 1) * cell;
    final half = (game.paddleHalfWidth + .5) * cell;
    final paddle = Rect.fromLTRB(game.paddleX * cell - half, y, game.paddleX * cell + half, y + cell * .36);
    canvas.drawRRect(RRect.fromRectAndRadius(paddle, Radius.circular(cell * .18)), paint..color = colors.primary);
    final ball = Offset(game.ballX * cell, game.ballY * cell);
    canvas.drawCircle(ball, cell * .23, paint..color = colors.primary.withValues(alpha: .20));
    canvas.drawCircle(ball, cell * .16, paint..color = Colors.white);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PaddlePainter oldDelegate) => true;
}

class _TangramPreview extends CustomPainter {
  const _TangramPreview(this.points, this.color);
  final List<(int, int)> points;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final w = points.map((p) => p.$1).reduce(math.max);
    final h = points.map((p) => p.$2).reduce(math.max);
    final unit = math.min(size.width / math.max(1, w), size.height / math.max(1, h)) * .9;
    canvas.drawPath(_polygonPath(points, unit,
      Offset((size.width - w * unit) / 2, (size.height - h * unit) / 2)),
      Paint()..color = color);
  }
  @override
  bool shouldRepaint(covariant _TangramPreview oldDelegate) => true;
}

class _TangramPainter extends CustomPainter {
  const _TangramPainter(this.game, this.colors);
  final TangramPuzzle game;
  final ColorScheme colors;
  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / game.cols;
    final paint = Paint();
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12)),
      paint..color = colors.surfaceContainerHighest);
    for (var i = 0; i < game.size; i++) {
      final x = i % game.cols * unit, y = i ~/ game.cols * unit;
      final corners = [Offset(x, y), Offset(x + unit, y),
        Offset(x + unit, y + unit), Offset(x, y + unit)];
      final center = Offset(x + unit / 2, y + unit / 2);
      for (var side = 0; side < 4; side++) {
        if ((game.target[i] & (1 << side)) == 0) continue;
        final path = Path()..moveTo(corners[side].dx, corners[side].dy)
          ..lineTo(corners[(side + 1) % 4].dx, corners[(side + 1) % 4].dy)
          ..lineTo(center.dx, center.dy)..close();
        canvas.drawPath(path, paint..color = colors.primary.withValues(alpha: .24));
      }
    }
    for (var i = 0; i < 7; i++) {
      final points = game.positioned(i);
      if (points.isEmpty) continue;
      final path = _polygonPath(points, unit, Offset.zero);
      canvas.drawPath(path, paint..color = gardenColors[i]..style = PaintingStyle.fill);
      canvas.drawPath(path, paint..color = colors.surface..style = PaintingStyle.stroke..strokeWidth = 1.5);
      paint.style = PaintingStyle.fill;
    }
    for (var i = 0; i <= game.rows; i++) {
      canvas.drawLine(Offset(0, i * unit), Offset(size.width, i * unit),
        paint..color = colors.onSurface.withValues(alpha: .12)..strokeWidth = .7);
      canvas.drawLine(Offset(i * unit, 0), Offset(i * unit, size.height), paint);
    }
  }
  @override
  bool shouldRepaint(covariant _TangramPainter oldDelegate) => true;
}

class _HexClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..moveTo(s.width / 2, 0)
    ..lineTo(s.width, s.height / 4)
    ..lineTo(s.width, s.height * 3 / 4)
    ..lineTo(s.width / 2, s.height)
    ..lineTo(0, s.height * 3 / 4)
    ..lineTo(0, s.height / 4)
    ..close();
  @override
  bool shouldReclip(covariant _HexClipper oldClipper) => false;
}

class _FruitPainter extends CustomPainter {
  _FruitPainter(
    this.bodies,
    this.cooldown,
    this.danger, {
    this.aim,
    required this.nextKind,
  });
  final List<int> bodies;
  final int cooldown, danger, nextKind;
  final double? aim;
  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / FruitPuzzle.fieldWidth;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(22)),
      Paint()..color = const Color(0xff243c31),
    );
    final line = Paint()
      ..color = (danger > 20
          ? const Color(0xffff9fae)
          : const Color(0xff829f8d))
      ..strokeWidth = 1.4;
    for (var x = 10.0; x < size.width - 10; x += 13) {
      canvas.drawLine(Offset(x, 160 * scale), Offset(x + 6, 160 * scale), line);
    }
    if (aim != null) {
      final radius = FruitPuzzle.radius(nextKind) * scale;
      final x = (aim! * size.width)
          .clamp(radius, size.width - radius)
          .toDouble();
      final guide = Paint()
        ..color = const Color(0x99ffffff)
        ..strokeWidth = 1.5;
      for (var y = radius * 2; y < size.height - 8; y += 14) {
        canvas.drawLine(Offset(x, y), Offset(x, y + 6), guide);
      }
      drawGardenFriend(
        canvas,
        Offset(x, radius + 4),
        radius * .8,
        nextKind - 1,
      );
    }
    for (var i = 0; i < bodies.length; i += 5) {
      final kind = bodies[i], r = FruitPuzzle.radius(kind) * scale;
      final center = Offset(bodies[i + 1] * scale, bodies[i + 2] * scale);
      final color = _tones[(kind - 1) % 8 + 1];
      canvas.drawCircle(
        center.translate(0, 3),
        r,
        Paint()..color = const Color(0x55000000),
      );
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Color.lerp(color, Colors.white, .55)!,
              color,
              const Color(0xff486057),
            ],
            stops: const [0, .75, 1],
            center: const Alignment(-.35, -.5),
          ).createShader(Rect.fromCircle(center: center, radius: r)),
      );
      drawGardenFriend(canvas, center, r * .79, kind - 1);
    }
  }

  @override
  bool shouldRepaint(covariant _FruitPainter oldDelegate) => true;
}


/// Shared, theme-aware game action surface. Game rules remain in Puzzle.
class _GameControlKey extends StatefulWidget {
  const _GameControlKey({
    required this.label,
    required this.numeric,
    required this.onPressed,
  });

  final String label;
  final bool numeric;
  final VoidCallback? onPressed;

  @override
  State<_GameControlKey> createState() => _GameControlKeyState();
}

class _GameControlKeyState extends State<_GameControlKey> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = widget.onPressed != null;
    final erase = widget.label == '⌫';
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return AnimatedScale(
      scale: enabled && _pressed && !reduceMotion ? .94 : 1,
      duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 90),
      child: Material(
        color: enabled
            ? Color.alphaBlend(scheme.primary.withValues(alpha: .10), scheme.surface)
            : scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: scheme.primary.withValues(alpha: enabled ? .24 : .08),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onPressed,
          onHighlightChanged: (value) {
            if (mounted) setState(() => _pressed = value);
          },
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: 48,
              minWidth: widget.numeric ? 0 : 48,
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: widget.numeric ? 2 : 14),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: erase
                    ? Text(
                        widget.label,
                        style: TextStyle(
                          color: enabled ? scheme.primary : scheme.onSurface.withValues(alpha: .38),
                          fontSize: 21,
                        ),
                      )
                    : Text(
                        widget.label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: enabled ? scheme.primary : scheme.onSurface.withValues(alpha: .38),
                          fontSize: widget.numeric ? 20 : 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
