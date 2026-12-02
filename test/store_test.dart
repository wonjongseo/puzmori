import 'dart:io';
import 'dart:ffi';
import 'package:sqlite3/open.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:puzmori/core/store.dart';
import 'package:puzmori/games/catalog.dart';

void main() {
  late Directory folder;
  setUpAll(() {
    sqfliteFfiInit();
    if (Platform.isLinux) {
      open.overrideFor(
        OperatingSystem.linux,
        () => DynamicLibrary.open('libsqlite3.so.0'),
      );
    }
  });
  setUp(() async {
    folder = await Directory.systemTemp.createTemp('puzmori_test');
  });
  tearDown(() async {
    await folder.delete(recursive: true);
  });
  test('new language selections survive SQLite reopen', () async {
    for (final lang in [3, 4]) {
      final first = PlayerStore(
        factory: databaseFactoryFfiNoIsolate,
        directory: folder.path,
      );
      await first.open();
      await first.setting('language', '$lang');
      await first.closeDatabase();
      final restored = PlayerStore(
        factory: databaseFactoryFfiNoIsolate,
        directory: folder.path,
      );
      await restored.open();
      expect(restored.language.value, lang);
      await restored.closeDatabase();
    }
  });
  test(
    'sqlite settings, progress, results and once-only daily XP survive restart',
    () async {
      final first = PlayerStore(
        factory: databaseFactoryFfiNoIsolate,
        directory: folder.path,
      );
      await first.open();
      expect(first.storageWarning.value, false);
      await first.setting('language', '2');
      await first.setting('music', 'false');
      await first.setting('soundInSilent', 'false');
      await first.favorite('sudoku');
      await first.markGuideSeen('match3');
      final active = first.start(gameById('sudoku'));
      active.seconds = 17;
      active.hints = 2;
      await first.save(active);
      final day = '2026-12-01';
      final a = first.start(gameById('pipe'), daily: day);
      final b = first.start(gameById('pipe'), daily: day);
      a.puzzle.win();
      b.puzzle.win();
      final earned = await Future.wait([first.finish(a), first.finish(b)]);
      expect(earned.reduce((a, b) => a + b), 200);
      expect(await first.finish(a), 0);
      await first.closeDatabase();
      final restored = PlayerStore(
        factory: databaseFactoryFfiNoIsolate,
        directory: folder.path,
      );
      await restored.open();
      expect(restored.storageWarning.value, false);
      expect(restored.language.value, 2);
      expect(restored.music.value, false);
      expect(restored.soundInSilent.value, false);
      expect(restored.favorites.contains('sudoku'), true);
      expect(restored.seenGuides.contains('match3'), true);
      expect(restored.resume('sudoku')!.seconds, 17);
      expect(restored.resume('sudoku')!.hints, 2);
      expect(restored.xp.value, 200);
      expect(restored.total.value, 2);
      expect(restored.challenges.contains('$day:pipe'), true);
      expect(await restored.finish(a), 0);
      await restored.clearAll();
      await restored.closeDatabase();
      final empty = PlayerStore(
        factory: databaseFactoryFfiNoIsolate,
        directory: folder.path,
      );
      await empty.open();
      expect(empty.total.value, 0);
      expect(empty.progress, isEmpty);
      expect(empty.favorites, isEmpty);
      expect(empty.seenGuides, isEmpty);
      expect(empty.music.value, true);
      expect(empty.soundInSilent.value, true);
      await empty.closeDatabase();
    },
  );
}
