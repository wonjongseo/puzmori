import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:puzmori/main.dart';
import 'package:puzmori/core/ads.dart';
import 'package:puzmori/core/store.dart';
import 'package:puzmori/games/catalog.dart';
import 'package:puzmori/games/play_screen.dart';

void main() {
  setUp(() => Get.testMode = true);
  tearDown(() => Get.reset());
  testWidgets('home, game catalog, daily and collection navigation', (
    tester,
  ) async {
    final s = PlayerStore()..language.value = 0;
    s.music.value = false;
    final ads = Ads();
    await tester.pumpWidget(Puzmori(store: s, ads: ads));
    await tester.pumpAndSettle();
    expect(find.text('puzmori'), findsOneWidget);
    await tester.tap(find.text('Games').last);
    await tester.pumpAndSettle();
    expect(find.text('50 / 50'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Sudoku');
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'Sudoku'), findsOneWidget);
    await tester.tap(find.text('Daily').last);
    await tester.pumpAndSettle();
    expect(find.text('Today’s challenges'), findsOneWidget);
    await tester.tap(find.text('Garden').last);
    await tester.pumpAndSettle();
    expect(find.text('Garden palettes'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('puzzle screen renders, pauses and resumes', (tester) async {
    final s = PlayerStore()..language.value = 0;
    s.music.value = false;
    final ads = Ads();
    final session = s.start(gameById('match3'));
    await tester.pumpWidget(
      MaterialApp(
        home: PlayScreen(session: session, store: s, ads: ads),
      ),
    );
    await tester.pump();
    expect(find.text('Bloom Match'), findsOneWidget);
    await tester.tap(find.byTooltip('Paused'));
    await tester.pump();
    expect(find.text('Paused'), findsOneWidget);
    await tester.tap(find.text('Play'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
  testWidgets(
    'all 50 game screens render on compact phones in English, Chinese and Spanish',
    (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = PlayerStore()..language.value = 0;
      store.music.value = false;
      final ads = Ads();
      for (final lang in [0, 3, 4]) {
        store.language.value = lang;
        for (final g in games) {
          await tester.pumpWidget(
            MaterialApp(
              home: PlayScreen(
                key: ValueKey('$lang:${g.id}'),
                session: store.start(g),
                store: store,
                ads: ads,
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 180));
          expect(tester.takeException(), isNull, reason: '$lang:${g.id}');
        }
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    },
  );
}
