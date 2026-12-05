import 'package:bakhli/features/outings/controllers/outing_page_controller.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/list/my_outing_card.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/page/outing_page_screen.dart';
import 'package:bakhli/features/outings/page/outing_page_strings.dart';
import 'package:bakhli/features/outings/page/sections/going_with_card.dart';
import 'package:bakhli/features/outings/page/sections/outing_cover.dart';
import 'package:bakhli/features/outings/page/sections/outing_fab.dart';
import 'package:bakhli/features/social/shared/social_live.dart';
import 'package:bakhli/features/trip/data/trip_city_catalog.dart';
import 'package:bakhli/features/trip/utils/trip_clock.dart';
import 'package:bakhli/services/hub_link.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/five_sizes.dart';
import '../../../support/real_phone.dart';
import 'outing_page_test_kit.dart';

late FakeOutingTransport t;
final log = <String>[];

Map<String, dynamic> _owner({required bool event, required int waiting}) {
  final base = event
      ? pageJson('outing_page_event_visitor.json', {'myState': 'owner', 'locked': false, 'viewer': {'role': 'owner'}})
      : pageJson('outing_page_owner.json');
  return {
    ...base,
    'member': {'chatRoomId': 'r1', 'placesCount': 0, 'placesVersion': 0, 'hidden': false, ...?(base['member'] as Map<String, dynamic>?), 'waitingRequests': waiting},
  };
}

Future<void> _open(WidgetTester tester, Map<String, dynamic> page, {Size size = phoneSize, double scale = 1.0, bool motion = false}) async {
  t.when('GET', OutingPaths.trip(tripId), (_) => envelope(page));
  t.when('GET', OutingPaths.places(tripId), (_) => envelope(pageJson('outing_places.json')));
  const screen = OutingPageScreen(tripId: tripId, mapBuilder: fakeMap);
  final child = motion ? Builder(builder: (c) => MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: false), child: screen)) : screen;
  await pumpAtSize(tester, child, size, textScale: scale);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump(const Duration(milliseconds: 300));
}

ScrollController _scroll(WidgetTester tester) => tester.widget<CustomScrollView>(find.byKey(OutingPageScreen.scrollKey)).controller!;

