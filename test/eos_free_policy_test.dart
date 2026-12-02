import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzmori/multiplayer/eos_free_policy.dart';
import 'package:puzmori/multiplayer/eos_link.dart';
import 'package:puzmori/multiplayer/link.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('free approval and all five nonblank credentials are required', () {
    final credentials = List.filled(5, 'test-only');
    expect(
      EosFreePolicy.allows(
        freeServicesConfirmed: false,
        credentials: credentials,
      ),
      isFalse,
    );
    expect(
      EosFreePolicy.allows(
        freeServicesConfirmed: true,
        credentials: ['prod', 'sandbox', 'deployment', 'client', ' '],
      ),
      isFalse,
    );
    expect(
      EosFreePolicy.allows(
        freeServicesConfirmed: true,
        credentials: credentials.take(4).toList(),
      ),
      isFalse,
    );
    expect(
      EosFreePolicy.allows(
        freeServicesConfirmed: true,
        credentials: credentials,
      ),
      isTrue,
    );
  });

  test('unapproved online operations cannot initialize native EOS', () async {
    // Run in the ordinary/default test build and additionally with dummy
    // credentials but without EOS_FREE_SERVICES_CONFIRMED.
    expect(EosLink.configured, isFalse);
    const setup = MethodChannel('puzmori/eos_setup');
    var nativeCalls = 0;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(setup, (_) async {
      nativeCalls++;
      return '/fake';
    });
    final link = EosLink();
    addTearDown(() async {
      await link.dispose();
      messenger.setMockMethodCallHandler(setup, null);
    });
    await expectLater(
      link.host('Mori', 'ABC234', public: true, game: 'merge2048'),
      throwsStateError,
    );
    await expectLater(link.discover(), throwsStateError);
    await expectLater(
      link.join(const RoomOffer(id: 'test', name: 'Mori', code: 'ABC234')),
      throwsStateError,
    );
    expect(nativeCalls, 0);
  });

  test(
    'official frequency guard exposes remaining wait without extending it',
    () {
      var now = Duration.zero;
      final policy = EosFreePolicy(elapsed: () => now);
      expect(EosFreePolicy.maxRequestsPerWindow, 30);
      for (var i = 0; i < EosFreePolicy.maxRequestsPerWindow; i++) {
        policy.reserve('search');
      }
      // Independent operation budgets until an excessive request is attempted.
      policy.reserve('join');
      policy.reserve('host');
      policy.reserve('login');
      expect(policy.activeLimit, isNull);
      now = const Duration(seconds: 10);
      expect(
        () => policy.reserve('search'),
        throwsA(
          isA<EosUsageLimited>()
              .having((e) => e.source, 'source', EosLimitSource.local)
              .having((e) => e.retrySeconds, 'remaining', 50),
        ),
      );
      expect(policy.activeLimit?.retrySeconds, 50);
      now = const Duration(seconds: 59);
      expect(() => policy.reserve('join'), throwsA(isA<EosUsageLimited>()));
      expect(policy.activeLimit?.retrySeconds, 1);
      now = const Duration(minutes: 1);
      expect(policy.activeLimit, isNull);
      policy.reserve('search');
    },
  );

  test('EOS quota errors block new online operations, not forever', () {
    var now = Duration.zero;
    final policy = EosFreePolicy(elapsed: () => now);
    expect(policy.observeFailure('EOS_NoConnection'), isFalse);
    policy.reserve('search');
    expect(policy.observeFailure('EOS_TooManyRequests'), isTrue);
    expect(policy.activeLimit?.source, EosLimitSource.service);
    expect(policy.activeLimit?.retrySeconds, 60);
    for (final op in ['search', 'join', 'host', 'login']) {
      expect(() => policy.reserve(op), throwsA(isA<EosUsageLimited>()));
    }
    now = const Duration(seconds: 59);
    expect(() => policy.reserve('join'), throwsA(isA<EosUsageLimited>()));
    expect(policy.activeLimit?.retrySeconds, 1);
    now = const Duration(minutes: 1);
    expect(policy.activeLimit, isNull);
    policy.reserve('join');
    expect(policy.observeFailure('EOS_LimitExceeded'), isTrue);
    expect(() => policy.reserve('host'), throwsA(isA<EosUsageLimited>()));
  });
}
