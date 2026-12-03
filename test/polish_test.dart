import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:puzmori/core/ads.dart';
import 'package:puzmori/core/feedback.dart';
import 'package:puzmori/core/store.dart';
import 'package:puzmori/core/text.dart';
import 'package:puzmori/games/catalog.dart';
import 'package:puzmori/games/engine.dart';
import 'package:puzmori/games/guide.dart';
import 'package:puzmori/games/play_screen.dart';
import 'package:puzmori/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('device language respects preferred supported languages', () {
    expect(languageForLocales([const Locale('ko', 'KR')]), 1);
    expect(languageForLocales([const Locale('ja', 'JP')]), 2);
    expect(languageForLocales([const Locale('fr'), const Locale('ja')]), 2);
    expect(languageForLocales([const Locale('fr')]), 0);
    expect(languageForLocales([const Locale('zh', 'CN')]), 3);
    expect(
      languageForLocales([
        const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
      ]),
      3,
    );
    expect(
      languageForLocales([const Locale('zh', 'TW'), const Locale('es', 'MX')]),
      4,
    );
    expect(languageForLocales([const Locale('es', 'ES')]), 4);
    expect(languageForLocales([]), 0);
  });

  test('all 50 games have five localized names, rules and tips', () {
    expect(guideTips.keys.toSet(), games.map((g) => g.id).toSet());
    for (final game in games) {
      expect(game.names.length, languageCodes.length);
      expect(game.rules.length, languageCodes.length);
      expect(game.names.every((name) => name.isNotEmpty), true);
      expect(guideTips[game.id]!.length, languageCodes.length);
      expect(game.rules.every((r) => r.isNotEmpty), true);
      expect(guideTips[game.id]!.every((r) => r.isNotEmpty), true);
    }
    for (final row in translations.values) {
      expect(row.length, languageCodes.length);
      expect(row.every((value) => value.isNotEmpty), true);
    }
  });

  test('local multiplayer is localized without retired online modes', () {
    for (final key in [
      'mpNearby',
      'mpWifi',
      'mpPermission',
      'mpOptionalCode',
      'mpEnterCode',
    ]) {
      expect(translations[key], hasLength(languageCodes.length));
      for (var i = 0; i < languageCodes.length; i++) {
        expect(tr(key, i), isNot(key));
        expect(tr(key, i), isNotEmpty);
      }
    }
    expect(
      translations.keys.where((key) => key.startsWith('mpOnline')),
      isEmpty,
    );
  });

  for (final lang in [3, 4]) {
    testWidgets('new language shows localized settings and game guide: $lang', (
      tester,
    ) async {
      Get.testMode = true;
      addTearDown(Get.reset);
      final store = PlayerStore()..language.value = 0;
      store.music.value = false;
      await tester.pumpWidget(Puzmori(store: store, ads: Ads()));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(tr('language', 0)));
      await tester.pumpAndSettle();
      for (final name in languageNames) {
        expect(find.text(name), findsOneWidget);
      }
      await tester.tap(find.widgetWithText(ChoiceChip, languageNames[lang]));
      await tester.pumpAndSettle();
      expect(store.language.value, lang);
      expect(find.text(tr('settings', lang)), findsOneWidget);
      // Close the settings modal after the manual language change.
      if (find.byType(BottomSheet).evaluate().isNotEmpty) {
        Navigator.of(tester.element(find.byType(BottomSheet))).pop();
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text(tr('games', lang)).last);
      await tester.pumpAndSettle();
      final game = gameById('match3');
      await tester.enterText(find.byType(TextField), game.name(lang));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, game.name(lang)));
      await tester.pumpAndSettle();
      expect(find.text(game.help(lang)), findsOneWidget);
      expect(find.text(guideTips[game.id]![lang]), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  }

  test('ten distinct non-silent valid PCM wave cues', () {
    final fingerprints = <int>{};
    for (final cue in GameCue.values) {
      final bytes = GameFeedback.wave(cue);
      final header = ByteData.sublistView(bytes);
      expect(String.fromCharCodes(bytes.take(4)), 'RIFF');
      expect(String.fromCharCodes(bytes.skip(8).take(4)), 'WAVE');
      expect(header.getUint32(24, Endian.little), GameFeedback.sampleRate);
      expect(header.getUint16(22, Endian.little), 1);
      expect(header.getUint16(34, Endian.little), 16);
      expect(header.getUint32(40, Endian.little), bytes.length - 44);
      expect(bytes.skip(44).any((b) => b != 0), true);
      fingerprints.add(Object.hashAll(bytes));
    }
    expect(fingerprints.length, GameCue.values.length);
  });

  test('a legal match exposes cleared cells for visual transitions', () {
    final game = createPuzzle('match3', 24) as MatchPuzzle;
    final swap = game.legalSwap()!;
    game.tap(swap.$1);
    game.tap(swap.$2);
    expect(game.moves, 1);
    expect(game.score, greaterThan(0));
    expect(game.lastCleared, isNotEmpty);
    expect(game.lastCleared.every(game.valid), true);
  });

  testWidgets('feedback settings send only enabled channels', (tester) async {
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(GameFeedback.channel, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(GameFeedback.channel, null),
    );
    await GameFeedback.play(GameCue.match, sound: false, haptic: false);
    expect(calls, isEmpty);
    await GameFeedback.play(GameCue.match, sound: false, haptic: true);
    expect(calls.single.arguments['sound'], isNull);
    expect(calls.single.arguments['haptic'], true);
    await GameFeedback.play(GameCue.win, sound: true, haptic: false);
    expect(calls.last.arguments['sound'], isA<Uint8List>());
    expect(calls.last.arguments['haptic'], false);
    await GameFeedback.stop();
    expect(calls.last.method, 'stop');
  });

  testWidgets('Korean first-play guide opens and can be reopened', (
    tester,
  ) async {
    Get.testMode = true;
    addTearDown(Get.reset);
    final store = PlayerStore()..language.value = 1;
    store.music.value = false;
    final ads = Ads();
    await tester.pumpWidget(Puzmori(store: store, ads: ads));
    await tester.pumpAndSettle();
    await tester.tap(find.text('게임').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '블룸 매치');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, '블룸 매치'));
    await tester.pumpAndSettle();
    expect(find.text('목표와 규칙'), findsOneWidget);
    expect(find.text('조작 방법과 팁'), findsOneWidget);
    await tester.tap(find.text('게임 시작!'));
    await tester.pumpAndSettle();
    expect(store.seenGuides.contains('match3'), true);
    expect(find.byType(PlayScreen), findsOneWidget);
    expect(find.text('점수'), findsOneWidget);
    await tester.tap(find.byTooltip('게임 방법').first);
    await tester.pumpAndSettle();
    expect(find.text('조작 방법과 팁'), findsOneWidget);
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
