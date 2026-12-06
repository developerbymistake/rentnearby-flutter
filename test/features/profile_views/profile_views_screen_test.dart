import 'dart:io';

import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/trip/widgets/trip_plan_header.dart';
import 'package:bakhli/features/outings/models/outing_inbox_models.dart';
import 'package:bakhli/features/people/widgets/locked_person_card.dart';
import 'package:bakhli/features/people/widgets/person_portrait_card.dart';
import 'package:bakhli/features/profile_views/profile_views_screen.dart';
import 'package:bakhli/features/profile_views/profile_views_strings.dart';
import 'package:bakhli/widgets/empty_section_line.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../support/buddy_render.dart';
import '../../support/five_sizes.dart';
import '../outings/data/fake_outing_transport.dart';
import '../social/shared/social_test_support.dart';

const _path = '/social/profile-views';

final _pages = [GetPage(name: AppRoutes.traveller, page: () => Scaffold(body: Text('TRAVELLER ${(Get.arguments as Map)['userId']}')))];

Future<SocialFakeServer> _open(WidgetTester t, Object? body, {int status = 200, Size size = const Size(392, 800), double scale = 1.0}) async {
  final server = installServer();
  server.on('GET', _path, body, status: status);
  await pumpSocial(t, const ProfileViewsScreen(), size: size, textScale: scale, pages: _pages);
  return server;
}

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  setUp(() {
    Get.reset();
    putSeeker();
  });
  tearDown(Get.reset);

  test('a free answer carries no person (nothing on the phone to unblur)', () {
    final v = ProfileViews.fromJson(sample('profile_views_free.json'));
    expect(v.plus, isFalse);
    expect(v.items.every((r) => r.person == null), isTrue);
    expect(ProfileViews.fromJson(sample('profile_views_plus.json')).items.single.person!.firstName, 'Aman');
  });

  testWidgets('PV1 free: big count, blurred locked cards, "9 people viewed you" and Unlock', (t) async {
    await _open(t, sample('profile_views_free.json'));
    expect(find.byKey(ProfileViewsScreen.countKey), findsOneWidget);
    expect(find.text('9'), findsOneWidget);
    expect(find.byKey(ProfileViewsScreen.cardKey(0)), findsOneWidget);
    expect(find.byKey(ProfileViewsScreen.cardKey(1)), findsOneWidget);
    expect(find.byType(ImageFiltered), findsNWidgets(2));
    expect(find.byType(LockedPersonCard), findsNWidgets(2), reason: 'the shared locked card of the people kit');
    expect(find.byIcon(Icons.lock_rounded), findsNWidgets(2));
    expect(find.text(ProfileViewsStrings.viewedYou(9)), findsOneWidget);
    expect(find.byKey(ProfileViewsScreen.unlockKey), findsOneWidget);
    expect(find.textContaining('Aman'), findsNothing);
  });

  testWidgets('PV2 Plus: name and age on each card, the Plus tag, a tap opens the profile', (t) async {
    await _open(t, {...sample('profile_views_plus.json'), 'nextCursor': null});
    expect(find.text('Aman'), findsOneWidget, reason: 'G10: name only');
    expect(find.text('Aman, 27'), findsNothing);
    expect(find.byType(PersonPortraitCard), findsOneWidget, reason: 'the shared traveller card');
    expect(find.byType(BlurredPersonFigure), findsNothing, reason: 'blur is the locked card only (the crown has its own small shadow)');
    expect(find.byType(LockedPersonCard), findsNothing);
    expect(find.byKey(ProfileViewsScreen.unlockKey), findsNothing);
    expect(find.text(ProfileViewsStrings.plus), findsOneWidget);
    await t.tap(find.byKey(ProfileViewsScreen.cardKey(0)));
    await settle(t);
    expect(find.text('TRAVELLER 11111111-1111-4111-8111-111111111111'), findsOneWidget);
  });

  testWidgets('PV1 / PV2 (UIC-8): the header has no title; the count row alone carries the words', (t) async {
    await _open(t, sample('profile_views_free.json'));
    expect(find.text(ProfileViewsStrings.title), findsOneWidget);
    expect(find.descendant(of: find.byKey(ProfileViewsScreen.countKey), matching: find.text(ProfileViewsStrings.title)), findsOneWidget);
  });

  testWidgets('G23: back arrow on the page background, no blue header bar', (t) async {
    await _open(t, sample('profile_views_free.json'));
    expect(find.byKey(FlowHeader.backKey), findsOneWidget);
    expect(find.byType(TripFlowHeader), findsNothing);
  });

  test('PV paging (UIC-9): the end of the grid uses the shared LoadMoreFooter, no raw spinner', () {
    final src = File('lib/features/profile_views/profile_views_screen.dart').readAsStringSync();
    expect(src, contains('LoadMoreFooter(loading: true)'));
    expect(src, isNot(contains('CircularProgressIndicator')));
  });

  testWidgets('PVe: no views = the count row and one line, no card, no bottom bar', (t) async {
    await _open(t, {'count': 0, 'plus': false, 'items': [], 'nextCursor': null});
    expect(find.byKey(ProfileViewsScreen.countKey), findsOneWidget);
    expect(find.byType(EmptySectionLine), findsOneWidget);
    expect(find.text(ProfileViewsStrings.noViews), findsOneWidget);
    expect(find.byType(StateCard), findsNothing);
    expect(find.byKey(ProfileViewsScreen.gridKey), findsNothing);
    expect(find.byKey(ProfileViewsScreen.barKey), findsNothing);
  });

  testWidgets('PV1 free: a locked card opens the Plus sheet', (t) async {
    await _open(t, sample('profile_views_free.json'));
    await t.tap(find.byKey(ProfileViewsScreen.cardKey(0)));
    await settle(t);
    expect(find.byKey(const ValueKey('plus_sheet_profileViews')), findsOneWidget);
    expect(find.textContaining('TRAVELLER'), findsNothing);
  });

  testWidgets('a load error shows Retry', (t) async {
    await _open(t, null, status: 500);
    expect(find.text('Retry'), findsOneWidget);
  });

  for (final size in sevenSizes) {
    for (final scale in textScales) {
      testWidgets('PV1 and PV2 fit at ${sizeLabel(size)} @$scale', (t) async {
        await _open(t, sample('profile_views_free.json'), size: size, scale: scale);
        expect(t.takeException(), isNull);
        await _open(t, {...sample('profile_views_plus.json'), 'nextCursor': null}, size: size, scale: scale);
        expect(t.takeException(), isNull);
      });
    }
  }
}
