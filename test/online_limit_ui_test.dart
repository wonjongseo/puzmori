import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzmori/core/ads.dart';
import 'package:puzmori/core/store.dart';
import 'package:puzmori/multiplayer/eos_free_policy.dart';
import 'package:puzmori/multiplayer/eos_link.dart';
import 'package:puzmori/multiplayer/multiplayer_screen.dart';

void main() {
  testWidgets('online limits show a countdown and working local-mode actions', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(420, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var now = Duration.zero;
    final policy = EosFreePolicy(elapsed: () => now);
    policy.observeFailure('EOS_TooManyRequests');
    final store = PlayerStore()..language.value = 1;
    await tester.pumpWidget(
      MaterialApp(
        home: MultiplayerScreen(
          store: store,
          ads: Ads(),
          onlineLimitReader: () => policy.activeLimit,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final card = find.byKey(const ValueKey('online-limit-card'));
    final createButton = find.ancestor(
      of: find.text('방 만들기'),
      matching: find.byWidgetPredicate((widget) => widget is FilledButton),
    );

    Future<void> selectOnline() async {
      await tester.tap(find.text('온라인'));
      await tester.pumpAndSettle();
    }

    if (!EosLink.configured) await selectOnline();
    expect(card, findsOneWidget);
    expect(find.text('온라인 이용 제한'), findsOneWidget);
    expect(find.text('60초 후 다시 시도'), findsOneWidget);
    expect(find.textContaining('추가 요금은 없어요'), findsOneWidget);
    expect(find.textContaining('하루 사용량'), findsNothing);
    expect(tester.widget<FilledButton>(createButton).onPressed, isNull);
    if (EosLink.configured) {
      final random = find.ancestor(
        of: find.text('온라인 랜덤 대전'),
        matching: find.byWidgetPredicate((widget) => widget is FilledButton),
      );
      expect(tester.widget<FilledButton>(random).onPressed, isNull);
    }
    now = const Duration(seconds: 23);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('37초 후 다시 시도'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('online-limit-wifi')));
    await tester.pumpAndSettle();
    expect(card, findsNothing);
    expect(tester.widget<FilledButton>(createButton).onPressed, isNotNull);

    // Going back online cannot bypass the policy or reset the wait.
    await selectOnline();
    expect(find.text('37초 후 다시 시도'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('online-limit-nearby')));
    await tester.pumpAndSettle();
    expect(card, findsNothing);
    expect(tester.widget<FilledButton>(createButton).onPressed, isNotNull);

    await selectOnline();
    expect(card, findsOneWidget);
    now = const Duration(minutes: 1);
    await tester.pump(const Duration(seconds: 1));
    expect(card, findsNothing);
    expect(
      tester.widget<FilledButton>(createButton).onPressed != null,
      EosLink.configured,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
