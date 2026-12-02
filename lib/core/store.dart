import 'dart:convert';

import 'package:get/get.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../games/catalog.dart';
import 'text.dart';
import '../games/engine.dart';

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
int daySeed(String day) => int.parse(day.replaceAll('-', ''));
List<GameInfo> dailyGames(String day) {
  final eligible = games.where((g) => !g.twoPlayers && !g.live).toList();
  final n = daySeed(day);
  return [
    for (var i = 0; i < 3; i++) eligible[(n * 7 + i * 11) % eligible.length],
  ];
}

class Session {
  Session({
    required this.runId,
    required this.puzzle,
    required this.difficulty,
    this.daily,
    this.seconds = 0,
    this.hints = 3,
  });
  final String runId;
  final Puzzle puzzle;
  final int difficulty;
  final String? daily;
  int seconds;
  int hints;
  String get key => daily == null ? puzzle.info.id : '$daily:${puzzle.info.id}';
  Map<String, dynamic> toJson() => {
    'run': runId,
    'difficulty': difficulty,
    'daily': daily,
    'seconds': seconds,
    'hints': hints,
    'state': puzzle.snapshot(),
  };
  static Session decode(String raw) {
    final m = jsonDecode(raw) as Map<String, dynamic>;
    final state = Map<String, dynamic>.from(m['state'] as Map);
    final puzzle = createPuzzle(
      state['id'] as String,
      state['seed'] as int,
      difficulty: m['difficulty'] as int,
    );
    puzzle.restore(state);
    return Session(
      runId: m['run'] as String,
      puzzle: puzzle,
      difficulty: m['difficulty'] as int,
      daily: m['daily'] as String?,
      seconds: m['seconds'] as int,
      hints: m['hints'] as int? ?? 3,
    );
  }
}

