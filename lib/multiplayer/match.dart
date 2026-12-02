import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';

import '../games/engine.dart';
import 'eos_free_policy.dart';
import 'link.dart';

const boardGames = <String>{
  'gomoku',
  'tic_tac_toe',
  'connect4',
  'checkers',
  'othello',
  'mancala',
};
const raceGames = <String>{
  'match3',
  'block',
  'merge2048',
  'sudoku',
  'water_sort',
  'fruit_merge',
  'minesweeper',
  'nonogram',
  'memory',
  'pipe',
  'triple_tile',
  'number_connect',
  'sliding',
  'maze',
  'snake',
  'brick_breaker',
  'ball_sort',
  'nuts_bolts',
  'dot_connect',
  'tangram',
  'shikaku',
  'one_stroke',
  'solitaire',
  'mahjong',
  'dice_merge',
  'ring_sort',
  'chess',
  'word_search',
  'word_connect',
  'cross_sums',
  'number_fill',
  'lights',
  'sokoban',
  'bridges',
  'block_escape',
  'rotating_maze',
  'mirror',
  'hex_merge',
  'polygon_fill',
  'reaction',
  'rhythm',
  'pinball',
  'driving',
};
const partyGames = [
  'match3',
  'merge2048',
  'memory',
  'sliding',
  'lights',
  'water_sort',
  'brick_breaker',
  'reaction',
  'pinball',
  'snake',
];

bool multiplayerGame(String id) =>
    boardGames.contains(id) || raceGames.contains(id) || id == 'party';

class RoomPlayer {
  RoomPlayer(this.id, this.name, {this.ready = false});
  final String id, name;
  bool ready;
  int score = 0, moves = 0, total = 0, finishTime = 0, outcome = 0;
  Message toJson() => {
    'id': id,
    'name': name,
    'ready': ready,
    'score': score,
    'moves': moves,
    'total': total,
    'time': finishTime,
    'outcome': outcome,
  };
  factory RoomPlayer.fromJson(Message data) =>
      RoomPlayer(
          data['id'] as String,
          cleanName(data['name'] as String),
          ready: data['ready'] == true,
        )
        ..score = data['score'] as int
        ..moves = data['moves'] as int
        ..total = data['total'] as int
        ..finishTime = data['time'] as int
        ..outcome = data['outcome'] as int;
}

enum RoomPhase { lobby, countdown, playing, result, ended }

