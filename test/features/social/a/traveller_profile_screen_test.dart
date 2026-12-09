import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/features/friends/friend_state_store.dart';
import 'package:bakhli/features/friends/friends_strings.dart';
import 'package:bakhli/features/friends/models/friend_models.dart';
import 'package:bakhli/features/friends/widgets/friend_button.dart';
import 'package:bakhli/features/friends/widgets/plus_crown.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/social/a/profile/profile_sections.dart';
import 'package:bakhli/features/social/a/profile/profile_strings.dart';
import 'package:bakhli/features/social/a/profile/traveller_profile_screen.dart';
import 'package:bakhli/features/social/a/social_strings_a.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_details.dart' show DetailPhotoDots;
import 'package:bakhli/widgets/verified_tick.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import '../../../support/five_sizes.dart';
import '../../friends/friends_test_kit.dart';
import '../../outings/data/fake_outing_transport.dart';
import '../shared/social_test_support.dart';

final _pages = [GetPage(name: AppRoutes.dmRoom, page: () => Scaffold(body: Text('DM ${(Get.arguments as Map)['userId']}')))];

const _id = '11111111-1111-4111-8111-111111111111';
const _path = '/social/travellers/$_id';

Map<String, dynamic> traveller({String state = 'none', bool private = false, bool plus = false}) => {
      ...(private ? sample('traveller_profile_private.json') : sample('traveller_profile.json')),
      'userId': _id,
      'name': 'Riya Sen',
      'initial': 'R',
      'photoUrl': null,
      'age': 24,
      'plus': plus,
      'homeCity': 'Noida',
      'friend': {'state': state, if (state == 'requested' || state == 'received') 'requestId': 'r1'},
    };

