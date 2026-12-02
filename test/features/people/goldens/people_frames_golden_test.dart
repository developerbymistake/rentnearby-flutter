import 'dart:convert';
import 'dart:io';

import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/features/buddy/buddies/buddies_strings.dart';
import 'package:bakhli/features/buddy/buddies/widgets/block_dialog.dart';
import 'package:bakhli/features/buddy/shared/widgets/menu_row.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/explore/home/recommended_rail.dart';
import 'package:bakhli/features/explore/models/explore_models.dart';
import 'package:bakhli/features/friends/widgets/friend_button.dart';
import 'package:bakhli/features/friends/widgets/friend_limit_sheet.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/people/near/near_people_controller.dart';
import 'package:bakhli/features/people/near/people_near_screen.dart';
import 'package:bakhli/features/people/people_strings.dart';
import 'package:bakhli/features/people/widgets/person_portrait_card.dart';
import 'package:bakhli/features/social/a/profile/traveller_profile_screen.dart';
import 'package:bakhli/features/social/shared/social_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import '../../../support/real_phone.dart';
import '../../friends/friends_test_kit.dart' show installFriends;
import '../../social/a/traveller_profile_screen_test.dart' show traveller;
import '../../social/shared/social_test_support.dart' show initSocialTestStorage, installServer, putSeeker, SocialFakeServer;
import '../going/people_kit.dart' show FakeOutingTransport, envelope, refusal, repoWith, sample;

// One golden per people frame: G1 (People Near You grid), P1 / P2 (profile from a Happening card, approved P4a / P4b)
// and E-P1..E-P5 (profile from an Explore card: Add friend, Request pending + toast, menu, block sheet, daily limit sheet).
// Real widgets, fakes only at the repository seam with the contract samples. Rendered by the orchestrator with
// --update-goldens --dart-define=UI_SCALE=approved, then compared with the mocks.

const Size _phone = Size(392, 800);
const Size _small = Size(320, 640);
const List<(Size, double)> _scrolling = [(_phone, 1.0), (_small, 1.0), (_small, 1.3)];
const String _longName = 'Bartholomew-Alexandria Longname';

String _name(String frame, Size size, double scale) => '${frame}_${size.width.toInt()}x${size.height.toInt()}${scale == 1.0 ? '' : '_t13'}.png';

Object? _noPhotos(Object? v) {
  if (v is Map) {
    return {
      for (final e in v.entries)
        e.key as String: const {'photoUrl', 'cardPhotoUrl', 'imageUrl', 'coverUrl'}.contains(e.key) ? null : _noPhotos(e.value),
    };
  }
  if (v is List) return [for (final x in v) _noPhotos(x)];
  return v;
}

Map<String, dynamic> _x(String name) =>
    _noPhotos(jsonDecode(File('test/features/explore/kit/samples/$name').readAsStringSync())) as Map<String, dynamic>;

/// The near sample (3 people) plus copies up to 8, one with a long name.
Map<String, dynamic> _nearPage() {
  final items = [for (final p in _x('people_near_page.json')['items'] as List) p as Map<String, dynamic>];
  final base = items.first;
  return {
    'items': [
      ...items,
      for (var i = 0; i < 5; i++) {...base, 'userId': 'near-$i', 'name': i == 0 ? _longName : 'Traveller $i', 'initial': 'T'},
    ],
    'nextCursor': null,
  };
}

List<PersonCard> _explorePeople() => [for (final p in _x('explore_home.json')['travellers'] as List) PersonCard.fromJson(p as Map<String, dynamic>)];

final List<GetPage<dynamic>> _pages = [
  GetPage(name: AppRoutes.traveller, page: () => TravellerProfileScreen(userId: (Get.arguments as Map)['userId'] as String)),
];

void _serveProfile(SocialFakeServer server, PersonCard p) => server.on('GET', '/social/travellers/${p.userId}', {
      ...traveller(),
      'userId': p.userId,
      'name': p.name,
      'initial': p.name.isEmpty ? 'T' : p.name[0],
    });

Future<void> _shot(WidgetTester t, String frame, Size size, double scale) async {
  expect(t.takeException(), isNull, reason: '$frame overflow');
  await expectLater(find.byKey(const ValueKey('real_phone_root')), matchesGoldenFile(_name(frame, size, scale)));
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 3; i++) {
    await settlePhone(t);
  }
}

Future<void> _end(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await t.pump(const Duration(seconds: 30));
}

/// People cards: name only (no age), no button, no friend control.
void _cardsNameOnly() {
  for (final age in const ['31', '27', '25']) {
    expect(find.descendant(of: find.byType(PersonPortraitCard), matching: find.textContaining(RegExp('\\b$age\\b'))), findsNothing, reason: 'age $age');
  }
  expect(find.descendant(of: find.byType(PersonPortraitCard), matching: find.byType(GradientPillButton)), findsNothing);
  expect(find.byType(FriendButton), findsNothing);
}

