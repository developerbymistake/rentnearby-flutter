import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/page/outing_page_rules.dart';
import 'package:bakhli/features/outings/page/outing_page_screen.dart';
import 'package:bakhli/features/outings/page/outing_page_strings.dart';
import 'package:bakhli/features/outings/page/sections/add_to_trip_card.dart';
import 'package:bakhli/features/outings/page/sections/created_by_card.dart';
import 'package:bakhli/features/social/shared/social_live.dart';
import 'package:bakhli/features/trip/travel_find.dart';
import 'package:bakhli/features/trip/utils/trip_clock.dart';
import 'package:bakhli/services/hub_link.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/five_sizes.dart';
import 'outing_page_test_kit.dart';

late FakeOutingTransport t;
final log = <String>[];

Map<String, dynamic> _page(String sample, {Map<String, dynamic> top = const {}, Map<String, dynamic>? arrange, Map<String, dynamic>? money}) {
  final base = pageJson(sample, top);
  return {
    ...base,
    'member': {...(base['member'] as Map<String, dynamic>), 'arrange': ?arrange, 'money': ?money},
  };
}

Map<String, dynamic> _member({bool show = true, Map<String, dynamic> top = const {}}) =>
    _page('outing_page_member.json', top: top, arrange: {'show': show});

Map<String, dynamic> _owner({bool show = true, bool canRequestTaxi = true, Map<String, dynamic> top = const {}}) =>
    _page('outing_page_owner.json', top: top, arrange: {'show': show, 'canRequestTaxi': canRequestTaxi});

Map<String, dynamic> _ended(String sample, Map<String, dynamic> money, {String status = 'completed'}) =>
    _page(sample, top: {'status': status}, arrange: {'show': false}, money: money);

Map<String, dynamic> _money(String state, {int amount = 450, int people = 1, String? name = 'Aman', bool frozen = false, bool canAdd = false}) =>
    {'state': state, 'amount': amount, 'people': people, 'name': ?name, 'frozen': frozen, 'canAdd': canAdd};

void _serve(Map<String, dynamic> page) {
  t.when('GET', OutingPaths.trip(tripId), (_) => envelope(page));
  t.when('GET', OutingPaths.places(tripId), (_) => envelope(pageJson('outing_places.json')));
}

Widget _screen() => const OutingPageScreen(tripId: tripId, mapBuilder: fakeMap);

Future<void> _pump(WidgetTester tester, {Size size = const Size(392, 780), double scale = 1.0}) async {
  await pumpAtSize(tester, _screen(), size, textScale: scale);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _show(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(f, 200, scrollable: find.descendant(of: find.byKey(OutingPageScreen.scrollKey), matching: find.byType(Scrollable)).first);
  await Scrollable.ensureVisible(tester.element(f), alignment: 0.5);
  await tester.pump();
}

Future<void> _tap(WidgetTester tester, Key key) async {
  await _show(tester, find.byKey(key));
  await tester.tap(find.byKey(key));
  await tester.pump();
}

/// A page as an older server (or a saved copy) sends it: no `arrange`, no `money`.
Map<String, dynamic> _old(String sample) {
  final base = pageJson(sample);
  return {...base, 'member': Map<String, dynamic>.from(base['member'] as Map<String, dynamic>)..remove('arrange')..remove('money')};
}

/// The whole page is built when no card is found after scrolling to the end.
Future<void> _toEnd(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.drag(find.byKey(OutingPageScreen.scrollKey), const Offset(0, -600));
    await tester.pump();
  }
}

Iterable<String> _taps() => log.where((l) => !l.startsWith('gate'));

