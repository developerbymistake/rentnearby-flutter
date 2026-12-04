import 'dart:convert';
import 'dart:io';

import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/outings/data/outing_errors.dart';
import 'package:bakhli/features/outings/dates/outing_travel.dart';
import 'package:bakhli/features/outings/dates/people_sheet.dart';
import 'package:bakhli/features/outings/dates/travel_details_screen.dart';
import 'package:bakhli/features/outings/dates/travel_quick_picks.dart';
import 'package:bakhli/features/outings/dates/travel_strings.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_nav.dart';
import 'package:bakhli/features/trip/data/trip_travel_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/five_sizes.dart';
import '../../support/keyboard_probe.dart';
import '../../support/real_phone.dart';

Map<String, dynamic> _page([Map<String, dynamic> change = const {}]) => {
      ...jsonDecode(File('test/contract_samples/outings/outing_page_owner.json').readAsStringSync()) as Map<String, dynamic>,
      ...change,
    };

OutingTravel roughTravel({int months = 2}) => OutingTravel(page: OutingPage.fromJson(_page({'when': {'mode': 'rough', 'months': months}})));

OutingTravel exactTravel() => OutingTravel(page: OutingPage.fromJson(_page()));

class FakeTravelRepo extends TripTravelRepository {
  FakeTravelRepo({this.answer});

  OutingResult<OutingPage>? answer;
  final List<Map<String, Object?>> calls = [];

  @override
  Future<OutingResult<OutingPage>> save(String tripId, {required int version, required int adults, required int children, DateTime? start, DateTime? end}) async {
    calls.add({'tripId': tripId, 'version': version, 'adults': adults, 'children': children, 'start': start, 'end': end});
    return answer ?? OutingOk(OutingPage.fromJson(_page()));
  }
}

final _today = DateTime(2026, 12, 2);

Widget travelScreen(OutingTravel t, TravelPurpose p, {FakeTravelRepo? repo}) =>
    TravelDetailsScreen(travel: t, purpose: p, repo: repo ?? FakeTravelRepo(), today: _today);

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

