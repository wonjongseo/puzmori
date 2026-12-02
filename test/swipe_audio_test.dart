import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzmori/core/ads.dart';
import 'package:puzmori/core/feedback.dart';
import 'package:puzmori/core/store.dart';
import 'package:puzmori/games/board_swipe.dart';
import 'package:puzmori/games/catalog.dart';
import 'package:puzmori/games/engine.dart';
import 'package:puzmori/games/play_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('swipe direction uses displacement, not final velocity', () {
    expect(swipeDirection(const Offset(80, 4)), 1);
    expect(swipeDirection(const Offset(-80, 4)), 3);
    expect(swipeDirection(const Offset(3, -60)), 0);
    expect(swipeDirection(const Offset(-3, 60)), 2);
    expect(swipeDirection(const Offset(3, 5)), isNull);
    expect(swipeDirection(const Offset(2, 70), horizontalOnly: true), isNull);
  });

  test('2048 records actual source-to-destination paths and merge', () {
    final p = createPuzzle('merge2048', 12) as NumberMerge;
    p.b = [2, 2, 0, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
    p.move(3);
    expect(p.moves, 1);
    expect(p.score, 4);
    expect(p.b[0], 4);
    expect(p.b[1], 4);
    expect(
      p.lastMotion,
      containsAll([
        (from: 0, to: 0, value: 2),
        (from: 1, to: 0, value: 2),
        (from: 3, to: 1, value: 4),
      ]),
    );
    expect(p.lastSpawned, isNotNull);
    expect(p.motionMove, p.moves);
    p.undo();
    expect(p.b, [2, 2, 0, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]);
    expect(p.moves, 0);
  });

  testWidgets(
    'board keeps taps and slow vertical swipes inside a scroll view',
    (tester) async {
      final directions = <int>[];
      var taps = 0;
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              controller: controller,
              child: Column(
                children: [
                  BoardSwipeSurface(
                    key: const ValueKey('board-test'),
                    onSwipe: (_, _, d) => directions.add(d),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => taps++,
                      child: const SizedBox(width: 260, height: 260),
                    ),
                  ),
                  const SizedBox(height: 1200),
                ],
              ),
            ),
          ),
        ),
      );
      final board = find.byKey(const ValueKey('board-test'));
      await tester.tap(board);
      expect(taps, 1);
      for (final (delta, direction) in [
        (const Offset(0, -80), 0),
        (const Offset(80, 0), 1),
        (const Offset(0, 80), 2),
        (const Offset(-80, 0), 3),
      ]) {
        await tester.timedDrag(board, delta, const Duration(milliseconds: 650));
        await tester.pumpAndSettle();
        expect(directions.last, direction);
      }
      expect(directions, [0, 1, 2, 3]);
      expect(taps, 1);
      expect(controller.offset, 0);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Number Grove plays with four board swipes, without arrow buttons',
    (tester) async {
      final s = PlayerStore()..language.value = 0;
      s.music.value = false;
      s.sound.value = false;
      s.haptic.value = false;
      final session = s.start(gameById('merge2048'));
      final p = session.puzzle as NumberMerge;
      await tester.pumpWidget(
        MaterialApp(
          home: PlayScreen(session: session, store: s, ads: Ads()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Swipe up, down, left or right'), findsOneWidget);
      for (final symbol in ['↑', '→', '↓', '←']) {
        expect(find.widgetWithText(OutlinedButton, symbol), findsNothing);
      }
      for (final (delta, target) in [
        (const Offset(0, -75), 1),
        (const Offset(75, 0), 7),
        (const Offset(0, 75), 13),
        (const Offset(-75, 0), 4),
      ]) {
        p.b = List<int>.filled(16, 0)..[5] = 8;
        final before = p.moves;
        await tester.timedDrag(
          find.byKey(const ValueKey('gesture-board')),
          delta,
          const Duration(milliseconds: 480),
        );
        await tester.pumpAndSettle();
        expect(p.moves, before + 1);
        expect(p.b[target], 8);
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets('brick paddle follows a horizontal drag before release', (
    tester,
  ) async {
    final s = PlayerStore()..language.value = 0;
    s.music.value = false;
    s.sound.value = false;
    s.haptic.value = false;
    final session = s.start(gameById('brick_breaker'));
    final p = session.puzzle;
    await tester.pumpWidget(
      MaterialApp(
        home: PlayScreen(session: session, store: s, ads: Ads()),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Play'));
    await tester.pump();
    final rect = tester.getRect(find.byKey(const ValueKey('gesture-board')));
    final gesture = await tester.startGesture(rect.center);
    await gesture.moveTo(Offset(rect.right - 5, rect.center.dy));
    await tester.pump();
    expect(p.meta[0], p.cols - 1);
    await gesture.up();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  test('two bundled AAC music tracks contain an MP4 audio container', () async {
    for (final name in ['garden', 'playful']) {
      final data = await rootBundle.load('assets/audio/$name.m4a');
      expect(data.lengthInBytes, greaterThan(20000));
      expect(
        String.fromCharCodes(
          data.buffer.asUint8List(data.offsetInBytes + 4, 4),
        ),
        'ftyp',
      );
    }
  });

  testWidgets('music can start, stop and use its own native command', (
    tester,
  ) async {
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
    await tester.runAsync(() async {
      await GameFeedback.startMusic(arcade: false, playInSilent: true);
      await GameFeedback.stopMusic();
      await GameFeedback.stopEffects();
    });
    expect(calls.map((c) => c.method), [
      'startMusic',
      'stopMusic',
      'stopEffects',
    ]);
    expect(calls.first.arguments['playInSilent'], true);
    expect(calls.first.arguments['track'], 'assets/audio/garden.m4a');
  });
}