class PlayerStore extends GetxController {
  PlayerStore({DatabaseFactory? factory, String? directory})
    : _factory = factory,
      _directory = directory;
  final DatabaseFactory? _factory;
  final String? _directory;
  Database? _db;
  final language = deviceLanguage().obs,
      theme = 0.obs,
      sound = true.obs,
      haptic = true.obs;
  final music = true.obs, soundInSilent = true.obs;
  final xp = 0.obs, total = 0.obs, wins = 0.obs;
  final seenGuides = <String>{}.obs;
  final favorites = <String>{}.obs;
  final progress = <String, String>{}.obs;
  final records = <String, Map<String, int>>{}.obs;
  final challenges = <String>{}.obs;
  final recent = <String>[].obs;
  final storageWarning = false.obs;
  bool _ready = false;
  int _runCounter = 0;
  int get level => 1 + xp.value ~/ 250;
  Future<void> open() async {
    try {
      final factory = _factory ?? databaseFactory;
      _db = await factory.openDatabase(
        p.join(_directory ?? await factory.getDatabasesPath(), 'puzmori_v1.db'),
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, v) async {
            await db.execute(
              'CREATE TABLE settings (k TEXT PRIMARY KEY, v TEXT NOT NULL)',
            );
            await db.execute(
              'CREATE TABLE progress (k TEXT PRIMARY KEY, payload TEXT NOT NULL, updated INTEGER NOT NULL)',
            );
            await db.execute(
              'CREATE TABLE results (run TEXT PRIMARY KEY, game TEXT NOT NULL, score INTEGER NOT NULL, won INTEGER NOT NULL, seconds INTEGER NOT NULL, xp INTEGER NOT NULL, day TEXT, created INTEGER NOT NULL)',
            );
            await db.execute('CREATE TABLE daily (k TEXT PRIMARY KEY)');
          },
        ),
      );
      final settings = {
        for (final r in await _db!.query('settings'))
          r['k'] as String: r['v'] as String,
      };
      language.value =
          (int.tryParse(settings['language'] ?? '') ?? deviceLanguage())
              .clamp(0, languageCodes.length - 1)
              .toInt();
      theme.value = (int.tryParse(settings['theme'] ?? '') ?? 0)
          .clamp(0, 2)
          .toInt();
      sound.value = settings['sound'] != 'false';
      music.value = settings['music'] != 'false';
      soundInSilent.value = settings['soundInSilent'] != 'false';
      haptic.value = settings['haptic'] != 'false';
      seenGuides.addAll(
        (jsonDecode(settings['seenGuides'] ?? '[]') as List)
            .whereType<String>(),
      );
      final f = jsonDecode(settings['favorites'] ?? '[]') as List;
      favorites.addAll(f.whereType<String>());
      recent.addAll(
        (jsonDecode(settings['recent'] ?? '[]') as List).whereType<String>(),
      );
      for (final r in await _db!.query('progress')) {
        try {
          final s = Session.decode(r['payload'] as String);
          if (!s.puzzle.ended) {
            progress[r['k'] as String] = r['payload'] as String;
          }
        } catch (_) {
          storageWarning.value = true;
        }
      }
      for (final r in await _db!.query('daily')) {
        challenges.add(r['k'] as String);
      }
      for (final r in await _db!.query('results')) {
        _addStats(r);
      }
      _ready = true;
    } catch (_) {
      storageWarning.value = true;
    }
  }

  Future<void> setting(String k, String value) async {
    try {
      await _db?.insert('settings', {
        'k': k,
        'v': value,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    } catch (_) {
      storageWarning.value = true;
    }
  }

  Future<void> markGuideSeen(String id) async {
    if (seenGuides.add(id)) {
      await setting('seenGuides', jsonEncode(seenGuides.toList()));
    }
  }

  Future<void> favorite(String id) async {
    if (favorites.contains(id)) {
      favorites.remove(id);
    } else {
      favorites.add(id);
    }
    await setting('favorites', jsonEncode(favorites.toList()));
  }

  Session? resume(String key) {
    final raw = progress[key];
    if (raw == null) return null;
    try {
      return Session.decode(raw);
    } catch (_) {
      progress.remove(key);
      storageWarning.value = true;
      return null;
    }
  }

  Session start(GameInfo info, {String? daily, int difficulty = 1}) {
    final now = DateTime.now().microsecondsSinceEpoch;
    final seed = daily == null
        ? now & 0x7fffffff
        : (daySeed(daily) * 53 + games.indexOf(info) * 117) & 0x7fffffff;
    return Session(
      runId: '$now-${_runCounter++}',
      puzzle: createPuzzle(info.id, seed, difficulty: difficulty),
      difficulty: difficulty,
      daily: daily,
    );
  }

  Future<void> visit(String id) async {
    recent.remove(id);
    recent.insert(0, id);
    if (recent.length > 10) recent.removeLast();
    await setting('recent', jsonEncode(recent.toList()));
  }

  Future<void> save(Session s) async {
    if (s.puzzle.ended) return;
    final payload = jsonEncode(s.toJson());
    progress[s.key] = payload;
    try {
      await _db?.insert('progress', {
        'k': s.key,
        'payload': payload,
        'updated': DateTime.now().millisecondsSinceEpoch,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    } catch (_) {
      storageWarning.value = true;
    }
  }

  void _addStats(Map<String, Object?> r) {
    final id = r['game'] as String,
        n = r['score'] as int,
        w = r['won'] as int,
        e = r['xp'] as int;
    final a = records[id] ?? {'best': 0, 'played': 0, 'wins': 0, 'seconds': 0};
    records[id] = {
      'best': n > (a['best'] ?? 0) ? n : a['best'] ?? 0,
      'played': (a['played'] ?? 0) + 1,
      'wins': (a['wins'] ?? 0) + w,
      'seconds': (a['seconds'] ?? 0) + (r['seconds'] as int),
    };
    total.value++;
    wins.value += w;
    xp.value += e;
  }

  final _completed = <String>{};
  Future<int> finish(Session s) async {
    if (!s.puzzle.ended || !_completed.add(s.runId)) return 0;
    var daily = s.daily != null && s.puzzle.won && !challenges.contains(s.key);
    var earned = (s.puzzle.won ? 50 : 10) + (daily ? 100 : 0);
    final data = <String, Object?>{
      'run': s.runId,
      'game': s.puzzle.info.id,
      'score': s.puzzle.score,
      'won': s.puzzle.won ? 1 : 0,
      'seconds': s.seconds,
      'xp': earned,
      'day': s.daily,
      'created': DateTime.now().millisecondsSinceEpoch,
    };
    try {
      if (_ready && _db != null) {
        final inserted = await _db!.transaction((tx) async {
          final old = await tx.query(
            'results',
            where: 'run = ?',
            whereArgs: [s.runId],
            limit: 1,
          );
          if (old.isNotEmpty) return false;
          if (s.daily != null && s.puzzle.won) {
            daily = (await tx.query(
              'daily',
              where: 'k = ?',
              whereArgs: [s.key],
              limit: 1,
            )).isEmpty;
            earned = 50 + (daily ? 100 : 0);
            data['xp'] = earned;
          }
          await tx.insert('results', data);
          if (daily) {
            await tx.insert('daily', {
              'k': s.key,
            }, conflictAlgorithm: ConflictAlgorithm.ignore);
          }
          await tx.delete('progress', where: 'k = ?', whereArgs: [s.key]);
          return true;
        });
        if (!inserted) return 0;
      }
    } catch (_) {
      storageWarning.value = true;
    }
    progress.remove(s.key);
    if (daily) challenges.add(s.key);
    _addStats(data);
    return earned;
  }

  Future<void> closeDatabase() async {
    await _db?.close();
    _db = null;
    _ready = false;
  }

  Future<void> clearAll() async {
    try {
      await _db?.transaction((tx) async {
        for (final t in ['settings', 'progress', 'results', 'daily']) {
          await tx.delete(t);
        }
      });
    } catch (_) {
      storageWarning.value = true;
      return;
    }
    language.value = deviceLanguage();
    seenGuides.clear();
    theme.value = 0;
    sound.value = true;
    music.value = true;
    soundInSilent.value = true;
    haptic.value = true;
    progress.clear();
    favorites.clear();
    recent.clear();
    records.clear();
    challenges.clear();
    xp.value = 0;
    total.value = 0;
    wins.value = 0;
    _completed.clear();
  }
}