void main() {
  setUp(() {
    log.clear();
    t = FakeOutingTransport();
    HubLink.instance = FakeHub();
    OutingRepository.instance = repoWith(t);
    stubSeams(log);
    TravelFind.allowed = (_) => true;
    TripClock.clockUtc = () => DateTime.utc(2026, 12, 2, 6);
  });

  tearDown(() {
    TravelFind.reset();
    TripClock.resetClock();
    SocialLive.forgetTrip(tripId);
    Get.reset();
  });

  group('Add to your trip: who sees what', () {
    testWidgets('owner and member: nothing when the server says not yet (more than 15 days)', (tester) async {
      for (final page in [_owner(show: false), _member(show: false)]) {
        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();
        stubSeams(log);
        OutingRepository.instance = repoWith(t);
        _serve(page);
        await _pump(tester);
        await _toEnd(tester);
        expect(find.byType(AddToTripCard), findsNothing);
        expect(find.byType(CreatedByCard), findsOneWidget);
      }
    });

    testWidgets('owner within 15 days: Stay Find and Taxi Request open the request flows', (tester) async {
      _serve(_owner());
      await _pump(tester);
      await _tap(tester, AddToTripCard.stayKey);
      await _tap(tester, AddToTripCard.taxiKey);
      expect(_taps(), ['stay $tripId', 'taxi $tripId']);
    });

    testWidgets('owner above 12 going: no Request, Taxi Find opens the list of the city', (tester) async {
      _serve(_owner(canRequestTaxi: false));
      await _pump(tester);
      await _show(tester, find.byKey(AddToTripCard.taxiKey));
      expect(find.text('Request'), findsNothing);
      await _tap(tester, AddToTripCard.taxiKey);
      expect(_taps(), ['findTaxi Nainital 29.38 79.45']);
    });

    testWidgets('joined member: own Stay and Taxi Find, never the request flows', (tester) async {
      _serve(_member());
      await _pump(tester);
      await _show(tester, find.byKey(AddToTripCard.taxiKey));
      expect(find.text(OutingPageStrings.callDriver), findsOneWidget);
      expect(find.text('Stays in Nainital'), findsOneWidget);
      expect(find.text('Request'), findsNothing);
      await _tap(tester, AddToTripCard.stayKey);
      await _tap(tester, AddToTripCard.taxiKey);
      expect(_taps(), ['findStay Nainital 29.38 79.45', 'findTaxi Nainital 29.38 79.45']);
      expectNoOverflow(tester);
    });

    testWidgets('joined member of an event: taxi only', (tester) async {
      _serve({
        ...pageJson('outing_page_event_visitor.json', {'myState': 'member', 'viewer': {'role': 'member'}}),
        'member': {'chatRoomId': 'r1', 'placesCount': 0, 'placesVersion': 0, 'hidden': false, 'arrange': {'show': true}},
      });
      await _pump(tester);
      await _show(tester, find.byKey(AddToTripCard.taxiKey));
      expect(find.text(OutingPageStrings.addToYour(OutingKind.event)), findsOneWidget);
      expect(find.byKey(AddToTripCard.stayKey), findsNothing);
      expect(find.byType(ExpensesEntryCard), findsNothing);
    });

    testWidgets('Stays switched off: the member row is left out; both off: no card', (tester) async {
      TravelFind.allowed = (route) => route != '/stay-browse';
      _serve(_member());
      await _pump(tester);
      await _show(tester, find.byKey(AddToTripCard.taxiKey));
      expect(find.byKey(AddToTripCard.stayKey), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      Get.reset();
      stubSeams(log);
      TravelFind.allowed = (_) => false;
      await _pump(tester);
      await _toEnd(tester);
      expect(find.byType(AddToTripCard), findsNothing);
    });

    testWidgets('a page without a map point still sends the member to a list', (tester) async {
      _serve(_member(top: {'point': null}));
      await _pump(tester);
      await _tap(tester, AddToTripCard.stayKey);
      expect(_taps(), ['findStay Nainital null null']);
    });

    testWidgets('no flag from an older copy: the owner keeps the card, a member has none', (tester) async {
      expect(ArrangeRules.shown(OutingPage.fromJson(_old('outing_page_owner.json'))), isTrue);
      expect(ArrangeRules.shown(OutingPage.fromJson(_old('outing_page_member.json'))), isFalse);
      expect(ArrangeRules.shown(OutingPage.fromJson(pageJson('outing_page_visitor.json'))), isFalse);
      expect(ArrangeRules.shown(OutingPage.fromJson(_owner(top: {'status': 'completed'}))), isFalse);
    });

    testWidgets('no flag and a rough plan: the owner sees the card only within 15 days of the window', (tester) async {
      Map<String, dynamic> rough(DateTime until) {
        final j = _old('outing_page_owner.json');
        final d = '${until.year}-${until.month.toString().padLeft(2, '0')}-${until.day.toString().padLeft(2, '0')}';
        return {...j, 'when': {'mode': 'rough', 'months': 2, 'windowUntil': d}};
      }

      final now = DateTime(2026, 12, 6);
      final far = OutingPage.fromJson(rough(now.add(const Duration(days: 60))));
      final edge = OutingPage.fromJson(rough(now.add(const Duration(days: 15))));
      final sixteen = OutingPage.fromJson(rough(now.add(const Duration(days: 16))));
      expect(ArrangeRules.shown(far, now: now), isFalse);
      expect(ArrangeRules.shown(sixteen, now: now), isFalse);
      expect(ArrangeRules.shown(edge, now: now), isTrue);
    });

    testWidgets('a locked page: the member rows are off', (tester) async {
      _serve(_member(top: {'locked': true, 'readOnly': true, 'lockReason': 'plan'}));
      await _pump(tester);
      await _tap(tester, AddToTripCard.stayKey);
      await _tap(tester, AddToTripCard.taxiKey);
      expect(_taps(), isEmpty);
    });

    testWidgets('offline copy: the card is shown, its actions are off', (tester) async {
      await OutingRepository.instance.cache.savePage(tripId, envelope(_member()));
      t.when('GET', OutingPaths.trip(tripId), (_) => throw DioException(requestOptions: RequestOptions(path: OutingPaths.trip(tripId)), type: DioExceptionType.connectionError));
      t.when('GET', OutingPaths.places(tripId), (_) => envelope(pageJson('outing_places.json')));
      await _pump(tester);
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 6));
      await tester.pump();
      await _tap(tester, AddToTripCard.taxiKey);
      expect(_taps(), isEmpty);
    });
  });

  group('expenses card', () {
    testWidgets('running plan: the owner gets + Add, a member View; both open expenses', (tester) async {
      for (final (page, pill) in [
        (_owner(top: {'status': 'live'}), '+ Add'),
        (_member(top: {'status': 'live'}), OutingPageStrings.view),
      ]) {
        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();
        stubSeams(log);
        log.clear();
        OutingRepository.instance = repoWith(t);
        _serve(page);
        await _pump(tester);
        await _show(tester, find.byKey(ExpensesEntryCard.pillKey));
        expect(find.descendant(of: find.byKey(ExpensesEntryCard.pillKey), matching: find.text(pill)), findsOneWidget);
        await _tap(tester, ExpensesEntryCard.pillKey);
        expect(_taps(), ['expenses $tripId']);
      }
    });

    for (final (name, money, line, pill, call) in [
      ('owe', _money('owe'), 'You owe Aman ₹450', 'Settle up', 'settleUp'),
      ('owe several', _money('owe', people: 2, name: null), 'You owe ₹450', 'Settle up', 'settleUp'),
      ('confirm', _money('confirm'), 'Confirm payments you got', 'View', 'settleUp'),
      ('owed by two', _money('owed', amount: 900, people: 2, name: null), '2 people owe you ₹900', 'Settle up', 'settleUp'),
      ('owed by one', _money('owed'), 'Aman owes you ₹450', 'Settle up', 'settleUp'),
      ('frozen owe', _money('owe', frozen: true), 'You owe Aman ₹450', 'View', 'moneySummary'),
      ('frozen owed', _money('owed', frozen: true), 'Aman owes you ₹450', 'View', 'moneySummary'),
      ('waiting', _money('waiting', amount: 0, people: 0, name: null), 'Waiting for them to confirm your payment.', 'Summary', 'moneySummary'),
      ('settled', _money('settled'), 'All settled.', 'Summary', 'moneySummary'),
      ('none, owner', _money('none', canAdd: true), 'No expenses yet.', '+ Add', 'expenses'),
      ('none, no add', _money('none'), 'No expenses yet.', 'View', 'expenses'),
    ]) {
      testWidgets('ended plan, $name: "$line" with $pill', (tester) async {
        _serve(_ended('outing_page_member.json', money));
        await _pump(tester);
        await _show(tester, find.byKey(ExpensesEntryCard.pillKey));
        expect(find.text(line), findsOneWidget);
        expect(find.descendant(of: find.byKey(ExpensesEntryCard.pillKey), matching: find.text(pill)), findsOneWidget);
        expect(find.byType(LiveCard), findsNothing);
        await _tap(tester, ExpensesEntryCard.pillKey);
        expect(_taps(), ['$call $tripId']);
        expectNoOverflow(tester);
      });
    }

    testWidgets('past the end date but not yet marked completed: the ended card, no LIVE card', (tester) async {
      _serve(_ended('outing_page_owner.json', _money('owe'), status: 'live'));
      await _pump(tester);
      await _show(tester, find.byKey(ExpensesEntryCard.cardKey));
      expect(find.text('You owe Aman ₹450'), findsOneWidget);
      expect(find.byType(LiveCard), findsNothing);
    });

    testWidgets('an ended page without money (older server, event) has no expenses card', (tester) async {
      _serve(_old('outing_page_completed_member.json'));
      await _pump(tester);
      await _toEnd(tester);
      expect(find.byType(ExpensesEntryCard), findsNothing);
    });

    test('an unknown money state is ignored', () {
      expect(OutingPage.fromJson(_ended('outing_page_member.json', {'state': 'later'})).member!.money, isNull);
    });
  });

  test('the server samples carry member.arrange and member.money under these names', () {
    final owner = OutingPage.fromJson(pageJson('outing_page_owner.json')).member!;
    expect((owner.arrange!.show, owner.arrange!.canRequestTaxi), (true, true));
    final member = OutingPage.fromJson(pageJson('outing_page_member.json')).member!;
    expect((member.arrange!.show, member.arrange!.canRequestTaxi, member.money), (true, null, null));
    final money = OutingPage.fromJson(pageJson('outing_page_completed_member.json')).member!.money!;
    expect((money.state, money.amount, money.people, money.name, money.frozen, money.canAdd), (OutingMoneyState.owe, 450, 1, 'Aman', false, false));
  });

  group('320 dp and large text', () {
    for (final (name, page) in [
      ('member add card', () => _member()),
      ('owner add card', () => _owner()),
    ]) {
      testWidgets(name, (tester) async {
        _serve(page());
        await _pump(tester, size: const Size(320, 568), scale: 1.3);
        await _show(tester, find.byKey(AddToTripCard.taxiKey));
        expectNoOverflow(tester);
      });
    }

    testWidgets('ended expenses card', (tester) async {
      _serve(_ended('outing_page_member.json', _money('owed', amount: 500000, people: 11, name: null)));
      await _pump(tester, size: const Size(320, 568), scale: 1.3);
      await _show(tester, find.byKey(ExpensesEntryCard.pillKey));
      expectNoOverflow(tester);
    });
  });
}