// Pumps frames until [f] is on screen (a pushed route or a toast builds over several frames).
Future<void> _pumpUntil(WidgetTester tester, Finder f, {bool tappable = false}) async {
  final target = tappable ? f.hitTestable() : f;
  for (var i = 0; i < 60 && target.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(target, findsOneWidget);
}

// The toast closes after 4 s and then animates out: run it to the end so no timer is left.
Future<void> _drainToast(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  group('14f taxi, dates still rough', () {
    testWidgets('title, info line, date field, quick picks; Continue off until dates are set; no people', (tester) async {
      await pumpAtSize(tester, travelScreen(roughTravel(), TravelPurpose.taxi), phoneSize);
      await _settle(tester);
      expect(find.text('When do you need the taxi?'), findsOneWidget);
      expect(find.text('Taxi drivers need the days'), findsOneWidget);
      expect(find.text('Your plan says "within 2 months". Choose the real dates.'), findsOneWidget);
      expect(find.text('Select travel dates'), findsOneWidget);
      expect(find.text('This weekend'), findsOneWidget);
      expect(find.text('Next week'), findsOneWidget);
      expect(find.text('Who is going?'), findsNothing);
      expect(tester.widget<GradientPillButton>(find.byKey(FlowCta.nextKey)).enabled, isFalse);
    });

    testWidgets('a quick pick fills the range; Continue writes ONLY through PUT travel with the exact dates', (tester) async {
      final repo = FakeTravelRepo();
      await pumpAtSize(tester, travelScreen(roughTravel(), TravelPurpose.taxi, repo: repo), phoneSize);
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('quick_${TravelQuickPicks.weekendId}')));
      await _settle(tester);
      final w = TravelQuickPicks.weekend(_today);
      expect(find.text('Dec 5 – Dec 6'), findsOneWidget);
      await tester.tap(find.byKey(FlowCta.nextKey));
      await _settle(tester);
      expect(repo.calls.single['start'], w.start);
      expect(repo.calls.single['end'], w.end);
      expect(repo.calls.single['version'], 3);
      expect(repo.calls.single['adults'], 2, reason: 'the stored party is kept for a taxi');
    });
  });

  group('14k stay, dates still rough (+ R2 steppers)', () {
    testWidgets('stay copy, steppers capped at 12 in all', (tester) async {
      await pumpAtSize(tester, travelScreen(roughTravel(), TravelPurpose.stay), phoneSize);
      await _settle(tester);
      expect(find.text('When do you need the stay?'), findsOneWidget);
      expect(find.text('Owners need the nights and who is going'), findsOneWidget);
      expect(find.textContaining('Who is going?'), findsOneWidget);
      expect(find.text('Up to 12 people in all.'), findsOneWidget);
      for (var i = 0; i < 12; i++) {
        await tester.tap(find.byKey(PeopleSheet.adultsPlus));
        await tester.pump();
      }
      final adults = tester.widgetList<StepperField>(find.byType(StepperField)).first;
      expect(adults.value, 12);
      expect(adults.max, 12);
    });

    testWidgets('a version conflict shows a toast and reloads nothing else', (tester) async {
      final repo = FakeTravelRepo(answer: const OutingErr(OutingVersionConflict(409, 4)));
      await pumpAtSize(tester, travelScreen(exactTravel(), TravelPurpose.stay, repo: repo), phoneSize, textScale: 1);
      await _settle(tester);
      await tester.tap(find.byKey(PeopleSheet.childrenPlus));
      await _settle(tester);
      await tester.tap(find.byKey(FlowCta.nextKey));
      await _settle(tester);
      expect(repo.calls.length, 1);
      await _pumpUntil(tester, find.text(TravelStrings.changedElsewhere));
      expect(find.byType(TravelDetailsScreen), findsOneWidget, reason: 'stays open on a refusal');
      await _drainToast(tester);
    });
  });

  group('PlanLocked 409 while a taxi request is active (V-TS-7)', () {
    for (final purpose in TravelPurpose.values) {
      testWidgets('${purpose.name}: the warning toast shows, the screen stays and nothing pops with true', (tester) async {
        final failure = OutingFailure.fromRefusal(type: 'PlanLocked', status: 409);
        expect(failure, isA<OutingDatesRefused>());
        final repo = FakeTravelRepo(answer: OutingErr(failure));
        final popped = <Object?>[];
        await pumpPhone(
          tester,
          Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  key: const ValueKey('open'),
                  onPressed: () async {
                    final r = await Navigator.of(context).push<bool>(
                      MaterialPageRoute<bool>(builder: (_) => travelScreen(roughTravel(), purpose, repo: repo)),
                    );
                    popped.add(r);
                  },
                  child: const Text('open'),
                ),
              ),
            ),
          ),
          toastHost: true,
        );
        await tester.tap(find.byKey(const ValueKey('open')));
        final weekend = find.byKey(const ValueKey('quick_${TravelQuickPicks.weekendId}'));
        await _pumpUntil(tester, weekend, tappable: true);
        await _settle(tester);
        await tester.tap(weekend);
        await _settle(tester);
        await tester.tap(find.byKey(FlowCta.nextKey));
        await _settle(tester);
        expect(repo.calls.length, 1);
        await _pumpUntil(tester, find.text(TravelStrings.planLocked));
        expect(find.text(TravelStrings.saveFailed), findsNothing);
        expect(find.byType(TravelDetailsScreen), findsOneWidget);
        expect(popped, isEmpty);
        await _drainToast(tester);
      });
    }
  });

  group('D1 edit target', () {
    testWidgets('exact dates prefilled and nothing changed pops without a call', (tester) async {
      final repo = FakeTravelRepo();
      await pumpAtSize(tester, travelScreen(exactTravel(), TravelPurpose.edit, repo: repo), phoneSize);
      await _settle(tester);
      expect(find.text('Dec 12 – Dec 14'), findsOneWidget);
      expect(find.byKey(TravelDetailsScreen.infoKey), findsNothing);
    });
  });

  group('responsive and keyboard', () {
    testSevenSizes('14f', () => travelScreen(roughTravel(), TravelPurpose.taxi));
    testSevenSizes('14k', () => travelScreen(roughTravel(), TravelPurpose.stay));

    for (final size in const [Size(320, 640), Size(360, 800)]) {
      testWidgets('inset 0 -> 300 -> 0 keeps the header still at $size', (tester) async {
        await pumpAtSize(tester, travelScreen(roughTravel(), TravelPurpose.stay), size);
        await _settle(tester);
        await probeKeyboard(tester, header: find.byType(FlowHeader), cta: find.byKey(FlowCta.nextKey));
      });
    }
  });

  group('quick picks', () {
    test('weekend is the coming Saturday to Sunday; next week is Monday to Friday (4 nights)', () {
      final wed = DateTime(2026, 12, 2);
      expect(TravelQuickPicks.weekend(wed).start, DateTime(2026, 12, 5));
      expect(TravelQuickPicks.weekend(wed).end, DateTime(2026, 12, 6));
      expect(TravelQuickPicks.weekend(DateTime(2026, 12, 5)).start, DateTime(2026, 12, 5));
      expect(TravelQuickPicks.weekend(DateTime(2026, 12, 6)).start, DateTime(2026, 12, 12));
      expect(TravelQuickPicks.nextWeek(wed).start, DateTime(2026, 12, 7));
      expect(TravelQuickPicks.nextWeek(wed).end, DateTime(2026, 12, 11));
      expect(TravelQuickPicks.nextWeek(DateTime(2026, 12, 7)).start, DateTime(2026, 12, 14));
      expect(TravelQuickPicks.matching(DateTime(2026, 12, 5), DateTime(2026, 12, 6), wed), TravelQuickPicks.weekendId);
    });
  });
}
