import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzmori/core/ads.dart';
import 'package:puzmori/core/store.dart';
import 'package:puzmori/games/catalog.dart';
import 'package:puzmori/games/engine.dart';
import 'package:puzmori/multiplayer/lan_link.dart';
import 'package:puzmori/multiplayer/link.dart';
import 'package:puzmori/multiplayer/match.dart';
import 'package:puzmori/multiplayer/multiplayer_screen.dart';

Future<void> until(
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 6),
}) async {
  final watch = Stopwatch()..start();
  while (!condition()) {
    if (watch.elapsed > timeout) fail('Multiplayer condition timed out');
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

RoomOffer offerFor(LanLink link, String code) {
  final port = link.boundPort!;
  return RoomOffer(id: '127.0.0.1:$port', name: 'Host', code: code);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('puzmori/lan');
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => null);
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test(
    '49 catalog games have an explicit multiplayer ruleset; duel is same-device only',
    () {
      expect(raceGames.intersection(boardGames), isEmpty);
      expect(games.where((g) => multiplayerGame(g.id)).length, 49);
      expect(multiplayerGame('duel'), isFalse);
      for (final id in [...raceGames, ...boardGames]) {
        expect(games.any((g) => g.id == id), isTrue);
        expect(
          createPuzzle(id, 42).snapshot(),
          createPuzzle(id, 42).snapshot(),
          reason: id,
        );
      }
      expect(partyGames.every(raceGames.contains), isTrue);
    },
  );
  test(
    'packet schema, capacity and nickname bounds reject malformed versions',
    () {
      expect(
        RoomLink.decode(RoomLink.encode({'type': 'ping'}))['v'],
        protocolVersion,
      );
      expect(
        () => RoomLink.decode('{"type":"ping","v":2}'),
        throwsFormatException,
      );
      expect(
        () => RoomLink.encode({'type': 'data', 'x': 'x' * maxMessageBytes}),
        throwsFormatException,
      );
      expect(cleanName('   test\n\u0000  '), 'test');
      for (var i = 0; i < 1000; i++) {
        expect(roomCode(), matches(RegExp(r'^[2-9A-HJ-NP-Z]{6}$')));
      }
    },
  );

  test(
    'real TCP admission, ready, turn authority, full state sync and reconnect',
    () async {
      final hostLink = LanLink(), guestLink = LanLink();
      final host = MultiplayerMatch(
        hostLink,
        nickname: 'Host',
        isHost: true,
        code: 'ABC234',
        selection: 'tic_tac_toe',
        capacity: 4,
      );
      final guest = MultiplayerMatch(
        guestLink,
        nickname: 'Guest',
        isHost: false,
        code: 'ABC234',
        selection: 'merge2048',
      );
      addTearDown(() async {
        await guest.shutdown();
        await host.shutdown();
      });
      await host.host();
      await guest.connect(offerFor(hostLink, 'ABC234'));
      await until(() => guest.admitted && guest.players.length == 2);
      expect(host.capacity, 2);
      expect(host.canStart, isFalse);
      guest.setReady(true);
      await until(() => host.canStart);
      host.start();
      await until(() => guest.phase == RoomPhase.playing);
      expect(guest.seed, host.seed);
      expect(guest.myTurn, isFalse);
      // A guest bypassing the UI still cannot play the host's turn.
      await guestLink.send('host', {
        'type': 'tap',
        'match': guest.matchId,
        'round': guest.round,
        'moves': 0,
        'cell': 4,
      });
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(host.canonicalBoard!.moves, 0);
      host.tap(0, 0);
      await until(() => guest.board?['moves'] == 1);
      guest.tap(3, 1);
      await until(() => host.canonicalBoard!.moves == 2);
      host.tap(1, 2);
      await until(() => guest.board?['moves'] == 3);
      guest.tap(4, 3);
      await until(() => host.canonicalBoard!.moves == 4);
      host.tap(2, 4);
      await until(() => guest.phase == RoomPhase.result);
      expect(guest.ranked.first.name, 'Host');
      expect(host.canonicalBoard!.won, isTrue);
      expect(guest.board?['b'], host.board?['b']);
      host.next();
      await until(() => guest.phase == RoomPhase.lobby);
      // Disconnect and rejoin the same room rather than inventing a result.
      await guestLink.kick('host');
      await until(() => host.players.length == 1);
      await until(
        () => guest.phase == RoomPhase.ended,
        timeout: const Duration(seconds: 14),
      );
      await guest.reconnect();
      await until(() => guest.admitted && guest.players.length == 2);
      expect(host.phase, RoomPhase.lobby);
      expect(host.canStart, isFalse);
    },
  );

  test('wrong room code never admits the guest', () async {
    final h = LanLink(), g = LanLink();
    final host = MultiplayerMatch(
      h,
      nickname: 'Host',
      isHost: true,
      code: 'ABC234',
      selection: 'merge2048',
    );
    final guest = MultiplayerMatch(
      g,
      nickname: 'Visitor',
      isHost: false,
      code: 'ABC235',
      selection: 'merge2048',
    );
    addTearDown(() async {
      await guest.shutdown();
      await host.shutdown();
    });
    await host.host();
    await guest.connect(offerFor(h, 'ABC234'));
    await until(() => guest.phase == RoomPhase.ended);
    expect(guest.admitted, isFalse);
    expect(host.players.length, 1);
  });

  test(
    'four-player party uses a shared seed, five distinct rounds and rank points',
    () async {
      final h = LanLink();
      final host = MultiplayerMatch(
        h,
        nickname: 'Host',
        isHost: true,
        code: 'PARTY2',
        selection: 'party',
        capacity: 4,
      );
      final guests = <MultiplayerMatch>[];
      addTearDown(() async {
        for (final g in guests) {
          await g.shutdown();
        }
        await host.shutdown();
      });
      await host.host();
      for (var i = 0; i < 3; i++) {
        final g = MultiplayerMatch(
          LanLink(),
          nickname: 'Friend$i',
          isHost: false,
          code: 'PARTY2',
          selection: 'merge2048',
        );
        guests.add(g);
        await g.connect(offerFor(h, 'PARTY2'));
        await until(() => g.admitted);
        g.setReady(true);
      }
      await until(() => host.canStart);
      host.start();
      await until(() => guests.every((g) => g.phase == RoomPhase.playing));
      expect(host.schedule.toSet().length, 5);
      for (final g in guests) {
        expect(g.seed, host.seed);
        expect(g.schedule, host.schedule);
      }
      final p = createPuzzle(host.gameId, host.seed)
        ..score = 50
        ..status = 1;
      host.report(p, force: true);
      for (var i = 0; i < 3; i++) {
        final g = guests[i];
        final p = createPuzzle(g.gameId, g.seed)
          ..score = 100 + i * 10
          ..status = 1;
        g.report(p, force: true);
      }
      await until(
        () =>
            host.phase == RoomPhase.result &&
            guests.every((g) => g.phase == RoomPhase.result),
      );
      expect(host.standings.first.name, 'Friend2');
      expect(host.standings.first.total, 4);
      expect(host.standings.last.total, 1);
      host.next();
      await until(() => guests.every((g) => g.round == 1));
      expect(host.phase, RoomPhase.countdown);
      expect(host.standings.first.total, 4);
    },
  );

  testWidgets(
    'localized multiplayer entry displays modes and safe offline options',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final createButton = find.ancestor(
        of: find.text('방 만들기'),
        matching: find.byWidgetPredicate((widget) => widget is FilledButton),
      );
      final store = PlayerStore()..language.value = 1;
      await tester.pumpWidget(
        MaterialApp(
          home: MultiplayerScreen(store: store, ads: Ads()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('친구와 플레이'), findsOneWidget);
      expect(find.text('근거리'), findsOneWidget);
      expect(find.text('방 만들기'), findsWidgets);
      // Default builds remain usable with local modes, but native EOS is not
      // contacted until a developer explicitly approves the free services.
      await tester.tap(find.text('온라인'));
      await tester.pumpAndSettle();
      expect(find.textContaining('EOS 무료 서비스 확인'), findsOneWidget);
      final disabled = tester.widget<FilledButton>(createButton);
      expect(disabled.onPressed, isNull);
      await tester.tap(find.text('Wi-Fi'));
      await tester.pumpAndSettle();
      expect(find.text('방 만들기'), findsWidgets);
      expect(tester.widget<FilledButton>(createButton).onPressed, isNotNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    },
  );
}
