import 'dart:io';

import 'package:bakhli/features/social/a/settings/pages/about_screen.dart';
import 'package:bakhli/features/social/a/settings/pages/community_guidelines_screen.dart';
import 'package:bakhli/features/social/a/settings/pages/help_support_screen.dart';
import 'package:bakhli/features/social/a/settings/pages/page_parts.dart';
import 'package:bakhli/features/social/a/settings/pages/pages_strings.dart';
import 'package:bakhli/screens/privacy_policy_screen.dart';
import 'package:bakhli/screens/terms_of_service_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../../support/buddy_render.dart';
import '../../../../support/five_sizes.dart';
import '../../shared/social_test_support.dart';

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  setUp(Get.reset);
  tearDown(Get.reset);

  testWidgets('G3: intro, one card per rule, the money and selling rules red, no draft line', (t) async {
    await pumpSocial(t, const CommunityGuidelinesScreen(), size: const Size(392, 3000));
    expect(find.text(PagesStrings.guidelinesIntro), findsOneWidget);
    expect(find.byType(RuleCard), findsNWidgets(PagesStrings.guidelines.length));
    final red = t.widgetList<RuleCard>(find.byType(RuleCard)).where((c) => c.danger).map((c) => c.title).toList();
    expect(red, ['No payments between members', 'No selling trips']);
    expect(find.textContaining('Draft text'), findsNothing);
  });

  testWidgets('G5: Contact support and Send feedback on top; FAQ opens one answer at a time', (t) async {
    await pumpSocial(t, const HelpSupportScreen(), size: const Size(392, 3000));
    expect(find.byKey(HelpSupportScreen.contactKey), findsOneWidget);
    expect(find.byKey(HelpSupportScreen.feedbackKey), findsOneWidget);
    final first = PagesStrings.faq[1].items[0];
    expect(find.text(first.a), findsOneWidget, reason: 'the first plans answer starts open');
    final other = PagesStrings.faq[0].items[0];
    await t.tap(find.byKey(HelpSupportScreen.questionKey(0, 0)));
    await settle(t);
    expect(find.text(other.a), findsOneWidget);
    expect(find.text(first.a), findsNothing);
  });

  testWidgets('G6: name, tagline, legal links, Rate the app, footer', (t) async {
    await pumpSocial(t, const AboutScreen(), size: const Size(392, 1400));
    expect(find.text(PagesStrings.appName), findsOneWidget);
    expect(find.text(PagesStrings.tagline), findsOneWidget);
    for (final s in [PagesStrings.privacy, PagesStrings.terms, PagesStrings.guidelinesTitle, PagesStrings.rate]) {
      expect(find.text(s), findsOneWidget, reason: s);
    }
    expect(find.text(PagesStrings.footer), findsOneWidget);
  });

  test('G1 / G2: final text, no draft or placeholder, no follow or buddy word, no promised numbers', () {
    final privacy = File('lib/screens/privacy_policy_screen.dart').readAsStringSync();
    final terms = File('lib/screens/terms_of_service_screen.dart').readAsStringSync();
    expect(privacy, contains('Last updated: December 10, 2026'));
    expect(terms, contains('Last updated: December 10, 2026'));
    for (final src in [privacy, terms]) {
      expect(src.contains(RegExp(r'draft|lawyer|to be confirmed|number of days', caseSensitive: false)), isFalse);
      expect(src.contains(RegExp(r'followers?|budd(y|ies)', caseSensitive: false)), isFalse);
      expect(src.contains(RegExp(r'24 hours|15 days|three months|90 days', caseSensitive: false)), isFalse);
      expect('© 2026 Bakhli. All rights reserved.'.allMatches(src).length, 1);
    }
  });

  for (final size in sevenSizes) {
    for (final scale in textScales) {
      testWidgets('G1, G2, G3, G5, G6 fit at ${sizeLabel(size)} @$scale', (t) async {
        for (final page in const [PrivacyPolicyScreen(), TermsOfServiceScreen(), CommunityGuidelinesScreen(), HelpSupportScreen(), AboutScreen()]) {
          await pumpAtSize(t, page, size, textScale: scale);
          expect(t.takeException(), isNull, reason: '${page.runtimeType}');
        }
      });
    }
  }
}
