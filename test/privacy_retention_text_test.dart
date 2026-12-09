import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bakhli/screens/privacy_policy_screen.dart';

const _privacy = 'lib/screens/privacy_policy_screen.dart';
const _terms = 'lib/screens/terms_of_service_screen.dart';

const _retentionHeading = 'Data Retention and Right to Erasure';
const _retentionLine = 'Information is kept for as long as it is needed to provide the service, or as the law requires.';
const _intermediary = 'Bakhli is only an intermediary.';

String _read(String path) => File(path).readAsStringSync();

void main() {
  group('final generic legal text', () {
    for (final path in [_privacy, _terms]) {
      test('$path names no retention period, distance or tech promise', () {
        final src = _read(path);
        final numbers = RegExp(r'\b\d+\s*(km|kms|m|days?|weeks?|months?|hours?|minutes?)\b', caseSensitive: false);
        expect(numbers.allMatches(src).map((m) => m.group(0)).where((m) => m != '12 months').toList(), isEmpty);
        expect(RegExp(r'within\s+\d', caseSensitive: false).hasMatch(src), isFalse);
        expect(RegExp(r'\d+\s*%').hasMatch(src), isFalse);
        expect(RegExp(r'encrypt', caseSensitive: false).hasMatch(src), isFalse);
      });

      test('$path carries no draft, lawyer or placeholder marks', () {
        final src = _read(path);
        for (final w in ['draft', 'lawyer', 'todo', 'tbd', 'placeholder', 'lorem']) {
          expect(RegExp('\\b$w\\b', caseSensitive: false).hasMatch(src), isFalse, reason: w);
        }
        final strings = RegExp(r"'([^'\\]|\\.)*'|" r'"([^"\\]|\\.)*"').allMatches(src).map((m) => m.group(0)!);
        for (final s in strings) {
          expect(s.contains('[') || s.contains(']'), isFalse, reason: 'bracket in $s');
        }
      });
    }

    test('privacy keeps the generic retention line once, with no old period sentence', () {
      final src = _read(_privacy);
      expect(_retentionHeading.allMatches(src).length, 1);
      expect(_retentionLine.allMatches(src).length, 1);
      expect(src.contains('removed automatically after a period of time'), isFalse);
    });

    test('terms carry the intermediary clause once', () {
      final src = _read(_terms);
      expect(_intermediary.allMatches(src).length, 1);
      expect(src.contains('is not a party to anything between users'), isTrue);
    });
  });

  testWidgets('privacy screen shows the retention section', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: PrivacyPolicyScreen()));
    await tester.pump();
    await tester.scrollUntilVisible(find.text(_retentionHeading), 400, scrollable: find.byType(Scrollable).first);
    expect(find.text(_retentionHeading), findsOneWidget);
    expect(find.textContaining('as the law requires'), findsWidgets);
  });
}
