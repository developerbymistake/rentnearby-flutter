import 'dart:async';

import 'package:bakhli/features/buddy/buddy_live.dart';
import 'package:bakhli/features/buddy/expenses/controllers/trip_expenses_controller.dart';
import 'package:bakhli/features/outings/controllers/outing_page_controller.dart';
import 'package:bakhli/features/outings/controllers/outing_places_controller.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_look.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/outings/page/outing_page_screen.dart';
import 'package:bakhli/features/outings/page/outing_page_strings.dart';
import 'package:bakhli/features/outings/page/sections/add_to_trip_card.dart';
import 'package:bakhli/features/outings/page/sections/created_by_card.dart';
import 'package:bakhli/features/outings/page/sections/going_with_card.dart';
import 'package:bakhli/features/outings/page/sections/outing_cover.dart';
import 'package:bakhli/features/outings/page/sections/outing_fab.dart';
import 'package:bakhli/features/outings/page/sections/outing_places_card.dart';
import 'package:bakhli/features/outings/page/states/outing_page_states.dart';
import 'package:bakhli/features/social/shared/social_live.dart';
import 'package:bakhli/features/trip/utils/trip_clock.dart';
import 'package:bakhli/services/hub_link.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/five_sizes.dart';
import '../../../support/real_phone.dart';
import 'outing_page_test_kit.dart';

late FakeOutingTransport t;
late FakeHub hub;
final log = <String>[];

void _serve(Map<String, dynamic> page, {Map<String, dynamic>? places}) {
  t.when('GET', OutingPaths.trip(tripId), (_) => envelope(page));
  t.when('GET', OutingPaths.places(tripId), (_) => envelope(places ?? pageJson('outing_places.json')));
}

/// The owner of an event (frames E10 / E11): requests icon with a count, Message group, Invite, the requests row.
Map<String, dynamic> _eventOwner() => pageJson('outing_page_event_visitor.json', {
      'myState': 'owner',
      'locked': false,
      'viewer': {'role': 'owner'},
      'member': {'chatRoomId': 'r1', 'waitingRequests': 2, 'placesCount': 0, 'placesVersion': 0, 'hidden': false},
    });

/// A member of a started plan (frame 16) with the page's expense fact.
Map<String, dynamic> _liveMember(int expenseCount) {
  final base = pageJson('outing_page_member.json');
  return {...base, 'status': 'live', 'member': {...(base['member'] as Map<String, dynamic>), 'expenseCount': expenseCount}};
}

Widget _screen() => const OutingPageScreen(tripId: tripId, mapBuilder: fakeMap);