/// The profile: the floating friend button is the ONLY friend-request control.
void _onlyProfileFab() {
  expect(find.byType(FriendButton), findsOneWidget);
  expect(find.byKey(TravellerProfileScreen.fabKey), findsOneWidget);
}

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  setUp(Get.reset);
  tearDown(Get.reset);

  group('G1 People Near You grid', () {
    for (final (size, scale) in _scrolling) {
      testWidgets('G1 at ${_name('G1', size, scale)}', (t) async {
        final tr = FakeOutingTransport()..when('GET', OutingPaths.peopleNear, (_) => envelope(_nearPage()));
        await t.pumpWidget(const SizedBox.shrink());
        await pumpPhone(t, PeopleNearScreen(controller: NearPeopleController(repository: repoWith(tr))), size: size, textScale: scale, toastHost: true, pages: _pages);
        await _settle(t);
        expect(find.text(PeopleStrings.nearTitle), findsOneWidget);
        expect(find.byKey(PeopleNearScreen.gridKey), findsOneWidget);
        _cardsNameOnly();
        final long = find.text(_longName);
        if (long.evaluate().isNotEmpty) {
          final p = t.renderObject<RenderParagraph>(long);
          expect(p.maxLines, 1);
          expect(p.overflow, TextOverflow.ellipsis);
        }
        await _shot(t, 'G1', size, scale);
        await _end(t);
      });
    }
  });

  /// Opens the profile from a card of G1 (Happening) or the Recommended rail (Explore).
  Future<(SocialFakeServer, FakeOutingTransport, PersonCard)> openProfile(WidgetTester t, {required bool explore, Size size = _phone, double scale = 1.0}) async {
    putSeeker();
    final friends = installFriends();
    final server = installServer();
    final PersonCard p;
    await t.pumpWidget(const SizedBox.shrink());
    if (explore) {
      final people = _explorePeople();
      p = people.first;
      _serveProfile(server, p);
      await pumpPhone(t, Scaffold(body: SafeArea(child: RecommendedRail(people: people))), size: size, textScale: scale, toastHost: true, pages: _pages);
    } else {
      final page = _nearPage();
      p = PersonCard.fromJson((page['items'] as List).first as Map<String, dynamic>);
      _serveProfile(server, p);
      final tr = FakeOutingTransport()..when('GET', OutingPaths.peopleNear, (_) => envelope(page));
      await pumpPhone(t, PeopleNearScreen(controller: NearPeopleController(repository: repoWith(tr))), size: size, textScale: scale, toastHost: true, pages: _pages);
    }
    await _settle(t);
    _cardsNameOnly();
    await t.tap(find.byWidgetPredicate((w) => w is PersonPortraitCard && w.person.userId == p.userId).first);
    await _settle(t);
    expect(find.byType(TravellerProfileScreen), findsOneWidget);
    return (server, friends, p);
  }

  for (final (frame, explore) in const [('P1', false), ('E-P1', true)]) {
    for (final (size, scale) in _scrolling) {
      testWidgets('$frame profile from a card, Add friend, at ${_name(frame, size, scale)}', (t) async {
        await openProfile(t, explore: explore, size: size, scale: scale);
        _onlyProfileFab();
        expect(find.byKey(FriendButton.addKey), findsOneWidget);
        await _shot(t, frame, size, scale);
        await _end(t);
      });
    }
  }

  for (final (frame, explore) in const [('P2', false), ('E-P2', true)]) {
    testWidgets('$frame Request pending + toast', (t) async {
      final (_, friends, _) = await openProfile(t, explore: explore);
      friends.when('POST', OutingPaths.friendRequests, (_) => envelope(sample('friend_request_created.json')));
      await t.tap(find.byKey(FriendButton.addKey));
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byKey(FriendButton.pendingKey), findsOneWidget);
      _onlyProfileFab();
      await _shot(t, frame, _phone, 1.0);
      await _end(t);
    });
  }

  testWidgets('E-P3 profile menu (Report / Block)', (t) async {
    final (_, _, p) = await openProfile(t, explore: true);
    await t.tap(find.byKey(TravellerProfileScreen.menuKey));
    await _settle(t);
    expect(find.text(SocialStrings.report), findsOneWidget);
    expect(find.textContaining('${SocialStrings.block} '), findsOneWidget);
    expect(find.text(p.name), findsWidgets);
    await _shot(t, 'E-P3', _phone, 1.0);
    await _end(t);
  });

  testWidgets('E-P4 block sheet', (t) async {
    final (_, _, p) = await openProfile(t, explore: true);
    await t.tap(find.byKey(TravellerProfileScreen.menuKey));
    await _settle(t);
    final blockItem = find.byWidgetPredicate((w) => w is MenuRow && w.title.startsWith('${SocialStrings.block} '));
    expect(blockItem, findsOneWidget);
    expect(find.byType(BlockDialog), findsNothing);
    await t.tap(blockItem);
    await _settle(t);
    expect(find.byType(MenuRow), findsNothing, reason: 'menu closed');
    expect(find.byType(BlockDialog), findsOneWidget, reason: 'block sheet open');
    expect(find.descendant(of: find.byType(BlockDialog), matching: find.text(BuddiesStrings.blockTitle(p.name))), findsOneWidget);
    expect(t.takeException(), isNull);
    await _shot(t, 'E-P4', _phone, 1.0);
    await _end(t);
  });

  testWidgets('E-P5 daily friend limit sheet', (t) async {
    final (_, friends, _) = await openProfile(t, explore: true);
    final now = DateTime.now().toUtc();
    friends.when(
      'POST',
      OutingPaths.friendRequests,
      (c) => throw refusal(c.path, 429, 'FriendDailyLimit', {
        ...(sample('error_FriendDailyLimit.json')['data'] as Map<String, dynamic>),
        'availableAt': now.add(const Duration(hours: 11, minutes: 52)).toIso8601String(),
        'serverNow': now.toIso8601String(),
      }),
    );
    await t.tap(find.byKey(FriendButton.addKey));
    await _settle(t);
    expect(find.byType(FriendLimitSheet), findsOneWidget);
    expect(find.byKey(FriendButton.addKey), findsOneWidget, reason: 'rolled back to Add friend');
    await _shot(t, 'E-P5', _phone, 1.0);
    await _end(t);
  });
}
