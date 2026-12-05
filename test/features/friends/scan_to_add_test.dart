import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/config/error_messages.dart';
import 'package:bakhli/config/app_tabs.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/features/buddy/scan/scan_outcome.dart';
import 'package:bakhli/features/friends/data/friends_api.dart';
import 'package:bakhli/features/friends/find/scan_to_add.dart';
import 'package:bakhli/features/friends/find/username_entry_sheet.dart';
import 'package:bakhli/features/friends/friend_state_store.dart';
import 'package:bakhli/features/friends/models/friend_models.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/social/a/social_strings_a.dart';
import 'package:bakhli/features/social/shared/social_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../support/buddy_render.dart';
import '../outings/data/fake_outing_transport.dart';
import '../social/shared/social_test_support.dart';
import 'friends_test_kit.dart';

const _friend = 'Bakhli#29583047';
const _mine = 'Bakhli#48291736';

late FakeOutingTransport tr;
late List<String> opened;

Map<String, dynamic> _found(String userId) => envelope({
      'found': true,
      'person': {'person': person(userId, 'Vikram Negi'), 'friend': sample('friend_state_requested.json')},
    });

ScanToAdd _flow({ScanOutcome? outcome, String? typed}) => ScanToAdd(
      api: FriendsApi.instance,
      scan: () async => outcome,
      typeUsername: (_) async => typed,
      openTraveller: opened.add,
    );

Future<void> _start(WidgetTester t, ScanToAdd flow) async {
  await pumpSocial(t, Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => flow.start(c), child: const Text('go')))));
  await t.tap(find.text('go'));
  await settle(t);
}

List<RecordedCall> _finds() => [for (final c in tr.calls) if (c.path == OutingPaths.findFriend) c];

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  setUp(() {
    Get.reset();
    putSeeker();
    tr = installFriends();
    tr.when('POST', OutingPaths.findFriend, (_) => envelope({'found': false}));
    opened = [];
  });
  tearDown(Get.reset);

  testWidgets('a scanned username is looked up with source qr, opens the profile and seeds the friend state', (t) async {
    tr.when('POST', OutingPaths.findFriend, (_) => _found('vikram'));
    await _start(t, _flow(outcome: const ScanFound(_friend)));
    expect(_finds().single.body, {'query': _friend, 'source': 'qr'});
    expect(opened, ['vikram']);
    expect(FriendStateStore.to.of('vikram').state, FriendStateKind.requested);
    await drain(t);
  });

  testWidgets('Type username: normalised and looked up with source search', (t) async {
    tr.when('POST', OutingPaths.findFriend, (_) => _found('vikram'));
    await _start(t, _flow(outcome: const ScanTypeInstead(), typed: ' bakhli#29583047 '));
    expect(_finds().single.body, {'query': _friend, 'source': 'search'});
    expect(opened, ['vikram']);
    await drain(t);
  });

  testWidgets('back from the scanner or the sheet does nothing', (t) async {
    await _start(t, _flow());
    await _start(t, _flow(outcome: const ScanTypeInstead()));
    expect(_finds(), isEmpty);
    expect(opened, isEmpty);
    await drain(t);
  });

  testWidgets('my own username opens my own profile without a lookup', (t) async {
    await _start(t, _flow(outcome: const ScanTypeInstead(), typed: _mine));
    expect(_finds(), isEmpty);
    expect(opened, ['me']);
    await drain(t);
  });

  testWidgets('nobody found shows the calm line and opens nothing', (t) async {
    await _start(t, _flow(outcome: const ScanFound(_friend)));
    expect(find.text(SocialStringsA.noTravellerFound), findsOneWidget);
    expect(opened, isEmpty);
    await drain(t);
  });

  for (final (name, status, type, line) in <(String, int, String, String)>[
    ('rate limited', 429, 'TooManyRequests', ErrorMessages.limitLine(null)),
    ('refused', 403, 'SeekerOnly', SocialStrings.failed),
  ]) {
    testWidgets('$name shows a calm line and opens nothing', (t) async {
      tr.when('POST', OutingPaths.findFriend, (c) => throw refusal(c.path, status, type));
      await _start(t, _flow(outcome: const ScanFound(_friend)));
      expect(find.text(line), findsOneWidget);
      expect(opened, isEmpty);
      await drain(t);
    });
  }

  test('a text that is not a username is refused without a call', () async {
    final r = await _flow().lookup('hello', source: FriendRequestSource.search);
    expect(r, ScanLookup.notFound);
    expect(_finds(), isEmpty);
  });

  group('username sheet', () {
    Future<List<String?>> open(WidgetTester t) async {
      final popped = <String?>[];
      await pumpSocial(t, Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () async => popped.add(await UsernameEntrySheet.show(c)), child: const Text('go')))));
      await t.tap(find.text('go'));
      await settle(t);
      return popped;
    }

    testWidgets('a bad text shows the hint line and keeps the sheet open', (t) async {
      final popped = await open(t);
      await t.enterText(find.descendant(of: find.byKey(UsernameEntrySheet.fieldKey), matching: find.byType(TextField)), 'Bakhli#12');
      await t.tap(find.byKey(UsernameEntrySheet.findKey));
      await settle(t);
      expect(find.text(SocialStringsA.usernameBad), findsOneWidget);
      expect(popped, isEmpty);
      await drain(t);
    });

    testWidgets('a good text returns the normalised username', (t) async {
      final popped = await open(t);
      await t.enterText(find.descendant(of: find.byKey(UsernameEntrySheet.fieldKey), matching: find.byType(TextField)), ' bakhli#29583047');
      await t.tap(find.byKey(UsernameEntrySheet.findKey));
      await settle(t);
      expect(popped, [_friend]);
      await drain(t);
    });
  });

  testWidgets('my own QR lands on my Profile tab (real navigation)', (t) async {
    final auth = Get.find<AuthController>();
    auth.tabIndex.value = AppTabs.home;
    final pages = [GetPage(name: AppRoutes.traveller, page: () => const Scaffold(body: Text('TRAVELLER')))];
    final flow = ScanToAdd(api: FriendsApi.instance, scan: () async => const ScanFound(_mine), typeUsername: (_) async => null);
    await pumpSocial(t, Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => flow.start(c), child: const Text('go')))), pages: pages);
    await t.tap(find.text('go'));
    await settle(t);
    expect(find.text('TRAVELLER'), findsNothing);
    expect(auth.tabIndex.value, AppTabs.profile);
    await drain(t);
  });
}
