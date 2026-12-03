import 'package:flutter_test/flutter_test.dart';
import 'package:puzmori/core/support.dart';
import 'package:puzmori/core/text.dart';

void main() {
  test(
    'support drafts use the configured address and encode multilingual text',
    () {
      for (var lang = 0; lang < languageCodes.length; lang++) {
        for (final bug in [true, false]) {
          final subject = supportSubject(lang, bug: bug);
          final body = supportBody(lang, bug: bug, platform: 'android');
          final uri = supportUri(subject, body);
          expect(uri.scheme, 'mailto');
          expect(uri.path, supportAddress);
          expect(uri.queryParameters['subject'], subject);
          expect(uri.queryParameters['body'], body);
          expect(body, contains('android'));
          expect(
            subject,
            contains(tr(bug ? 'supportBug' : 'supportInquiry', lang)),
          );
        }
      }
    },
  );
  test('all support translations are present', () {
    for (final entry in translations.entries.where(
      (e) => e.key.startsWith('support'),
    )) {
      expect(entry.value.length, languageCodes.length);
      expect(entry.value.every((v) => v.trim().isNotEmpty), isTrue);
    }
  });
}
