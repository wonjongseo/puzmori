import 'dart:convert';

import 'package:get/get.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../games/catalog.dart';
import 'text.dart';
import 'progression.dart';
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
  final highContrast = false.obs;
  final reviewRequested = false.obs;
  final reminderEnabled = false.obs;
  final xp = 0.obs, total = 0.obs, wins = 0.obs;
  final seenGuides = <String>{}.obs;
  final favorites = <String>{}.obs;
  final progress = <String, String>{}.obs;
  final records = <String, Map<String, int>>{}.obs;
  final challenges = <String>{}.obs;
  final recent = <String>[].obs;
  final attendance = <String, int>{}.obs;
  final weeklyClaims = <String>{}.obs;
  final completedStages = <String>{}.obs;

  static int stageCount(String id) => id == 'match3' ? 10 : const {'brick_breaker', 'pinball'}.contains(id) ? 3 : 0;
  static int stageNumber(String id, int difficulty) => id == 'match3' ? (difficulty >= 4 ? difficulty - 3 : 0) : stageCount(id) > 0 ? difficulty : 0;
  bool stageUnlocked(String id, int difficulty) {
    final stage = stageNumber(id, difficulty);
    return stage <= 1 || completedStages.contains('$id:${stage - 1}');
  }
  bool stageCleared(String id, int difficulty) => completedStages.contains('$id:${stageNumber(id, difficulty)}');
  final roundsByDay = <String, int>{}.obs;
  final winsByDay = <String, int>{}.obs;
  bool _claiming = false;
  String get today => dayKey(DateTime.now());
  int get streak => consecutiveDays(attendance.keys, attendance.containsKey(today) ? today : shiftDay(today, -1));
  WeeklyActivity get week => weeklyActivity(roundsByDay, winsByDay, today);
  bool get canCheckIn => !attendance.containsKey(today) && !attendance.keys.any((d) => d.compareTo(today) > 0);
  bool get canClaimWeek => week.completed && !weeklyClaims.contains(weekStart(today)) && !weeklyClaims.any((d) => d.compareTo(weekStart(today)) > 0);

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
      highContrast.value = settings['highContrast'] == 'true';
      reviewRequested.value = settings['reviewRequested'] == 'true';
      reminderEnabled.value = settings['reminderEnabled'] == 'true';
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
        final key = r['k'] as String;
        final parts = key.split(':');
        if (parts.length == 3 && parts.first == 'attendance') {
          final reward = int.tryParse(parts[2]);
          if (reward == 25 || reward == 100) {
            attendance[parts[1]] = reward!;
            xp.value += reward;
          }
        } else if (parts.length == 3 && parts.first == 'stage') {
          final n = int.tryParse(parts[2]);
          if (n != null && n >= 1 && n <= stageCount(parts[1])) {
            completedStages.add('${parts[1]}:$n');
          }
        } else if (parts.length == 2 && parts.first == 'weekly') {
          if (weeklyClaims.add(parts[1])) xp.value += 150;
        } else {
          challenges.add(key);
        }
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

  Future<bool> _saveReward(String key) async {
    if (!_ready || _db == null) {
      storageWarning.value = true;
      return false;
    }
    try {
      return await _db!.transaction((tx) async {
        final previous = await tx.query('daily', where: 'k = ?', whereArgs: [key], limit: 1);
        if (previous.isNotEmpty) return false;
        if (key.startsWith('attendance:')) {
          final prefix = key.substring(0, key.lastIndexOf(':') + 1);
          final existing = await tx.query('daily', where: 'k LIKE ?', whereArgs: ['$prefix%'], limit: 1);
          if (existing.isNotEmpty) return false;
        }
        await tx.insert('daily', {'k': key});
        return true;
      });
    } catch (_) {
      storageWarning.value = true;
      return false;
    }
  }

  Future<int> checkIn() async {
    if (_claiming || !canCheckIn) return 0;
    _claiming = true;
    final date = today;
    try {
      final reward = attendanceReward(consecutiveDays(attendance.keys, shiftDay(date, -1)) + 1);
      if (!await _saveReward('attendance:$date:$reward')) return 0;
      attendance[date] = reward;
      xp.value += reward;
      return reward;
    } finally {
      _claiming = false;
    }
  }

  Future<int> claimWeek() async {
    if (_claiming || !canClaimWeek) return 0;
    _claiming = true;
    final start = weekStart(today);
    try {
      if (!await _saveReward('weekly:$start')) return 0;
      weeklyClaims.add(start);
      xp.value += 150;
      return 150;
    } finally {
      _claiming = false;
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
    final stage = stageNumber(info.id, difficulty);
    final seed = daily == null
        ? (stage > 0 ? 4099 * (games.indexOf(info) + 1) + 7919 * stage : now & 0x7fffffff)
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
    final date = dayKey(DateTime.fromMillisecondsSinceEpoch(r['created'] as int));
    roundsByDay[date] = (roundsByDay[date] ?? 0) + 1;
    winsByDay[date] = (winsByDay[date] ?? 0) + w;
    total.value++;
    wins.value += w;
    xp.value += e;
  }

  final _completed = <String>{};
  Future<int> finish(Session s) async {
    if (!s.puzzle.ended || !_completed.add(s.runId)) return 0;
    var daily = s.daily != null && s.puzzle.won && !challenges.contains(s.key);
    var earned = (s.puzzle.won ? 50 : 10) + (daily ? 100 : 0);
    final stage = stageNumber(s.puzzle.info.id, s.difficulty);
    final stageKey = s.daily == null && s.puzzle.won && stage >= 1 && stage <= stageCount(s.puzzle.info.id)
        ? '${s.puzzle.info.id}:$stage' : null;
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
          if (stageKey != null) {
            await tx.insert('daily', {'k': 'stage:$stageKey'}, conflictAlgorithm: ConflictAlgorithm.ignore);
          }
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
    if (stageKey != null) completedStages.add(stageKey);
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
    highContrast.value = false;
    reviewRequested.value = false;
    reminderEnabled.value = false;
    progress.clear();
    favorites.clear();
    recent.clear();
    records.clear();
    challenges.clear();
    attendance.clear();
    weeklyClaims.clear();
    completedStages.clear();
    roundsByDay.clear();
    winsByDay.clear();
    xp.value = 0;
    total.value = 0;
    wins.value = 0;
    _completed.clear();
  }
}