Future<void> _jump(WidgetTester tester, double to) async {
  final c = _scroll(tester);
  c.jumpTo(to.clamp(0, c.position.maxScrollExtent).toDouble());
  for (var i = 0; i < 3; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  setUp(() {
    log.clear();
    t = FakeOutingTransport();
    HubLink.instance = FakeHub();
    OutingRepository.instance = repoWith(t);
    stubSeams(log);
    Get.put<TripCityCatalog>(FakeCatalog());
    TripClock.clockUtc = () => DateTime.utc(2026, 12, 2, 6);
  });
  tearDown(() {
    TripClock.resetClock();
    SocialLive.forgetTrip(tripId);
    OutingPageController.release(tripId);
    Get.reset();
  });

  for (final event in [false, true]) {
    final name = event ? 'event' : 'plan';
    testWidgets('$name owner with no request: icon without badge, "No requests yet" row, both open the sheet', (tester) async {
      await _open(tester, _owner(event: event, waiting: 0));
      expect(find.byKey(OutingPageScreen.requestsKey), findsOneWidget);
      expect(tester.widget<TopBarButton>(find.byKey(OutingPageScreen.requestsKey)).badge, 0);
      await tester.tap(find.byKey(OutingPageScreen.requestsKey));
      await tester.pump();
      expect(log, ['requests $tripId']);
      log.clear();
      await tester.scrollUntilVisible(find.byKey(RequestsRow.rowKey), 150,
          scrollable: find.descendant(of: find.byKey(OutingPageScreen.scrollKey), matching: find.byType(Scrollable)).first);
      await Scrollable.ensureVisible(tester.element(find.byKey(RequestsRow.rowKey)), alignment: 0.5);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(OutingPageStrings.noRequestsYet), findsOneWidget);
      await tester.tap(find.byKey(RequestsRow.rowKey));
      await tester.pump();
      expect(log, ['requests $tripId']);
    });

    testWidgets('$name: the last accept keeps the icon and the row', (tester) async {
      await _open(tester, _owner(event: event, waiting: 1));
      expect(tester.widget<TopBarButton>(find.byKey(OutingPageScreen.requestsKey)).badge, 1);
      t.when('GET', OutingPaths.trip(tripId), (_) => envelope(_owner(event: event, waiting: 0)));
      await tester.tap(find.byKey(OutingPageScreen.requestsKey));
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.widget<TopBarButton>(find.byKey(OutingPageScreen.requestsKey)).badge, 0);
      await _jump(tester, 100);
      expect(find.text(OutingPageStrings.noRequestsYet), findsOneWidget);
    });

    testWidgets('$name: Message group never sits on the requests row, at any scroll, size or text scale', (tester) async {
      for (final waiting in [0, 2]) {
        for (final size in const [Size(320, 640), Size(360, 800), Size(392, 780), Size(411, 891)]) {
          for (final scale in [1.0, 1.3]) {
            await _open(tester, _owner(event: event, waiting: waiting), size: size, scale: scale);
            var seen = 0;
            for (var off = 0.0; off <= 700; off += 20) {
              await _jump(tester, off);
              if (find.byKey(RequestsRow.rowKey).evaluate().isEmpty) continue;
              seen++;
              final row = tester.getRect(find.byKey(RequestsRow.rowKey));
              final fab = tester.getRect(find.byKey(OutingFab.fabKey));
              expect(row.overlaps(fab), isFalse, reason: '$size @$scale waiting $waiting offset $off row $row fab $fab');
              expect(fab.top, greaterThan(0));
            }
            expect(seen, greaterThan(0));
            expect(tester.takeException(), isNull);
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pump(const Duration(milliseconds: 300));
            OutingRepository.instance = repoWith(t);
          }
        }
      }
    });
  }

  testWidgets('the button is back in its own place once the row is clear of it', (tester) async {
    await _open(tester, _owner(event: false, waiting: 0), size: const Size(360, 800));
    final lifted = tester.getRect(find.byKey(OutingFab.fabKey)).bottom;
    await _jump(tester, 300);
    final home = tester.getRect(find.byKey(OutingFab.fabKey)).bottom;
    expect(home, greaterThan(lifted));
    await _jump(tester, _scroll(tester).position.maxScrollExtent);
    expect(tester.getRect(find.byKey(OutingFab.fabKey)).bottom, home);
  });

  testWidgets('going back to its place is a glide, not a jump', (tester) async {
    await _open(tester, _owner(event: false, waiting: 0), size: const Size(360, 800), motion: true);
    await tester.pump(const Duration(milliseconds: 300));
    final lifted = tester.getRect(find.byKey(OutingFab.fabKey)).bottom;
    _scroll(tester).jumpTo(200);
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final between = tester.getRect(find.byKey(OutingFab.fabKey)).bottom;
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    final home = tester.getRect(find.byKey(OutingFab.fabKey)).bottom;
    expect(between, greaterThan(lifted));
    expect(between, lessThan(home));
  });

  testWidgets('a member sees no icon and no row', (tester) async {
    await _open(tester, pageJson('outing_page_member.json'));
    expect(find.byKey(OutingPageScreen.requestsKey), findsNothing);
    await _jump(tester, 300);
    expect(find.byKey(RequestsRow.rowKey), findsNothing);
  });

  group('My Trips card', () {
    Outing card(int? waiting) => Outing.parse({...cardJson('p1', title: 'Nainital trip'), 'waitingRequests': ?waiting});

    for (final (waiting, text) in [(null, null), (0, null), (1, '1 request'), (2, '2 requests')]) {
      testWidgets('waiting $waiting shows ${text ?? 'nothing'}', (tester) async {
        await pumpAtSize(tester, Scaffold(body: ListView(children: [MyOutingCard(outing: card(waiting))])), phoneSize);
        expect(find.byKey(MyOutingCard.requestsKey), text == null ? findsNothing : findsOneWidget);
        if (text != null) expect(find.text(text), findsOneWidget);
        expect(find.text('3 going'), findsOneWidget);
      });
    }

    for (final width in [320.0, 360.0, 411.0]) {
      for (final scale in [1.0, 1.3]) {
        testWidgets('99 requests fit at $width @$scale', (tester) async {
          await pumpAtSize(tester, Scaffold(body: ListView(padding: const EdgeInsets.symmetric(horizontal: 18), children: [MyOutingCard(outing: card(50))])), Size(width, 700), textScale: scale);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
