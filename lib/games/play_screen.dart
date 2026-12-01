import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../core/ads.dart';
import '../core/feedback.dart';
import '../core/garden_art.dart';
import '../core/store.dart';
import '../core/text.dart';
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
  });
  final Session session;
  final PlayerStore store;
  final Ads ads;
  @override
  State<PlayScreen> createState() => _PlayScreenState();
}

class _PlayScreenState extends State<PlayScreen> with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late Session session;
  Puzzle get p => session.puzzle;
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
  int get freeHints => session.hints;
  set freeHints(int v) => session.hints = v;
  Duration elapsed = Duration.zero;
  final Stopwatch watch = Stopwatch();
  late final AnimationController effects;
  int scoreDelta = 0;
  bool celebrate = false;
  int tileEpoch = 0;
  final tileVersions = <int, int>{};
  double swipeDelta = 0;

  void _cue(GameCue cue) {
    if (!foreground || ads.overlay.value) return;
    unawaited(GameFeedback.play(cue, sound: s.sound.value, haptic: s.haptic.value));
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
    effects = AnimationController(vsync: this, duration: const Duration(milliseconds: 690));
    session = widget.session;
    paused = p.info.live;
    WidgetsBinding.instance.addObserver(this);
    watch.start();
    if (paused) watch.stop();
    timer = Timer.periodic(
      Duration(
        milliseconds: p.info.id == 'fruit_merge'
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
      unawaited(GameFeedback.stop());
      if (!p.ended) {
        paused = true;
        _save();
      }
    }
    if (mounted) setState(() {});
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
    final before = watch.elapsed.inSeconds;
    if (p.info.live || p.info.id == 'memory') {
      final oldScore = p.score;
      setState(() => p.tick());
      if (!p.ended && p.score > oldScore) {
        _cue(GameCue.match);
        _burst(p.score - oldScore);
      }
      if (p.ended) {
        unawaited(_finish());
        return;
      }
    }
    if (before > elapsed.inSeconds) {
      elapsed = watch.elapsed;
      setState(() => session.seconds++);
      if (++ticks % 2 == 0) _save();
    }
  }

  void _save() {
    if (!p.ended) unawaited(s.save(session));
  }

  void _interact(VoidCallback fn, {GameCue? cue}) {
    if (paused || busy || !foreground || p.ended || ads.overlay.value) return;
    final m = p.moves, score = p.score;
    setState(() {
      fn();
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
    _cue(cue ?? (delta > 0 ? GameCue.match : p.moves != m ? GameCue.move : GameCue.select));
    if (delta > 0) _burst(delta);
    _save();
  }

  void _matchSwipe(int i, int direction) {
    final j = p.step(i, direction);
    if (j < 0) return;
    _interact(() {
      p.selected = i;
      p.tap(j);
    });
  }

  Future<void> _finish() async {
    if (recorded) return;
    recorded = true;
    watch.stop();
    if (mounted) setState(() => busy = true);
    final xp = await s.finish(session);
    ads.recordRound();
    if (!mounted) return;
    setState(() {
      earned = xp;
      resultReady = true;
      busy = false;
    });
    _cue(p.won ? GameCue.win : p.status == 3 ? GameCue.move : GameCue.loss);
    if (p.won) _burst(0, win: true);
  }

  void _togglePause() {
    if (p.ended || busy) return;
    setState(() => paused = !paused);
    if (paused) {
      watch.stop();
      unawaited(GameFeedback.stop());
      _save();
    } else {
      watch.start();
    }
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
    if (freeHints <= 0) {
      if (!ads.rewardReady.value) {
        _message(t('noAd'));
        return;
      }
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
      if (confirmed != true || !mounted || p.ended) return;
      setState(() => busy = true);
      watch.stop();
      final rewarded = await ads.reward();
      if (!mounted) return;
      setState(() => busy = false);
      if (!paused && foreground) watch.start();
      if (!rewarded) {
        _message(t('noAd'));
        return;
      }
      freeHints++;
    }
    var ok = false;
    _interact(() => ok = p.hint(), cue: GameCue.hint);
    if (ok) {
      setState(() => freeHints--);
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

  Future<void> _restart({bool finished = false}) async {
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
    if (finished) await ads.transition();
    if (!mounted) return;
    final next = s.start(
      p.info,
      daily: session.daily,
      difficulty: session.difficulty,
    );
    effects.reset();
    tileVersions.clear();
    setState(() {
      session = next;
      recorded = false;
      resultReady = false;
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
    _save();
  }

  Future<void> _leave() async {
    if (busy) return;
    setState(() => busy = true);
    watch.stop();
    if (p.ended) {
      await ads.transition();
    } else {
      await s.save(session);
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    timer?.cancel();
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
      canPop: !busy,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && !p.ended) _save();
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
            IconButton(
              onPressed: busy ? null : _help,
              icon: const Icon(Icons.help_outline),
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
                        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Text(t('goal')),
                          const SizedBox(width: 8),
                          const GardenArt(kind: 9, size: 44),
                          const Text('10'),
                        ])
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
                        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Text(t('nextFruit')),
                          const SizedBox(width: 8),
                          GardenArt(kind: p.meta[0] - 1, size: 40),
                        ])
                      else if (p is TrioPuzzle)
                        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Expanded(child: Text(t('tray'), textAlign: TextAlign.center)),
                          for (var index = 0; index < 7; index++)
                            Container(
                              margin: const EdgeInsets.symmetric(horizontal: 2),
                              width: 27, height: 32,
                              decoration: BoxDecoration(
                                color: color.surface,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.white24),
                              ),
                              child: index < p.aux.length
                                  ? GardenArt(kind: p.aux[index] - 1, size: 28)
                                  : null,
                            ),
                          const SizedBox(width: 6),
                        ])
                      else if (p.detail.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            p.detail == '● GO!' ? '● ${t('go')}' : p is MatchPuzzle ? '${t('movesLeft')}: ${math.max(0, 30 - p.moves)}' : p.detail,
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
                            absorbing: paused || busy || p.ended,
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
                                  if (v <= 0 || v >= 1) return const SizedBox.shrink();
                                  return Stack(alignment: Alignment.center, children: [
                                    Positioned.fill(child: CustomPaint(painter: GardenBurstPainter(v, celebrate))),
                                    if (scoreDelta > 0)
                                      Transform.translate(
                                        offset: Offset(0, -60 * v),
                                        child: Opacity(
                                          opacity: (1 - v).clamp(0.0,1.0).toDouble(),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
                                            decoration: BoxDecoration(color: color.primary, borderRadius: BorderRadius.circular(24)),
                                            child: Text('+$scoreDelta', style: TextStyle(color: color.onPrimary, fontSize: 25, fontWeight: FontWeight.w900)),
                                          ),
                                        ),
                                      ),
                                  ]);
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
                        if (p.directions) _arrows(),
                        if (p.numbered)
                          Wrap(
                            spacing: 6,
                            runSpacing: 5,
                            alignment: WrapAlignment.center,
                            children: [
                              for (var n = 1; n <= 9; n++)
                                _key('$n', () => _interact(() => p.action(n))),
                              _key('⌫', () => _interact(() => p.action(0))),
                            ],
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
                                    k.text,
                                    () => _interact(() => p.action(k.code)),
                                  ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (p.canUndo)
                              TextButton.icon(
                                onPressed: paused || busy
                                    ? null
                                    : () => _interact(() => p.undo()),
                                icon: const Icon(Icons.undo),
                                label: Text(t('undo')),
                              ),
                            if (p.canHint)
                              Flexible(
                                child: Obx(
                                  () => TextButton.icon(
                                    onPressed: paused || busy ? null : _hint,
                                    icon: Icon(
                                      freeHints > 0
                                          ? Icons.lightbulb_outline
                                          : Icons.ondemand_video,
                                    ),
                                    label: Text(
                                      freeHints > 0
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
                        TextButton.icon(
                          onPressed: busy ? null : _help,
                          icon: const Icon(Icons.menu_book_rounded),
                          label: Text(t('help')),
                        ),
                        Text(p.info.help(s.language.value), textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white70, height: 1.4)),
                        
                      ] else if (resultReady)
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
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => _interact(
              () => fruitGame.drop(d.localPosition.dx / c.maxWidth),
            ),
            child: Semantics(
              label: fruitGame.info.help(s.language.value),
              child: CustomPaint(
                painter: _FruitPainter(
                  List.of(fruitGame.aux),
                  fruitGame.meta[1],
                  fruitGame.meta[2],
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

  Widget _board() {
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
                  child: GestureDetector(
                    onHorizontalDragEnd: p.directions
                        ? (d) => _interact(
                            () => p.move(d.primaryVelocity! >= 0 ? 1 : 3),
                          )
                        : null,
                    onVerticalDragEnd: p.directions
                        ? (d) => _interact(
                            () => p.move(d.primaryVelocity! >= 0 ? 2 : 0),
                          )
                        : null,
                    child: RepaintBoundary(
                      child: GridView.builder(
                        padding: EdgeInsets.zero,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: p.size,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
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
    final visualSymbol = symbols.indexOf(label);
    final cute = (p.info.id == 'match3' || p.info.id == 'memory' ||
        p.info.id == 'triple_tile' || p.info.id == 'mahjong' ||
        p.info.id == 'water_sort') && visualSymbol > 0;
    final child = cute
        ? GardenArt(kind: visualSymbol - 1, size: cell * .86)
        : Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.clip,
            style: TextStyle(
              fontSize: math.min(28, cell * (label.length > 3 ? .29 : label.length > 2 ? .33 : .57)),
              height: 1, fontWeight: FontWeight.w800, color: fg,
            ),
          );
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
                    position: Tween(begin: const Offset(0, -.72), end: Offset.zero).animate(animation),
                    child: ScaleTransition(scale: Tween(begin: .66, end: 1.0).animate(animation), child: child),
                  )
                : ScaleTransition(scale: Tween(begin: .65, end: 1.0).animate(animation), child: child),
            ),
            child: KeyedSubtree(
              key: ValueKey((label, tone, tileVersions[i] ?? 0)),
              child: child,
            ),
          );
    final tile = AnimatedContainer(
      duration: Duration(milliseconds: reduceMotion ? 0 : p.info.live ? 45 : 150),
      curve: Curves.easeOutCubic,
      margin: spacing,
      decoration: BoxDecoration(
        color: cute ? Color.lerp(_tones[tone], const Color(0xff2b4339), .74) : _tones[tone],
        borderRadius: BorderRadius.circular(math.min(10, cell * .18)),
        border: Border.all(
          color: selected ? Colors.white : Colors.white.withValues(alpha: tone == 0 ? .05 : .12),
          width: selected ? 2.3 : 1,
        ),
        boxShadow: selected ? [BoxShadow(color: _tones[tone].withValues(alpha: .45), blurRadius: 8)] : null,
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
      label: '${i ~/ p.cols + 1}, ${i % p.cols + 1}, $label',
      child: GestureDetector(
        onHorizontalDragStart: match ? (_) => swipeDelta = 0 : null,
        onHorizontalDragUpdate: match ? (d) => swipeDelta += d.delta.dx : null,
        onHorizontalDragEnd: match ? (d) {
          final delta = swipeDelta.abs() > 5 ? swipeDelta : (d.primaryVelocity ?? 0);
          if (delta.abs() > 5) _matchSwipe(i, delta > 0 ? 1 : 3);
        } : null,
        onVerticalDragStart: match ? (_) => swipeDelta = 0 : null,
        onVerticalDragUpdate: match ? (d) => swipeDelta += d.delta.dy : null,
        onVerticalDragEnd: match ? (d) {
          final delta = swipeDelta.abs() > 5 ? swipeDelta : (d.primaryVelocity ?? 0);
          if (delta.abs() > 5) _matchSwipe(i, delta > 0 ? 2 : 0);
        } : null,
        child: InkWell(
          onTap: () => _interact(() => p.tap(i)),
          onLongPress: () => _interact(() => p.hold(i)),
          borderRadius: BorderRadius.circular(8),
          child: tile,
        ),
      ),
    );
  }

  Widget _key(String label, VoidCallback onTap) => SizedBox(
    height: 43,
    child: OutlinedButton(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        minimumSize: const Size(41, 43),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: paused || busy ? null : onTap,
      child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
    ),
  );
  Widget _arrows() => Wrap(
    spacing: 9,
    alignment: WrapAlignment.center,
    children: [
      for (var d = 0; d < 4; d++)
        _key(['↑', '→', '↓', '←'][d], () => _interact(() => p.move(d))),
    ],
  );
  Widget _result() => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          SizedBox(width: 100, height: 100,
            child: GardenHero(kind: p.won ? 5 : 2, celebrate: p.won)),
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
          Text(
            '+$earned XP   ·   ${t('best')} ${s.records[p.info.id]?['best'] ?? p.score}',
          ),
          const SizedBox(height: 15),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: busy ? null : () => _restart(finished: true),
              child: Text(t('again')),
            ),
          ),
          TextButton(onPressed: busy ? null : _leave, child: Text(t('back'))),
        ],
      ),
    ),
  );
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
  _FruitPainter(this.bodies, this.cooldown, this.danger);
  final List<int> bodies;
  final int cooldown, danger;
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