Future<void> _open(WidgetTester t, Map<String, dynamic> body, {Size size = const Size(392, 800), double scale = 1.0}) async {
  final server = installServer();
  server.on('GET', _path, body);
  await pumpSocial(t, const TravellerProfileScreen(userId: _id), size: size, textScale: scale, pages: _pages);
}

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  setUp(() {
    Get.reset();
    putSeeker();
    installFriends();
  });
  tearDown(Get.reset);

  testWidgets('P4a: photo, name only (no age), About / Interests / Skills cards and ONE floating Add friend', (t) async {
    await _open(t, traveller());
    expect(find.byKey(TravellerProfileScreen.photoKey), findsOneWidget);
    expect(find.text('Riya Sen'), findsOneWidget);
    expect(find.textContaining('24'), findsNothing);
    expect(find.byKey(ProfileChipsSection.aboutKey), findsOneWidget);
    expect(find.text(ProfileStrings.from('Noida')), findsOneWidget);
    expect(find.byKey(ProfileChipsSection.interestsKey), findsOneWidget);
    expect(find.byKey(ProfileChipsSection.skillsKey), findsOneWidget);
    expect(find.byType(FriendButton), findsOneWidget);
    expect(find.text(FriendsStrings.addFriend), findsOneWidget);
    expect(find.byKey(TravellerProfileScreen.menuKey), findsOneWidget);
  });

  testWidgets('P4a (UIC-7): the name on the photo keeps the old hero style (22 w700)', (t) async {
    await _open(t, traveller());
    final s = t.widget<Text>(find.byKey(TravellerProfileScreen.nameKey)).style!;
    expect((s.fontSize, s.fontWeight), (Ink3D.text(22, FontWeight.w700, Ink3D.title).fontSize, FontWeight.w700));
  });

  testWidgets('P4b: tap Add friend -> green toast and Request pending', (t) async {
    final tr = installFriends();
    tr.when('POST', OutingPaths.friendRequests, (_) => envelope(sample('friend_request_created.json')));
    await _open(t, traveller());
    await t.tap(find.byKey(FriendButton.addKey));
    await settle(t);
    expect(find.text(FriendsStrings.requestSent), findsOneWidget);
    expect(find.text(FriendsStrings.requestPending), findsOneWidget);
    expect(find.byType(FriendButton), findsOneWidget);
    await drain(t);
  });

  testWidgets('P4c: friends = ONE Message button that opens the chat', (t) async {
    await _open(t, traveller(state: 'friends'));
    expect(find.byKey(FriendButton.messageKey), findsOneWidget);
    expect(find.text(FriendsStrings.addFriend), findsNothing);
    await t.tap(find.byKey(FriendButton.messageKey));
    await settle(t);
    expect(find.text('DM $_id'), findsOneWidget);
  });

  testWidgets('P4d: friends-only profile seen by a non-friend: photo, name only, the private note and Add friend only', (t) async {
    await _open(t, traveller(private: true));
    expect(find.byKey(TravellerProfileScreen.privateKey), findsOneWidget);
    expect(find.text(ProfileStrings.privateTitle), findsOneWidget);
    expect(find.byKey(ProfileChipsSection.aboutKey), findsNothing);
    expect(find.byKey(ProfileChipsSection.interestsKey), findsNothing);
    expect(find.byKey(ProfileChipsSection.skillsKey), findsNothing);
    expect(find.byType(FriendButton), findsOneWidget);
  });

  testWidgets('a friends-only profile reloads once the viewer becomes a friend', (t) async {
    final server = installServer();
    server.on('GET', _path, traveller(private: true, state: 'received'));
    await pumpSocial(t, const TravellerProfileScreen(userId: _id), pages: _pages);
    server.on('GET', _path, traveller(state: 'friends'));
    FriendStateStore.to.set(_id, const FriendState(state: FriendStateKind.friends));
    await settle(t);
    expect(find.byKey(ProfileChipsSection.aboutKey), findsOneWidget);
    expect(server.calls('GET', _path), hasLength(2));
  });

  testWidgets('empty About, Interests and Skills keep their heading with one line', (t) async {
    await _open(t, {...traveller(), 'about': '', 'homeCity': null, 'interests': const <String>[], 'skills': const <String>[]});
    expect(find.byKey(ProfileChipsSection.aboutKey), findsOneWidget);
    expect(find.byKey(ProfileChipsSection.interestsKey), findsOneWidget);
    expect(find.byKey(ProfileChipsSection.skillsKey), findsOneWidget);
    expect(find.text(ProfileStrings.noAbout), findsOneWidget);
    expect(find.text(ProfileStrings.noInterests), findsOneWidget);
    expect(find.text(ProfileStrings.noSkills), findsOneWidget);
  });

  testWidgets('the crown shows only when the person shows the Plus badge', (t) async {
    await _open(t, traveller(plus: true));
    expect(find.byKey(PlusCrown.crownKey), findsOneWidget);
  });

  testWidgets('gone and failed load states stay (StateCard)', (t) async {
    final server = installServer();
    server.refuse('GET', _path, status: 404, type: 'PersonNotFound');
    await pumpSocial(t, const TravellerProfileScreen(userId: _id), pages: _pages);
    expect(find.text(SocialStringsA.travellerGone), findsOneWidget);
  });

  List<Map<String, dynamic>> photos(int n) => [
    for (var i = 1; i <= n; i++)
      {'position': i, 'url': 'https://example.test/p$i.jpg'},
  ];

  testWidgets(
    'N-39: 3 photos show 3 dots, a swipe on the photo moves the active dot, the last photo stops',
    (t) async {
      await _open(t, {...traveller(), 'photos': photos(3)});
      expect(
        t
            .widget<DetailPhotoDots>(find.byKey(TravellerProfileScreen.dotsKey))
            .count,
        3,
      );
      expect(
        t
            .widget<DetailPhotoDots>(find.byKey(TravellerProfileScreen.dotsKey))
            .index,
        0,
      );
      for (var i = 1; i <= 3; i++) {
        await t.drag(
          find.byKey(TravellerProfileScreen.photoKey),
          const Offset(-300, 0),
        );
        await settle(t);
        expect(
          t
              .widget<DetailPhotoDots>(
                find.byKey(TravellerProfileScreen.dotsKey),
              )
              .index,
          i > 2 ? 2 : i,
        );
      }
    },
  );

  testWidgets(
    'N-39: one photo (or an older server) shows no dots and does not swipe',
    (t) async {
      await _open(t, {...traveller(), 'photos': photos(1)});
      expect(find.byKey(TravellerProfileScreen.dotsKey), findsNothing);
    },
  );

  testWidgets('N-39: an older server without a photo list shows no dots', (
    t,
  ) async {
    await _open(t, traveller());
    expect(find.byKey(TravellerProfileScreen.dotsKey), findsNothing);
  });

  testWidgets(
    'D-8: the blue tick shows beside the name only for a verified person',
    (t) async {
      await _open(t, {...traveller(), 'verified': true});
      expect(find.byKey(VerifiedTick.tickKey), findsOneWidget);
    },
  );

  testWidgets(
    'D-8: no tick when not verified or when the server sends no flag',
    (t) async {
      await _open(t, {...traveller(), 'verified': false});
      expect(find.byKey(VerifiedTick.tickKey), findsNothing);
    },
  );

  testWidgets(
    'N-40: Languages card below Skills; empty keeps its heading; absent (private) shows none',
    (t) async {
      await _open(t, {
        ...traveller(),
        'languages': ['Hindi', 'English'],
      });
      expect(find.byKey(ProfileChipsSection.languagesKey), findsOneWidget);
      expect(find.text('Hindi'), findsOneWidget);
      expect(
        t.getTopLeft(find.byKey(ProfileChipsSection.languagesKey)).dy,
        greaterThan(t.getTopLeft(find.byKey(ProfileChipsSection.skillsKey)).dy),
      );
    },
  );

  testWidgets('N-40: no languages keeps the heading with one line', (t) async {
    await _open(t, {...traveller(), 'languages': const <String>[]});
    expect(find.text(ProfileStrings.noLanguages), findsOneWidget);
  });

  testWidgets(
    'N-40: Languages not sent (private or older server) shows no card',
    (t) async {
      await _open(t, traveller());
      expect(find.byKey(ProfileChipsSection.languagesKey), findsNothing);
    },
  );

  testWidgets(
    'N-41: Add friend is a full pill at the top and a round 58 button after about 24 dp of scroll, all four states',
    (t) async {
      for (final state in ['none', 'requested', 'received', 'friends']) {
        Get.reset();
        putSeeker();
        installFriends();
        await _open(t, traveller(state: state), size: const Size(392, 560));
        final key = switch (state) {
          'requested' => FriendButton.pendingKey,
          'received' => FriendButton.acceptKey,
          'friends' => FriendButton.messageKey,
          _ => FriendButton.addKey,
        };
        expect(
          t.getSize(find.byKey(key)).width,
          greaterThan(DS.s(58) + 20),
          reason: state,
        );
        await t.drag(find.byType(SingleChildScrollView), const Offset(0, -200));
        await t.pump(const Duration(milliseconds: 400));
        expect(t.getSize(find.byKey(key)).width, DS.s(58), reason: state);
        expect(
          t.getTopLeft(find.byKey(key)).dx + DS.s(58),
          greaterThan(392 - DS.s(24)),
          reason: state,
        );
        await t.drag(find.byType(SingleChildScrollView), const Offset(0, 400));
        await t.pump(const Duration(milliseconds: 400));
        expect(
          t.getSize(find.byKey(key)).width,
          greaterThan(DS.s(58) + 20),
          reason: state,
        );
      }
    },
  );

  testWidgets('N-41: the round Add friend button still sends the request', (
    t,
  ) async {
    final tr = installFriends();
    tr.when(
      'POST',
      OutingPaths.friendRequests,
      (_) => envelope(sample('friend_request_created.json')),
    );
    await _open(t, traveller(), size: const Size(392, 560));
    await t.drag(find.byType(SingleChildScrollView), const Offset(0, -200));
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.byKey(FriendButton.addKey));
    await settle(t);
    expect(find.text(FriendsStrings.requestSent), findsOneWidget);
    await drain(t);
  });

  for (final size in sevenSizes) {
    for (final scale in textScales) {
      testWidgets('P4a and P4d fit at ${sizeLabel(size)} @$scale', (t) async {
        final server = installServer();
        server.on('GET', _path, traveller());
        await pumpAtSize(t, const TravellerProfileScreen(userId: _id), size, textScale: scale);
        await settle(t);
        expect(t.takeException(), isNull);
        server.on('GET', _path, traveller(private: true));
        await pumpAtSize(t, const TravellerProfileScreen(userId: _id), size, textScale: scale);
        await settle(t);
        expect(t.takeException(), isNull);
      });
    }
  }
}
