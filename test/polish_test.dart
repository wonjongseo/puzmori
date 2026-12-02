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
    expect(languageForLocales([]), 0);
  });

  test('all 50 games have three localized rules and tips', () {
    expect(guideTips.keys.toSet(), games.map((g) => g.id).toSet());
    for (final game in games) {
      expect(game.rules.length, 3);
      expect(guideTips[game.id]!.length, 3);
      expect(game.rules.every((r) => r.isNotEmpty), true);
      expect(guideTips[game.id]!.every((r) => r.isNotEmpty), true);
    }
    for (final row in translations.values) {
      expect(row.length, 3);
      expect(row.every((value) => value.isNotEmpty), true);
    }
  });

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