Future<void> _pump(WidgetTester tester, {Size size = phoneSize, double scale = 1.0}) async {
  await pumpAtSize(tester, _screen(), size, textScale: scale);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

/// Network errors are retried after 2 s and 5 s (withRetry) before the page gives up.
Future<void> _settleRetries(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
  await tester.pump(const Duration(seconds: 6));
  await tester.pump();
  await tester.pump();
}

Future<void> _scrollTo(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(f, 200, scrollable: find.descendant(of: find.byKey(OutingPageScreen.scrollKey), matching: find.byType(Scrollable)).first);
  await tester.pump();
}

void main() {
  setUp(() {
    log.clear();
    t = FakeOutingTransport();
    hub = FakeHub();
    HubLink.instance = hub;
    OutingRepository.instance = repoWith(t);
    stubSeams(log);
    TripClock.clockUtc = () => DateTime.utc(2026, 12, 2, 6);
  });

  tearDown(() {
    TripClock.resetClock();
    SocialLive.forgetTrip(tripId);
    Get.reset();
  });

  group('roles (frames 10, 10b, 13, E10, E11)', () {
    testWidgets('owner: facts, requests badge and row, Invite, places, Add to your trip, Location, Created by, Message group', (tester) async {
      _serve(pageJson('outing_page_owner.json'));
      await _pump(tester);
      expect(find.text('Nainital with friends'), findsWidgets);
      expect(find.text('Lake walk, cafe hopping and a slow weekend.'), findsOneWidget);
      expect(find.byKey(OutingPageScreen.requestsKey), findsOneWidget);
      expect(find.byKey(OutingPageScreen.shareKey), findsOneWidget);
      expect(find.byKey(OutingPageScreen.menuKey), findsOneWidget);
      expect(find.text(OutingStrings.messageGroup), findsOneWidget);
      await _scrollTo(tester, find.byKey(GoingWithCard.inviteKey));
      expect(find.byKey(RequestsRow.rowKey), findsOneWidget);
      await _scrollTo(tester, find.byKey(OutingPlacesCard.cardKey));
      expect(find.byKey(OutingPlacesCard.addKey), findsOneWidget);
      await _scrollTo(tester, find.byKey(AddToTripCard.taxiKey));
      expect(find.byKey(AddToTripCard.stayKey), findsOneWidget);
      await _scrollTo(tester, find.byType(CreatedByCard));
      expect(hub.invoked, contains('WatchOuting $tripId'));
      expectNoOverflow(tester);
    });

    testWidgets('member: reads places, no Invite, no requests, own Add to your trip', (tester) async {
      _serve(pageJson('outing_page_member.json'));
      await _pump(tester);
      expect(find.byKey(OutingPageScreen.requestsKey), findsNothing);
      await _scrollTo(tester, find.byKey(OutingPlacesCard.cardKey));
      expect(find.byKey(GoingWithCard.inviteKey), findsNothing);
      expect(find.byKey(RequestsRow.rowKey), findsNothing);
      expect(find.byKey(OutingPlacesCard.addKey), findsNothing);
      expect(find.byKey(OutingFab.fabKey), findsOneWidget);
      // Everyone joined arranges their own (trip reminders): Stay and Taxi Find, never a request.
      await _scrollTo(tester, find.byKey(AddToTripCard.taxiKey));
      expect(find.byKey(AddToTripCard.stayKey), findsOneWidget);
      expect(find.text(OutingStrings.request), findsNothing);
      expect(hub.invoked, contains('WatchOuting $tripId'));
    });

    testWidgets('visitor: the join CTA seam, no member sections, not watched', (tester) async {
      _serve(pageJson('outing_page_visitor.json'));
      await _pump(tester);
      expect(find.byKey(OutingPageScreen.ctaKey), findsOneWidget);
      expect(find.text('visitor'), findsOneWidget);
      expect(find.byKey(OutingFab.fabKey), findsNothing);
      expect(find.byKey(OutingPlacesCard.cardKey), findsNothing);
      expect(find.byType(AddToTripCard), findsNothing);
      expect(hub.invoked.where((c) => c.startsWith('WatchOuting')), isEmpty);
    });

    testWidgets('invitee: the join CTA seam (Accept invite lives in it)', (tester) async {
      _serve(pageJson('outing_page_invitee.json'));
      await _pump(tester);
      expect(find.text('invitee'), findsOneWidget);
      expect(find.byKey(OutingFab.fabKey), findsNothing);
    });

    testWidgets('event visitor: warm page, "Going", no places, no stay', (tester) async {
      _serve(pageJson('outing_page_event_visitor.json'));
      await _pump(tester);
      expect(find.text('Sunset at the boat club'), findsWidgets);
      await _scrollTo(tester, find.byType(GoingWithCard));
      expect(find.text(OutingStrings.goingWith(OutingKind.event)), findsOneWidget);
      expect(find.byKey(OutingPlacesCard.cardKey), findsNothing);
      expect(find.byKey(AddToTripCard.stayKey), findsNothing);
    });

    testWidgets('event owner: requests row under the Going card, Taxi only', (tester) async {
      _serve(_eventOwner());
      await _pump(tester);
      await _scrollTo(tester, find.byKey(RequestsRow.rowKey));
      expect(find.byKey(OutingPlacesCard.cardKey), findsNothing);
      await _scrollTo(tester, find.byKey(AddToTripCard.taxiKey));
      expect(find.byKey(AddToTripCard.stayKey), findsNothing);
      expect(find.text(OutingStrings.rideToEvent), findsOneWidget);
    });
  });

  group('page states (X1, X2, X3, X5, locked)', () {
    testWidgets('X3: grey skeleton while the first answer is on its way, no spinner', (tester) async {
      _serve(pageJson('outing_page_owner.json'));
      t.gate = Completer<void>();
      await pumpAtSize(tester, _screen(), phoneSize);
      expect(find.byKey(OutingPageSkeleton.viewKey), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      t.gate!.complete();
      await tester.pump();
      await tester.pump();
      expect(find.byKey(OutingPageSkeleton.viewKey), findsNothing);
    });

    testWidgets('X1: one neutral copy for any 404', (tester) async {
      t.when('GET', OutingPaths.trip(tripId), (_) => throw refusal(OutingPaths.trip(tripId), 404, 'TripNotFound'));
      await _pump(tester);
      expect(find.byKey(OutingNotAvailable.viewKey), findsOneWidget);
      expect(find.text(OutingStrings.notAvailableTitle(OutingKind.plan)), findsOneWidget);
      expect(find.text(OutingStrings.back), findsOneWidget);
    });

    testWidgets('X1 removed: a member who now gets a 404 sees "You were removed"', (tester) async {
      final repo = OutingRepository.instance;
      await repo.cache.savePage(tripId, envelope(pageJson('outing_page_member.json')));
      t.when('GET', OutingPaths.trip(tripId), (_) => throw refusal(OutingPaths.trip(tripId), 404, 'TripNotFound'));
      await _pump(tester);
      expect(find.text(OutingStrings.removedFrom(OutingKind.plan)), findsOneWidget);
    });

    testWidgets('X2: offline with a saved copy shows the copy and one line on top', (tester) async {
      final repo = OutingRepository.instance;
      await repo.cache.savePage(tripId, envelope(pageJson('outing_page_owner.json')));
      t.when('GET', OutingPaths.trip(tripId), (_) => throw DioException(requestOptions: RequestOptions(path: OutingPaths.trip(tripId)), type: DioExceptionType.connectionError));
      t.when('GET', OutingPaths.places(tripId), (_) => envelope(pageJson('outing_places.json')));
      await _pump(tester);
      await _settleRetries(tester);
      expect(find.byKey(OutingOfflineStrip.stripKey), findsOneWidget);
      expect(find.text('Nainital with friends'), findsWidgets);
    });

    testWidgets('offline with nothing saved: StateCard error with Retry', (tester) async {
      t.when('GET', OutingPaths.trip(tripId), (_) => throw DioException(requestOptions: RequestOptions(path: OutingPaths.trip(tripId)), type: DioExceptionType.connectionError));
      await _pump(tester);
      await _settleRetries(tester);
      expect(find.text(OutingStrings.offlineAction), findsOneWidget);
      expect(find.text(OutingStrings.retry), findsOneWidget);
    });

    testWidgets('X5: ended plan, the note and the muted "has ended" button', (tester) async {
      _serve(pageJson('outing_page_completed_member.json'));
      await _pump(tester);
      await _scrollTo(tester, find.byKey(OutingEndedNote.noteKey));
      expect(find.text(OutingStrings.hasEnded(OutingKind.plan)), findsOneWidget);
    });

    testWidgets('X5: the ended bar never collapses to a round icon on scroll', (tester) async {
      _serve(pageJson('outing_page_completed_member.json'));
      await _pump(tester);
      await tester.drag(find.byKey(OutingPageScreen.scrollKey), const Offset(0, -500));
      await tester.pump();
      expect(find.text(OutingStrings.hasEnded(OutingKind.plan)), findsOneWidget);
    });

    testWidgets('X5 for a visitor: no request button on an ended plan', (tester) async {
      _serve(pageJson('outing_page_visitor.json', {'status': 'completed', 'readOnly': true}));
      await _pump(tester);
      expect(find.byKey(OutingPageScreen.ctaKey), findsNothing);
    });

    testWidgets('locked owner page: the APP-6 banner and the add rows off', (tester) async {
      _serve(pageJson('outing_page_owner.json', {'locked': true, 'lockReason': 'plan'}));
      await _pump(tester);
      expect(find.byKey(const ValueKey('stub_locked_banner')), findsOneWidget);
      expect(find.byKey(const ValueKey('stub_locked_actions')), findsOneWidget);
      await _scrollTo(tester, find.byKey(AddToTripCard.taxiKey));
      await tester.tap(find.byKey(AddToTripCard.taxiKey));
      await tester.pump();
      expect(log.where((l) => l.startsWith('taxi')), isEmpty);
    });
  });

  group('L3 owner actions and travel return', () {
    testWidgets('a member of a locked page gets no Delete / Unlock buttons', (tester) async {
      _serve(pageJson('outing_page_member.json', {'locked': true, 'readOnly': true, 'lockReason': 'plan'}));
      await _pump(tester);
      expect(find.byKey(const ValueKey('stub_locked_actions')), findsNothing);
    });

    testWidgets('an open owner page has no L3 buttons', (tester) async {
      _serve(pageJson('outing_page_owner.json'));
      await _pump(tester);
      expect(find.byKey(const ValueKey('stub_locked_actions')), findsNothing);
    });

    testWidgets('L3 Delete runs the seam once', (tester) async {
      _serve(pageJson('outing_page_owner.json', {'locked': true, 'lockReason': 'plan'}));
      await _pump(tester);
      await tester.tap(find.byKey(const ValueKey('stub_locked_actions')));
      await tester.pump();
      expect(log.where((l) => l.startsWith('locked delete')).length, 1);
    });
  });

  group('live and sticky bar (frame 16, 10b)', () {
    testWidgets('a started plan shows the LIVE card and Trip expenses', (tester) async {
      _serve(pageJson('outing_page_member.json', {'status': 'live'}));
      await _pump(tester);
      await _scrollTo(tester, find.byKey(LiveCard.cardKey));
      expect(find.text(OutingStrings.live), findsOneWidget);
      expect(find.byKey(ExpensesEntryCard.cardKey), findsOneWidget);
    });

    testWidgets('frame 16 expenses line: "No expenses yet." only when known empty, never once expenses exist', (tester) async {
      Widget card(bool? has) => MaterialApp(home: Scaffold(body: ExpensesEntryCard(tone: OutingLook.plan, hasExpenses: has, onOpen: () {})));
      await tester.pumpWidget(card(false));
      expect(find.text(OutingPageStrings.noExpenses), findsOneWidget);
      await tester.pumpWidget(card(true));
      expect(find.text(OutingPageStrings.noExpenses), findsNothing);
      await tester.pumpWidget(card(null));
      expect(find.text(OutingPageStrings.noExpenses), findsNothing);
      expect(find.text('Add what the group spends, day by day.'), findsNothing);
    });

    for (final count in const [0, 1]) {
      testWidgets('frame 16 on a normal open: member.expenseCount $count ${count == 0 ? 'shows' : 'hides'} "No expenses yet.", no extra call', (tester) async {
        _serve(_liveMember(count));
        await _pump(tester);
        await _scrollTo(tester, find.byKey(ExpensesEntryCard.cardKey));
        expect(find.text(OutingPageStrings.noExpenses), count == 0 ? findsOneWidget : findsNothing);
        expect(t.calls.map((c) => c.path).toSet(), {OutingPaths.trip(tripId), OutingPaths.places(tripId)});
        expect(TripExpensesController.maybeOf(tripId), isNull);
      });
    }

    testWidgets('scrolling turns the bar solid and shrinks Message group to a round button', (tester) async {
      _serve(pageJson('outing_page_owner.json'));
      await _pump(tester);
      expect(find.text(OutingStrings.messageGroup), findsOneWidget);
      await tester.drag(find.byKey(OutingPageScreen.scrollKey), const Offset(0, -500));
      await tester.pump();
      expect(find.text(OutingStrings.messageGroup), findsNothing);
      expect(find.byKey(OutingFab.fabKey), findsOneWidget);
    });

    testWidgets('a member opens Who is going from the cover faces and the going line; no report for the owner', (tester) async {
      _serve(pageJson('outing_page_member.json'));
      await _pump(tester);
      await tester.tap(find.byKey(CoverFaces.facesKey));
      await tester.pump();
      expect(log, contains('members $tripId'));
      log.clear();
      await _scrollTo(tester, find.byKey(GoingWithCard.membersKey));
      await Scrollable.ensureVisible(tester.element(find.byKey(GoingWithCard.membersKey)), alignment: 0.5);
      await tester.pump();
      await tester.tap(find.byKey(GoingWithCard.membersKey));
      await tester.pump();
      expect(log, contains('members $tripId'));
    });

    testWidgets('a visitor gets no member list tap, but the creator photo and Report on the cover', (tester) async {
      _serve(pageJson('outing_page_visitor.json'));
      await _pump(tester);
      expect(find.byKey(CreatorBadge.badgeKey), findsOneWidget);
      await tester.tap(find.byKey(OutingPageScreen.reportKey));
      await tester.pump();
      expect(log, contains('report $tripId'));
      expect(find.byKey(GoingWithCard.membersKey), findsNothing);
    });

    testWidgets('the owner has no cover Report and no tap on his own photo', (tester) async {
      _serve(pageJson('outing_page_owner.json'));
      await _pump(tester);
      expect(find.byKey(OutingPageScreen.reportKey), findsNothing);
      expect(find.byKey(CreatorBadge.badgeKey), findsNothing);
    });

    testWidgets('an empty About keeps Details with one line', (tester) async {
      _serve(pageJson('outing_page_owner.json', {'about': ''}));
      await _pump(tester);
      expect(find.text(OutingStrings.details), findsOneWidget);
      expect(find.text(OutingStrings.noDetails), findsOneWidget);
    });

    testWidgets('requests icon opens the pending requests seam', (tester) async {
      _serve(pageJson('outing_page_owner.json'));
      await _pump(tester);
      await tester.tap(find.byKey(OutingPageScreen.requestsKey));
      await tester.pump();
      expect(log, contains('requests $tripId'));
    });
  });

  group('live hints (R-M11)', () {
    test('a page hint refetches while on screen; while covered it waits and runs once on return', () async {
      _serve(pageJson('outing_page_owner.json'));
      final c = OutingPageController(tripId: tripId, repository: OutingRepository.instance, hub: hub);
      c.onInit();
      await c.load();
      final before = t.calls.where((x) => x.path == OutingPaths.trip(tripId)).length;
      SocialLive.trip(tripId, PlanScopes.page).value++;
      await Future<void>.delayed(Duration.zero);
      expect(t.calls.where((x) => x.path == OutingPaths.trip(tripId)).length, before + 1);
      c.setVisible(false);
      SocialLive.trip(tripId, PlanScopes.members).value++;
      SocialLive.trip(tripId, PlanScopes.requests).value++;
      await Future<void>.delayed(Duration.zero);
      expect(t.calls.where((x) => x.path == OutingPaths.trip(tripId)).length, before + 1);
      c.setVisible(true);
      await Future<void>.delayed(Duration.zero);
      expect(t.calls.where((x) => x.path == OutingPaths.trip(tripId)).length, before + 2);
      c.onClose();
      expect(hub.invoked.last, 'UnwatchOuting $tripId');
    });

    test('an expense write reloads the page, once, also when it happened while covered', () async {
      _serve(pageJson('outing_page_owner.json'));
      final c = OutingPageController(tripId: tripId, repository: OutingRepository.instance, hub: hub);
      c.onInit();
      await c.load();
      int reads() => t.calls.where((x) => x.path == OutingPaths.trip(tripId)).length;
      final before = reads();
      BuddyLive.expenses(tripId).value++;
      await Future<void>.delayed(Duration.zero);
      expect(reads(), before + 1);
      c.setVisible(false);
      BuddyLive.expenses(tripId).value++;
      c.changed();
      c.setVisible(true);
      await Future<void>.delayed(Duration.zero);
      expect(reads(), before + 2);
      c.onClose();
    });

    test('the places controller saves on reorder end and reloads on a version conflict', () async {
      var puts = 0;
      t.when('GET', OutingPaths.places(tripId), (_) => envelope(pageJson('outing_places.json')));
      t.when('PUT', OutingPaths.places(tripId), (c) {
        puts++;
        throw refusal(OutingPaths.places(tripId), 409, 'TripVersionConflict', {'version': 9});
      });
      final p = OutingPlacesController(tripId: tripId, repository: OutingRepository.instance);
      await p.load();
      p.reorder(0, 2);
      await Future<void>.delayed(Duration.zero);
      await p.flush();
      expect(puts, 1);
      expect(p.items.first.spotId, 'naini-lake');
    });
  });

  group('sizes and text 1.3 (RC-19, U31)', () {
    setUp(() => _serve(pageJson('outing_page_owner.json')));
    testSevenSizes('owner plan page', _screen);
  });

  group('sizes, event page', () {
    setUp(() => _serve(pageJson('outing_page_event_visitor.json')));
    testSevenSizes('event visitor page', _screen, scales: const [1.3]);
  });

  group('goldens', () {
    Future<void> golden(WidgetTester tester, String frame, Map<String, dynamic> page, {double scroll = 0, Size size = const Size(392, 780)}) async {
      _serve(page);
      await _pump(tester, size: size);
      if (scroll > 0) {
        await tester.drag(find.byKey(OutingPageScreen.scrollKey), Offset(0, -scroll));
        await tester.pump();
        await tester.pump();
      }
      await expectLater(find.byKey(phoneRoot), matchesGoldenFile('goldens/$frame.png'));
    }

    testWidgets('10', (t) => golden(t, '10', pageJson('outing_page_owner.json')));
    testWidgets('10b', (t) => golden(t, '10b', pageJson('outing_page_owner.json'), scroll: 520));
    testWidgets('13', (t) => golden(t, '13', pageJson('outing_page_owner.json'), scroll: 720));
    testWidgets('16', (tester) async {
      await golden(tester, '16', _liveMember(0), scroll: 480);
      expect(find.text(OutingPageStrings.noExpenses), findsOneWidget);
    });
    testWidgets('E10', (tester) async {
      await golden(tester, 'E10', _eventOwner());
      expect(find.byKey(OutingPageScreen.requestsKey), findsOneWidget);
      expect(find.text(OutingStrings.messageGroup), findsOneWidget);
    });
    testWidgets('E11', (tester) async {
      await golden(tester, 'E11', _eventOwner(), scroll: 480);
      expect(find.byKey(GoingWithCard.inviteKey), findsOneWidget);
      expect(find.byKey(RequestsRow.rowKey), findsOneWidget);
      expect(find.text(OutingPageStrings.addToYour(OutingKind.event)), findsOneWidget);
      expect(find.byKey(AddToTripCard.taxiKey), findsOneWidget);
      expect(find.byKey(AddToTripCard.stayKey), findsNothing);
    });
    testWidgets('X5', (t) => golden(t, 'X5', pageJson('outing_page_completed_member.json'), scroll: 200));
    testWidgets('10 tablet 800x1280', (t) => golden(t, '10_tablet', pageJson('outing_page_owner.json'), size: const Size(800, 1280)));
    testWidgets('X3', (tester) async {
      _serve(pageJson('outing_page_owner.json'));
      t.gate = Completer<void>();
      await pumpAtSize(tester, _screen(), const Size(392, 780));
      await expectLater(find.byKey(phoneRoot), matchesGoldenFile('goldens/X3.png'));
      t.gate!.complete();
      await tester.pump();
    });
    testWidgets('X2', (tester) async {
      await OutingRepository.instance.cache.savePage(tripId, envelope(pageJson('outing_page_owner.json')));
      t.when('GET', OutingPaths.trip(tripId), (_) => throw DioException(requestOptions: RequestOptions(path: OutingPaths.trip(tripId)), type: DioExceptionType.connectionError));
      t.when('GET', OutingPaths.places(tripId), (_) => envelope(pageJson('outing_places.json')));
      await _pump(tester, size: const Size(392, 780));
      await _settleRetries(tester);
      await expectLater(find.byKey(phoneRoot), matchesGoldenFile('goldens/X2.png'));
    });
    testWidgets('X1', (tester) async {
      t.when('GET', OutingPaths.trip(tripId), (_) => throw refusal(OutingPaths.trip(tripId), 404, 'TripNotFound'));
      await _pump(tester, size: const Size(392, 780));
      await expectLater(find.byKey(phoneRoot), matchesGoldenFile('goldens/X1.png'));
    });
  });

  test('controllers are shared per trip and released with the last page', () {
    final a = OutingPageController.acquire(tripId, create: () => OutingPageController(tripId: tripId, repository: OutingRepository.instance, hub: hub));
    final b = OutingPageController.acquire(tripId);
    expect(identical(a, b), isTrue);
    OutingPageController.release(tripId);
    expect(OutingPageController.of(tripId), isNotNull);
    OutingPageController.release(tripId);
    expect(OutingPageController.of(tripId), isNull);
    expect(OutingPlacesController.of(tripId), isNull);
  });
}
