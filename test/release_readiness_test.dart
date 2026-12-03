import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzmori/core/privacy_policy.dart';
import 'package:puzmori/core/text.dart';
import 'package:puzmori/core/progression.dart';

void main() {
  test('privacy policy covers all five supported languages', () {
    expect(privacyTitles.length, languageCodes.length);
    expect(privacyWebLabels.length, languageCodes.length);
    expect(privacySections.length, languageCodes.length);
    for (var i = 0; i < languageCodes.length; i++) {
      expect(privacySections[i].length, 7);
      expect(
        privacySections[i].every(
          (s) => s.length == 2 && s.every((v) => v.trim().isNotEmpty),
        ),
        isTrue,
      );
      final uri = privacyUri(i);
      expect(uri.scheme, 'https');
      expect(uri.host, 'wonjongseo.github.io');
      expect(uri.path, '/puzmori/privacy.html');
      expect(uri.fragment, privacyLanguages[i]);
    }
    expect(privacyUri(-1), privacyUri(0));
  });

  testWidgets('bundled policy is readable without a network or native plugin', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showPrivacyPolicy(context, 1),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('개인정보 처리방침'), findsOneWidget);
    expect(find.text('기기 내 데이터'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('streak and weekly rewards handle month, year and week boundaries', () {
    expect(shiftDay('2026-01-01', -1), '2025-12-31');
    expect(shiftDay('2028-03-01', -1), '2028-02-29');
    expect(weekStart('2026-12-03'), '2026-11-30');
    expect(
      consecutiveDays(['2026-11-30', '2026-12-01', '2026-12-02'], '2026-12-02'),
      3,
    );
    expect(attendanceReward(7), 100);
    expect(attendanceReward(8), 25);
    final week = weeklyActivity(
      {'2026-11-29': 100, '2026-11-30': 8, '2026-12-03': 7, '2026-12-04': 100},
      {'2026-11-30': 3, '2026-12-03': 2},
      '2026-12-03',
    );
    expect(week.rounds, 15);
    expect(week.wins, 5);
    expect(week.completed, isTrue);
    expect(masteryLevel(10), 3);
    expect(performancePercent(3, 2), 67);
  });
}