/// Room authority is the host phone. Transport identities cannot author another
/// player's moves. Scores in casual races are client-reported, not anti-cheat.
class MultiplayerMatch extends ChangeNotifier {
  MultiplayerMatch(
    this.link, {
    required this.nickname,
    required this.isHost,
    required this.code,
    required this.selection,
    this.duration = 75,
    this.capacity = 4,
    this.openRoom = false,
  }) {
    if (!multiplayerGame(selection)) throw ArgumentError.value(selection);
    if (duration < 15 || duration > 300 || capacity < 2 || capacity > 4) {
      throw ArgumentError('Invalid room settings');
    }
    if (boardGames.contains(selection)) capacity = 2;
    if (isHost) {
      localId = 'owner';
      players.add(RoomPlayer(localId!, cleanName(nickname), ready: true));
    }
    _sub = link.events.stream.listen(_receive);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  final RoomLink link;
  final String nickname, code;
  final bool isHost, openRoom;
  String selection;
  int duration, capacity;
  String? localId, hostPeer;
  RoomOffer? joinedOffer;
  RoomPhase phase = RoomPhase.lobby;
  final players = <RoomPlayer>[];
  final _peers = <String, String>{};
  final _lastSeen = <String, DateTime>{};
  final _random = Random.secure();
  late StreamSubscription<LinkEvent> _sub;
  late Timer _timer;
  final _clock = Stopwatch();
  bool _disposed = false, _sentResult = false, _reconnecting = false;
  Message? _finalReport;
  int _lastHostRevision = -1, _revision = 0, _lastInput = 0;
  DateTime _hostSeen = DateTime.now();
  String? notice;
  List<String> schedule = [];
  int round = 0, seed = 0, seconds = 0, countdown = 0, matchId = 0;
  Puzzle? canonicalBoard;
  Message? _remoteBoard;
  Message? get board => isHost ? canonicalBoard?.snapshot() : _remoteBoard;
  String get gameId => schedule.isEmpty ? selection : schedule[round];
  bool get sharedBoard => boardGames.contains(gameId);
  bool get isParty => selection == 'party';
  bool get canStart =>
      isHost &&
      phase == RoomPhase.lobby &&
      players.length >= 2 &&
      players.every((p) => p.ready) &&
      (!boardGames.contains(selection) || players.length == 2);
  RoomPlayer? get me => players.where((p) => p.id == localId).firstOrNull;
  int get mySeat => players.indexWhere((p) => p.id == localId) + 1;
  bool get myTurn => !sharedBoard || board?['turn'] == mySeat;
  bool get admitted => localId != null;
  bool get reconnecting => _reconnecting;

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  Future<void> host() =>
      link.host(nickname, code, public: openRoom, game: selection);
  Future<void> connect(RoomOffer offer) async {
    joinedOffer = offer;
    hostPeer = await link.join(offer);
    _hostSeen = DateTime.now();
    _hello();
  }

  void _hello() {
    if (hostPeer != null) {
      _send(hostPeer!, {
        'type': 'hello',
        'code': code,
        'name': cleanName(nickname),
      });
    }
  }

  void _send(String peer, Message message) {
    if (_disposed) return;
    unawaited(
      link.send(peer, message).catchError((Object _) {
        // Transient congestion is handled by periodic full-state sync/heartbeat.
      }),
    );
  }

  void _broadcast(Message message) {
    for (final peer in _peers.keys.toList()) {
      _send(peer, message);
    }
  }

  Message get _state => {
    'type': 'state',
    'revision': ++_revision,
    'selection': selection,
    'phase': phase.name,
    'capacity': capacity,
    'duration': duration,
    'schedule': schedule,
    'round': round,
    'seed': seed,
    'seconds': seconds,
    'countdown': countdown,
    'match': matchId,
    'players': players.map((p) => p.toJson()).toList(),
    'board': board,
    'notice': notice,
  };
  void _sync() {
    if (!isHost) return;
    final state = _state;
    _broadcast(state);
    _changed();
  }

  void _receive(LinkEvent event) {
    if (_disposed) return;
    try {
      switch (event) {
        case LinkFailure(:final reason):
          notice = reason;
          _changed();
        case LinkLost(:final peer):
          _lost(peer);
        case LinkMessage(:final peer, :final data):
          if (isHost) {
            _hostReceive(peer, data);
          } else if (peer == hostPeer) {
            _guestReceive(data);
          }
      }
    } catch (_) {
      // Untrusted/malformed remote data is ignored. Never restore arbitrary game IDs.
    }
  }

  void _hostReceive(String peer, Message msg) {
    final type = msg['type'];
    if (type == 'hello') {
      if (_peers.containsKey(peer)) {
        _lastSeen[peer] = DateTime.now();
        _send(peer, {"type": "welcome", "id": _peers[peer]});
        _sync();
        return;
      }
      if (msg['code'] != code ||
          phase != RoomPhase.lobby ||
          players.length >= capacity) {
        _send(peer, {'type': 'reject', 'reason': 'roomUnavailable'});
        // Let rejection drain before closing the link.
        unawaited(
          Future<void>.delayed(const Duration(milliseconds: 400), () async {
            if (!_disposed) {
              await link.kick(peer).catchError((Object _) {});
            }
          }),
        );
        return;
      }
      final name = cleanName(msg['name'] as String);
      if (name.isEmpty) return;
      final id = '${_random.nextInt(1 << 30)}-${_random.nextInt(1 << 30)}';
      _peers[peer] = id;
      _lastSeen[peer] = DateTime.now();
      players.add(RoomPlayer(id, name));
      _send(peer, {'type': 'welcome', 'id': id});
      _sync();
      return;
    }
    final id = _peers[peer];
    if (id == null) return;
    _lastSeen[peer] = DateTime.now();
    switch (type) {
      case 'ping':
        break;
      case 'leave':
        _lost(peer);
        unawaited(link.kick(peer));
      case 'ready':
        if (phase == RoomPhase.lobby) {
          players.firstWhere((p) => p.id == id).ready = msg['ready'] == true;
          _sync();
        }
      case 'score':
        if (msg['match'] != matchId || msg['round'] != round) return;
        _acceptScore(id, msg);
      case 'tap':
        if (msg['match'] != matchId || msg['round'] != round) return;
        _acceptTap(id, msg['cell'] as int, msg['moves'] as int);
    }
  }

  void _guestReceive(Message msg) {
    _hostSeen = DateTime.now();
    switch (msg['type']) {
      case 'reject':
        notice = 'roomUnavailable';
        phase = RoomPhase.ended;
        _changed();
      case 'welcome':
        if (localId != msg['id']) _lastHostRevision = -1;
        localId = msg['id'] as String;
        _reconnecting = false;
        _changed();
      case 'state':
        if (localId == null) return;
        final revision = msg['revision'] as int;
        if (revision <= _lastHostRevision) return;
        final selected = msg['selection'] as String;
        final nextSchedule = List<String>.from(msg['schedule'] as List);
        final nextPlayers = (msg['players'] as List)
            .map(
              (p) => RoomPlayer.fromJson(Map<String, dynamic>.from(p as Map)),
            )
            .toList();
        final nextRound = msg['round'] as int;
        if (!multiplayerGame(selected) ||
            nextSchedule.any(
              (g) => !raceGames.contains(g) && !boardGames.contains(g),
            ) ||
            nextSchedule.length > 5 ||
            nextRound < 0 ||
            (nextSchedule.isNotEmpty && nextRound >= nextSchedule.length) ||
            nextPlayers.length > 4 ||
            !nextPlayers.any((p) => p.id == localId)) {
          return;
        }
        final nextMatch = msg['match'] as int;
        final nextPhase = RoomPhase.values.byName(msg['phase'] as String);
        final nextSeed = msg['seed'] as int;
        final nextSeconds = msg['seconds'] as int;
        final nextCountdown = msg['countdown'] as int;
        final nextCapacity = msg['capacity'] as int;
        final nextDuration = msg['duration'] as int;
        if (nextCapacity < 2 ||
            nextCapacity > 4 ||
            nextDuration < 15 ||
            nextDuration > 300 ||
            nextSeconds < 0 ||
            nextSeconds > 300 ||
            nextCountdown < 0 ||
            nextCountdown > 3 ||
            nextSeed < 0 ||
            nextPlayers.map((p) => p.id).toSet().length != nextPlayers.length ||
            nextPlayers.any(
              (p) =>
                  p.name.isEmpty ||
                  p.score < 0 ||
                  p.score > 100000000 ||
                  p.outcome < 0 ||
                  p.outcome > 3,
            )) {
          return;
        }
        final nextGame = nextSchedule.isEmpty
            ? selected
            : nextSchedule[nextRound];
        Message? nextBoard;
        if (msg['board'] != null) {
          if (!boardGames.contains(nextGame)) return;
          nextBoard = Map<String, dynamic>.from(msg['board'] as Map);
          final checked = createPuzzle(nextGame, nextSeed);
          checked.restore(nextBoard);
          final maxCell = nextGame == 'mancala'
              ? 48
              : nextGame == 'checkers'
              ? 4
              : 2;
          if (checked.turn < 1 ||
              checked.turn > 2 ||
              checked.status < 0 ||
              checked.status > 3 ||
              checked.selected < -1 ||
              checked.selected >= checked.size ||
              checked.b.any((n) => n < 0 || n > maxCell) ||
              (nextGame == 'checkers' && checked.meta.length != 1)) {
            return;
          }
        } else if (boardGames.contains(nextGame) &&
            (nextPhase == RoomPhase.countdown ||
                nextPhase == RoomPhase.playing ||
                nextPhase == RoomPhase.result)) {
          return;
        }
        if (nextMatch != matchId || nextRound != round) {
          _sentResult = false;
          _finalReport = null;
        }
        _lastHostRevision = revision;
        selection = selected;
        schedule = nextSchedule;
        round = nextRound;
        matchId = nextMatch;
        seed = nextSeed;
        seconds = nextSeconds;
        countdown = nextCountdown;
        capacity = nextCapacity;
        duration = nextDuration;
        phase = nextPhase;
        players
          ..clear()
          ..addAll(nextPlayers);
        _remoteBoard = nextBoard;
        notice = msg['notice'] as String?;
        _changed();
    }
  }

  void setReady(bool ready) {
    if (isHost || !admitted || phase != RoomPhase.lobby) return;
    _send(hostPeer!, {'type': 'ready', 'ready': ready});
  }

  void start() {
    if (!canStart) return;
    notice = null;
    matchId = _random.nextInt(1 << 30);
    schedule = isParty
        ? (List<String>.of(partyGames)..shuffle(_random)).take(5).toList()
        : [selection];
    round = 0;
    for (final p in players) {
      p.total = 0;
    }
    _prepareRound();
  }

  void _prepareRound() {
    seed = _random.nextInt(1 << 30);
    seconds = sharedBoard ? 180 : duration;
    countdown = 3;
    canonicalBoard = sharedBoard ? createPuzzle(gameId, seed) : null;
    for (final p in players) {
      p.score = 0;
      p.moves = 0;
      p.outcome = 0;
      p.finishTime = 0;
    }
    _sentResult = false;
    _finalReport = null;
    _lastInput = 0;
    phase = RoomPhase.countdown;
    _clock
      ..reset()
      ..start();
    _sync();
  }

  void _tick() {
    if (_disposed) return;
    if (!isHost) {
      if (hostPeer != null && phase != RoomPhase.ended) {
        if (DateTime.now().difference(_hostSeen).inSeconds >= 12) {
          _lost(hostPeer!);
        } else {
          if (!admitted) {
            _hello();
          } else {
            _send(hostPeer!, {'type': 'ping'});
            if (_finalReport != null &&
                phase == RoomPhase.playing &&
                me?.outcome == 0) {
              _send(hostPeer!, _finalReport!);
            }
          }
        }
      }
      return;
    }
    for (final entry in _lastSeen.entries.toList()) {
      if (DateTime.now().difference(entry.value).inSeconds >= 12) {
        _lost(entry.key);
        unawaited(link.kick(entry.key));
      }
    }
    if (phase == RoomPhase.countdown) {
      countdown = max(0, 3 - _clock.elapsed.inSeconds);
      if (countdown == 0) {
        phase = RoomPhase.playing;
        _clock
          ..reset()
          ..start();
      }
    } else if (phase == RoomPhase.playing) {
      seconds = max(
        0,
        (sharedBoard ? 180 : duration) - _clock.elapsed.inSeconds,
      );
      if (seconds == 0) {
        _endRound();
        return;
      }
    }
    _sync();
  }

  void report(Puzzle puzzle, {bool force = false}) {
    if (sharedBoard || phase != RoomPhase.playing || _sentResult) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (!force && !puzzle.ended && now - _lastInput < 300) return;
    _lastInput = now;
    final msg = {
      'type': 'score',
      'match': matchId,
      'round': round,
      'score': puzzle.score,
      'moves': puzzle.moves,
      'outcome': puzzle.status,
    };
    if (puzzle.ended) {
      _sentResult = true;
      _finalReport = msg;
    }
    if (isHost) {
      _acceptScore(localId!, msg);
    } else {
      _send(hostPeer!, msg);
    }
  }

  void _acceptScore(String id, Message data) {
    if (phase != RoomPhase.playing || sharedBoard) return;
    final p = players.firstWhere((p) => p.id == id);
    if (p.outcome != 0) return;
    final score = data['score'] as int,
        moves = data['moves'] as int,
        outcome = data['outcome'] as int;
    if (score < 0 ||
        score > 100000000 ||
        moves < p.moves ||
        moves > 100000 ||
        outcome < 0 ||
        outcome > 3) {
      return;
    }
    p.score = score;
    p.moves = moves;
    p.outcome = outcome;
    if (outcome != 0) p.finishTime = _clock.elapsedMilliseconds;
    if (players.every((p) => p.outcome != 0)) {
      _endRound();
    } else {
      _sync();
    }
  }

  void tap(int cell, int expectedMoves) {
    if (!sharedBoard || phase != RoomPhase.playing || !myTurn) return;
    if (isHost) {
      _acceptTap(localId!, cell, expectedMoves);
    } else {
      _send(hostPeer!, {
        'type': 'tap',
        'match': matchId,
        'round': round,
        'cell': cell,
        'moves': expectedMoves,
      });
    }
  }

  void _acceptTap(String id, int cell, int expectedMoves) {
    final p = canonicalBoard;
    if (phase != RoomPhase.playing ||
        p == null ||
        p.ended ||
        !p.valid(cell) ||
        p.moves != expectedMoves ||
        players.indexWhere((v) => v.id == id) + 1 != p.turn) {
      return;
    }
    p.tap(cell);
    if (p.ended) {
      _endRound();
    } else {
      _sync();
    }
  }

  int compareRank(RoomPlayer a, RoomPlayer b) {
    if (sharedBoard) return b.score.compareTo(a.score);
    final clear = (b.outcome == 1 ? 1 : 0).compareTo(a.outcome == 1 ? 1 : 0);
    if (clear != 0) return clear;
    final score = b.score.compareTo(a.score);
    if (score != 0) return score;
    if (a.outcome == 1 && b.outcome == 1) {
      return a.finishTime.compareTo(b.finishTime);
    }
    return 0;
  }

  List<RoomPlayer> get ranked =>
      List<RoomPlayer>.of(players)..sort(compareRank);
  List<RoomPlayer> get standings =>
      List<RoomPlayer>.of(players)..sort((a, b) => b.total.compareTo(a.total));
  void _endRound() {
    if (phase != RoomPhase.playing) return;
    _clock.stop();
    if (sharedBoard && canonicalBoard!.won) {
      final winner = canonicalBoard!.turn;
      players[winner - 1].score = 100;
      players[winner - 1].outcome = 1;
      players[2 - winner].outcome = 2;
    }
    final ranking = ranked;
    var rank = 0;
    for (var i = 0; i < ranking.length; i++) {
      if (i > 0 && compareRank(ranking[i - 1], ranking[i]) != 0) rank = i;
      ranking[i].total += players.length - rank;
    }
    phase = RoomPhase.result;
    _sync();
  }

  bool get finalRound => round + 1 >= schedule.length;
  void next() {
    if (!isHost || phase != RoomPhase.result) return;
    if (finalRound) {
      resetLobby();
    } else {
      round++;
      _prepareRound();
    }
  }

  void resetLobby() {
    if (!isHost) return;
    phase = RoomPhase.lobby;
    schedule = [];
    round = 0;
    canonicalBoard = null;
    _clock.stop();
    for (final p in players) {
      p.ready = p.id == localId;
      p.total = 0;
      p.score = 0;
      p.outcome = 0;
      p.moves = 0;
    }
    _sync();
  }

  void _lost(String peer) {
    if (isHost) {
      final id = _peers.remove(peer);
      _lastSeen.remove(peer);
      if (id == null) return;
      players.removeWhere((p) => p.id == id);
      notice = 'playerLeft';
      resetLobby();
    } else if (peer == hostPeer && phase != RoomPhase.ended) {
      phase = RoomPhase.ended;
      _reconnecting = false;
      notice = 'connectionLost';
      _changed();
    }
  }

  Future<void> reconnect() async {
    if (_disposed || isHost || _reconnecting || joinedOffer == null) return;
    _reconnecting = true;
    notice = null;
    localId = null;
    _changed();
    try {
      if (hostPeer != null) await link.kick(hostPeer!);
      hostPeer = null;
      phase = RoomPhase.lobby;
      await connect(joinedOffer!);
      _changed();
    } catch (error) {
      phase = RoomPhase.ended;
      notice = error is EosUsageLimited ? 'mpOnlineLimited' : 'connectionLost';
      _reconnecting = false;
      _changed();
    }
  }

  void leave() {
    if (!isHost && hostPeer != null) _send(hostPeer!, {'type': 'leave'});
    if (isHost) {
      phase = RoomPhase.ended;
      notice = 'hostLeft';
      _sync();
    }
  }

  Future<void> shutdown() async {
    if (_disposed) return;
    leave();
    _disposed = true;
    _timer.cancel();
    await _sub.cancel();
    // Give the reliable transport a brief chance to flush the leave notice.
    await Future<void>.delayed(const Duration(milliseconds: 150));
    await link.dispose();
    super.dispose();
  }
}
