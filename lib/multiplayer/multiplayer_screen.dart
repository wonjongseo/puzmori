import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/ads.dart';
import '../core/feedback.dart';
import '../core/garden_art.dart';
import '../core/store.dart';
import '../core/text.dart';
import '../games/catalog.dart';
import '../games/engine.dart';
import '../games/play_screen.dart';
import 'eos_free_policy.dart';
import 'eos_link.dart';
import 'lan_link.dart';
import 'link.dart';
import 'match.dart';
import 'nearby_link.dart';

enum _Mode { online, nearby, lan }

class MultiplayerScreen extends StatefulWidget {
  const MultiplayerScreen({
    super.key,
    required this.store,
    required this.ads,
    this.onlineLimitReader,
  });
  final PlayerStore store;
  final Ads ads;

  /// Optional reader allows deterministic UI tests without contacting EOS.
  final EosUsageLimited? Function()? onlineLimitReader;
  @override
  State<MultiplayerScreen> createState() => _MultiplayerScreenState();
}

class _MultiplayerScreenState extends State<MultiplayerScreen>
    with WidgetsBindingObserver {
  _Mode mode = EosLink.configured ? _Mode.online : _Mode.nearby;
  bool creating = true,
      busy = false,
      exiting = false,
      verification = false,
      roundRecorded = false,
      completedMatch = false;
  String selection = 'merge2048';
  int size = 2, duration = 75;
  bool public = false;
  String? error;
  final name = TextEditingController(text: 'Mori');
  final code = TextEditingController();
  final address = TextEditingController();
  final offers = <RoomOffer>[];
  RoomLink? _link;
  MultiplayerMatch? room;
  StreamSubscription<List<RoomOffer>>? _discoveries;
  StreamSubscription<LinkEvent>? _limitEvents;
  Session? _session;
  String? _sessionKey;
  Timer? _joinTimeout;
  Timer? _onlineLimitTimer;
  EosUsageLimited? _onlineLimit;

  bool get _onlineUnavailable =>
      mode == _Mode.online && (!EosLink.configured || _onlineLimit != null);

  void _refreshOnlineLimit() {
    final reader = widget.onlineLimitReader;
    _onlineLimit = mode == _Mode.online
        ? (reader == null ? EosLink.activeLimit : reader())
        : null;
    if (_onlineLimit == null) {
      _onlineLimitTimer?.cancel();
      _onlineLimitTimer = null;
    } else {
      _onlineLimitTimer ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        // The cooldown is computed from monotonic policy time, not ticks.
        // Do not rebuild/interrupt an active game just to display the timer.
        if (room?.phase == RoomPhase.playing) {
          _refreshOnlineLimit();
        } else {
          setState(_refreshOnlineLimit);
        }
      });
    }
  }

  Future<void> _switchMode(_Mode next) async {
    if (!mounted || busy || next == mode) return;
    setState(() => busy = true);
    try {
      if (room != null && room!.phase != RoomPhase.ended) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text(t('mpOnlineLimitSwitch')),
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
        if (confirmed != true || !mounted) return;
      }
      await _clear();
      if (!mounted) return;
      setState(() {
        mode = next;
        error = null;
        code.clear();
        address.clear();
        _refreshOnlineLimit();
      });
    } catch (_) {
      if (mounted) setState(() => error = t('mpError'));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _onlineLimitCard(EosUsageLimited limit) => Card(
    key: const ValueKey('online-limit-card'),
    color: Theme.of(context).colorScheme.secondaryContainer,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.hourglass_top_rounded),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        t('mpOnlineLimitTitle'),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  t(
                    limit.source == EosLimitSource.local
                        ? 'mpOnlineLimitLocal'
                        : 'mpOnlineLimitService',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            t(
              'mpOnlineLimitWait',
            ).replaceAll('{seconds}', '${limit.retrySeconds}'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(t('mpOnlineLimitAlternatives')),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const ValueKey('online-limit-nearby'),
            onPressed: busy ? null : () => _switchMode(_Mode.nearby),
            icon: const Icon(Icons.bluetooth),
            label: Text(t('mpOnlineLimitNearby')),
          ),
          OutlinedButton.icon(
            key: const ValueKey('online-limit-wifi'),
            onPressed: busy ? null : () => _switchMode(_Mode.lan),
            icon: const Icon(Icons.wifi),
            label: Text(t('mpOnlineLimitWifi')),
          ),
          const SizedBox(height: 4),
          Text(
            t('mpOnlineLimitNoFee'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ),
  );

  String t(String k) => tr(k, widget.store.language.value);
  int get lang => widget.store.language.value;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshOnlineLimit();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // A backgrounded host cannot remain authoritative on mobile platforms.
    // Abort live rounds, but keep the lobby available if the OS allows it.
    _link?.foreground(state == AppLifecycleState.resumed);
    if (state == AppLifecycleState.resumed && mounted) {
      setState(_refreshOnlineLimit);
    }
    if (state == AppLifecycleState.paused &&
        room?.phase == RoomPhase.playing &&
        room!.isHost) {
      room!.resetLobby();
    }
  }

  Future<bool> _verify(String pin) async {
    if (!mounted || verification) return false;
    verification = true;
    try {
      return await showDialog<bool>(
            context: context,
            barrierDismissible: false,
            builder: (c) => AlertDialog(
              title: Text(t('mpVerify')),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    pin,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 28,
                      letterSpacing: 4,
                    ),
                  ),
                  Text(t('mpSamePin'), textAlign: TextAlign.center),
                ],
              ),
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
          ) ??
          false;
    } finally {
      verification = false;
    }
  }

  RoomLink _makeLink() => switch (mode) {
    _Mode.online => EosLink(),
    _Mode.nearby => NearbyLink(confirm: _verify),
    _Mode.lan => LanLink(),
  };
  void _setLink(RoomLink link) {
    if (identical(_link, link)) return;
    _link = link;
    _limitEvents = link.events.stream.listen((event) {
      if (mounted &&
          mode == _Mode.online &&
          event is LinkFailure &&
          event.reason == 'mpOnlineLimited') {
        setState(_refreshOnlineLimit);
      }
    });
  }

  void _onRoom() {
    if (!mounted) return;
    final m = room!;
    _refreshOnlineLimit();
    if (m.admitted || m.phase == RoomPhase.ended) {
      _joinTimeout?.cancel();
    }
    if (m.phase == RoomPhase.result && !roundRecorded) {
      roundRecorded = true;
      if (m.finalRound) {
        completedMatch = true;
        widget.ads.recordRound();
      }
      final ranking = m.isParty && m.finalRound ? m.standings : m.ranked;
      final first = ranking.firstOrNull;
      final won =
          first != null &&
          m.me != null &&
          (m.isParty && m.finalRound
              ? first.total == m.me!.total
              : m.compareRank(first, m.me!) == 0);
      unawaited(
        GameFeedback.play(
          won ? GameCue.win : GameCue.loss,
          sound: widget.store.sound.value,
          haptic: widget.store.haptic.value,
          playInSilent: widget.store.soundInSilent.value,
        ),
      );
    }
    if (m.phase != RoomPhase.result) roundRecorded = false;
    if (m.phase != RoomPhase.playing) {
      _session = null;
      _sessionKey = null;
    }
    setState(() {});
  }

  Future<void> _clear() async {
    _joinTimeout?.cancel();
    await _discoveries?.cancel();
    _discoveries = null;
    await _limitEvents?.cancel();
    _limitEvents = null;
    final old = room;
    room = null;
    if (old != null) {
      old.removeListener(_onRoom);
      await old.shutdown();
    } else {
      await _link?.dispose();
    }
    _link = null;
    _session = null;
    _sessionKey = null;
    offers.clear();
  }

  Future<void> _run(Future<void> Function() fn) async {
    if (busy || !mounted) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await fn();
    } catch (e) {
      await _clear();
      if (mounted) {
        setState(() {
          _refreshOnlineLimit();
          error = e is EosUsageLimited
              ? (_onlineLimit == null ? t('mpOnlineLimited') : null)
              : t(
                  e is PlatformException && e.code == 'permission'
                      ? 'mpPermission'
                      : 'mpError',
                );
        });
      }
      debugPrint('Multiplayer: ${e.runtimeType}');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  bool _checkName() {
    if (cleanName(name.text).isNotEmpty) return true;
    setState(() => error = t('mpNameRequired'));
    return false;
  }

  Future<void> _host() async {
    if (!_checkName()) return;
    await _run(() async {
      await _clear();
      final link = _makeLink();
      if (link is EosLink) {
        link.maxPlayers = boardGames.contains(selection) ? 2 : size;
      }
      _setLink(link);
      final m = MultiplayerMatch(
        link,
        nickname: name.text,
        isHost: true,
        code: roomCode(),
        selection: selection,
        duration: duration,
        capacity: boardGames.contains(selection) ? 2 : size,
        openRoom: public,
      );
      room = m;
      m.addListener(_onRoom);
      await m.host();
    });
  }

  Future<void> _find() async {
    if (!_checkName()) return;
    await _run(() async {
      await _clear();
      final link = _makeLink();
      _setLink(link);
      _discoveries = link.discoveries.stream.listen((list) {
        if (mounted) {
          setState(() {
            offers
              ..clear()
              ..addAll(list);
          });
        }
      });
      final pin = code.text.trim().toUpperCase();
      await link.discover(code: pin.isEmpty ? null : pin);
    });
  }

  Future<void> _quickMatch() async {
    if (!_checkName()) return;
    await _run(() async {
      await _clear();
      final link = EosLink();
      _setLink(link);
      // Subscribe before starting discovery, and attach error handlers to
      // both futures. If an EOS quota rejection occurs, closing the discovery
      // stream must not surface an unhandled "no element" error.
      final results = await Future.wait<List<RoomOffer>>([
        link.discoveries.stream.first.timeout(const Duration(seconds: 20)),
        link.discover().then((_) => <RoomOffer>[]),
      ], eagerError: true);
      final list = results.first;
      final available = list.where((o) => multiplayerGame(o.game)).toList()
        ..shuffle(Random.secure());
      if (available.isNotEmpty) {
        final offer = available.first;
        final m = MultiplayerMatch(
          link,
          nickname: name.text,
          isHost: false,
          code: offer.code,
          selection: 'merge2048',
        );
        room = m;
        m.addListener(_onRoom);
        await m.connect(offer);
      } else {
        link.maxPlayers = boardGames.contains(selection) ? 2 : size;
        final m = MultiplayerMatch(
          link,
          nickname: name.text,
          isHost: true,
          code: roomCode(),
          selection: selection,
          capacity: link.maxPlayers,
          duration: duration,
          openRoom: true,
        );
        room = m;
        m.addListener(_onRoom);
        await m.host();
      }
    });
  }

  Future<void> _join(RoomOffer offer) async {
    if (!_checkName()) return;
    await _run(() async {
      final link = _link ?? _makeLink();
      _setLink(link);
      final m = MultiplayerMatch(
        link,
        nickname: name.text,
        isHost: false,
        code: offer.code,
        selection: 'merge2048',
      );
      room = m;
      m.addListener(_onRoom);
      await m.connect(offer);
      _joinTimeout = Timer(const Duration(seconds: 12), () {
        if (mounted && !m.admitted) {
          unawaited(
            _clear().then((_) {
              if (mounted) setState(() => error = t('mpError'));
            }),
          );
        }
      });
    });
  }

  Future<void> _exit() async {
    if (exiting || busy) return;
    exiting = true;
    try {
      if (room != null && room!.phase != RoomPhase.ended) {
        final yes = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text(t('mpLeave')),
            content: Text(t('mpLeaveText')),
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
        if (yes != true) return;
      }
      if (!mounted) return;
      await _clear();
      if (completedMatch) await widget.ads.transition();
      if (mounted) Navigator.pop(context);
    } finally {
      exiting = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _onlineLimitTimer?.cancel();
    _onlineLimitTimer = null;
    unawaited(_clear());
    name.dispose();
    code.dispose();
    address.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = room;
    if (!busy && m != null && m.phase == RoomPhase.playing) {
      final key = '${m.matchId}:${m.round}';
      if (_sessionKey != key) {
        _sessionKey = key;
        _session = Session(
          runId: 'mp-$key',
          puzzle: createPuzzle(m.gameId, m.seed),
          difficulty: 1,
          hints: 0,
        );
      }
      return PlayScreen(
        key: ValueKey(key),
        session: _session!,
        store: widget.store,
        ads: widget.ads,
        multiplayer: m,
        onLeaveMatch: _exit,
      );
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_exit());
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            onPressed: busy ? null : _exit,
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          title: Text(t('mpTitle')),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: ListView(
                padding: const EdgeInsets.all(18),
                children: [
                  if (busy) const LinearProgressIndicator(),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Text(
                        error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  if (mode == _Mode.online &&
                      _onlineLimit != null &&
                      m?.phase != RoomPhase.countdown)
                    _onlineLimitCard(_onlineLimit!),
                  if (m == null) ..._setup() else ..._room(m),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _setup() => [
    const Center(
      child: SizedBox(
        width: 108,
        height: 108,
        child: GardenHero(kind: 5, celebrate: true),
      ),
    ),
    Text(
      t('mpSubtitle'),
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.titleMedium,
    ),
    const SizedBox(height: 16),
    SegmentedButton<_Mode>(
      segments: [
        ButtonSegment(
          value: _Mode.online,
          label: Text(t('mpOnline')),
          icon: const Icon(Icons.language),
        ),
        ButtonSegment(
          value: _Mode.nearby,
          label: Text(t('mpNearby')),
          icon: const Icon(Icons.bluetooth),
        ),
        ButtonSegment(
          value: _Mode.lan,
          label: Text(t('mpWifi')),
          icon: const Icon(Icons.wifi),
        ),
      ],
      selected: {mode},
      onSelectionChanged: busy ? null : (v) => _switchMode(v.first),
      showSelectedIcon: false,
    ),
    const SizedBox(height: 12),
    if (mode == _Mode.online && EosLink.configured)
      FilledButton.icon(
        onPressed: busy || _onlineUnavailable ? null : _quickMatch,
        icon: const Icon(Icons.casino),
        label: Text(t('mpRandom')),
      ),
    if (mode == _Mode.online && !EosLink.configured)
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(t('mpOnlineConfig')),
        ),
      ),
    TextField(
      controller: name,
      maxLength: 24,
      enabled: !busy,
      decoration: InputDecoration(labelText: t('mpName')),
    ),
    const SizedBox(height: 8),
    SegmentedButton<bool>(
      segments: [
        ButtonSegment(
          value: true,
          label: Text(t('mpCreate')),
          icon: const Icon(Icons.add),
        ),
        ButtonSegment(
          value: false,
          label: Text(t('mpJoin')),
          icon: const Icon(Icons.search),
        ),
      ],
      selected: {creating},
      onSelectionChanged: busy
          ? null
          : (v) async {
              await _clear();
              if (mounted) setState(() => creating = v.first);
            },
    ),
    const SizedBox(height: 16),
    if (creating) ...[
      DropdownButtonFormField<String>(
        initialValue: selection,
        isExpanded: true,
        decoration: InputDecoration(labelText: t('games')),
        items: [
          DropdownMenuItem(value: 'party', child: Text('🎉 ${t('mpParty')}')),
          for (final g in games.where((g) => multiplayerGame(g.id)))
            DropdownMenuItem(
              value: g.id,
              child: Text('${g.icon}  ${g.name(lang)}'),
            ),
        ],
        onChanged: busy ? null : (v) => setState(() => selection = v!),
      ),
      const SizedBox(height: 12),
      if (!boardGames.contains(selection)) ...[
        Text(t('mpPlayers')),
        SegmentedButton<int>(
          segments: [
            for (final n in [2, 3, 4])
              ButtonSegment(value: n, label: Text('$n')),
          ],
          selected: {size},
          onSelectionChanged: busy
              ? null
              : (v) => setState(() => size = v.first),
        ),
        const SizedBox(height: 12),
        Text(t('mpTime')),
        SegmentedButton<int>(
          segments: [
            for (final n in [45, 75, 120])
              ButtonSegment(value: n, label: Text('${n}s')),
          ],
          selected: {duration},
          onSelectionChanged: busy
              ? null
              : (v) => setState(() => duration = v.first),
        ),
      ],
      if (mode == _Mode.online)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: public,
          onChanged: busy ? null : (v) => setState(() => public = v),
          title: Text(t('mpPublic')),
          subtitle: Text(t('mpPublicHelp')),
        ),
      const SizedBox(height: 16),
      FilledButton.icon(
        onPressed: busy || _onlineUnavailable ? null : _host,
        icon: const Icon(Icons.add),
        label: Text(t('mpCreate')),
      ),
    ] else ...[
      TextField(
        controller: code,
        maxLength: 6,
        textCapitalization: TextCapitalization.characters,
        enabled: !busy,
        decoration: InputDecoration(
          labelText: t('mpCode'),
          helperText: t('mpOptionalCode'),
        ),
      ),
      FilledButton.icon(
        onPressed: busy || _onlineUnavailable ? null : _find,
        icon: const Icon(Icons.search),
        label: Text(t('mpFind')),
      ),
      if (_discoveries != null && offers.isEmpty)
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(t('mpSearching'), textAlign: TextAlign.center),
        ),
      for (final offer in offers)
        Card(
          child: ListTile(
            leading: const GardenArt(kind: 3, size: 44),
            title: Text(offer.name),
            subtitle: Text(
              offer.game.isNotEmpty && multiplayerGame(offer.game)
                  ? (offer.game == 'party'
                        ? t('mpParty')
                        : gameById(offer.game).name(lang))
                  : offer.code,
            ),
            trailing: const Icon(Icons.arrow_forward),
            onTap: busy || _onlineUnavailable ? null : () => _join(offer),
          ),
        ),
      if (mode == _Mode.lan) ...[
        const Divider(),
        Text(t('mpManual')),
        TextField(
          controller: address,
          enabled: !busy,
          decoration: const InputDecoration(hintText: '192.168.1.12:12345'),
        ),
        OutlinedButton(
          onPressed: busy
              ? null
              : () {
                  final pin = code.text.trim().toUpperCase();
                  if (pin.length != 6 || address.text.trim().isEmpty) {
                    setState(() => error = t('mpEnterCode'));
                    return;
                  }
                  unawaited(
                    _join(
                      RoomOffer(
                        id: address.text.trim(),
                        name: 'LAN',
                        code: pin,
                      ),
                    ),
                  );
                },
          child: Text(t('mpJoin')),
        ),
      ],
    ],
    const SizedBox(height: 20),
    Text(
      t('mpCasual'),
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.bodySmall,
    ),
  ];

  List<Widget> _room(MultiplayerMatch m) => [
    if (m.notice != null && m.notice != 'mpOnlineLimited')
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text(t(m.notice!)),
        ),
      ),
    if (m.phase == RoomPhase.lobby || m.phase == RoomPhase.ended) ...[
      if (m.admitted && m.phase == RoomPhase.lobby) ...[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                Text(t('mpCode')),
                Text(
                  m.code,
                  style: const TextStyle(
                    fontSize: 30,
                    letterSpacing: 5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                TextButton.icon(
                  onPressed: () =>
                      Clipboard.setData(ClipboardData(text: m.code)),
                  icon: const Icon(Icons.copy),
                  label: Text(t('mpCopy')),
                ),
                if (m.link.localAddress != null)
                  SelectableText(m.link.localAddress!),
                Text(
                  m.selection == 'party'
                      ? t('mpParty')
                      : gameById(m.selection).name(lang),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text(
                  '${m.players.length}/${m.capacity}  ·  ${m.isParty
                      ? t('mpFiveRounds')
                      : m.sharedBoard
                      ? t('mpTurn')
                      : t('mpRace')}',
                ),
              ],
            ),
          ),
        ),
        for (final p in m.players)
          Card(
            child: ListTile(
              leading: GardenArt(kind: m.players.indexOf(p), size: 44),
              title: Text(
                '${p.name}${p.id == m.localId ? " • ${t('mpYou')}" : ""}',
              ),
              trailing: Icon(
                p.ready ? Icons.check_circle : Icons.hourglass_empty,
                color: p.ready ? Colors.lightGreenAccent : null,
              ),
            ),
          ),
        const SizedBox(height: 16),
        if (m.isHost)
          FilledButton(
            onPressed: m.canStart ? _start : null,
            child: Text(t('startGame')),
          )
        else
          FilledButton(
            onPressed: () => m.setReady(!(m.me?.ready ?? false)),
            child: Text(t(m.me?.ready == true ? 'mpUnready' : 'mpReady')),
          ),
        Text(t('mpReadyHint'), textAlign: TextAlign.center),
      ] else if (m.phase == RoomPhase.ended) ...[
        if (!m.isHost && m.joinedOffer != null)
          FilledButton(
            onPressed: m.reconnecting || _onlineUnavailable
                ? null
                : () => m.reconnect(),
            child: Text(t('mpReconnect')),
          ),
        OutlinedButton(
          onPressed: busy ? null : () => _run(_clear),
          child: Text(t('mpBackLobby')),
        ),
      ] else ...[
        const Center(child: CircularProgressIndicator()),
        Text(t('mpConnecting'), textAlign: TextAlign.center),
      ],
    ] else if (m.phase == RoomPhase.countdown) ...[
      const SizedBox(height: 30),
      const Center(
        child: SizedBox(
          width: 108,
          height: 108,
          child: GardenHero(kind: 4, celebrate: true),
        ),
      ),
      Text(
        gameById(m.gameId).name(lang),
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.headlineSmall,
      ),
      Text(
        '${m.countdown}',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 100, fontWeight: FontWeight.w900),
      ),
      Text(gameById(m.gameId).help(lang), textAlign: TextAlign.center),
    ] else if (m.phase == RoomPhase.result) ...[
      const Center(
        child: SizedBox(
          width: 108,
          height: 108,
          child: GardenHero(kind: 5, celebrate: true),
        ),
      ),
      Text(
        t(m.isParty && !m.finalRound ? 'mpRoundResult' : 'mpFinalResult'),
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.headlineSmall,
      ),
      Text(gameById(m.gameId).name(lang), textAlign: TextAlign.center),
      for (final p in (m.isParty ? m.standings : m.ranked))
        Card(
          child: ListTile(
            leading: GardenArt(kind: m.players.indexOf(p), size: 48),
            title: Text(p.name),
            subtitle: Text(
              '${t('score')} ${p.score}   ·   ${t('moves')} ${p.moves}',
            ),
            trailing: Text(
              m.isParty ? '${p.total} pt' : p.score.toString(),
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 22),
            ),
          ),
        ),
      const SizedBox(height: 12),
      if (m.isHost)
        FilledButton(
          onPressed: m.next,
          child: Text(t(m.finalRound ? 'mpBackLobby' : 'mpNextRound')),
        )
      else
        Text(t('mpWaitHost'), textAlign: TextAlign.center),
    ],
  ];
  void _start() => room!.start();
}
