import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/explore/explore_nav.dart';
import 'package:bakhli/features/explore/models/explore_models.dart';
import 'package:bakhli/features/people/going/people_filters.dart';
import 'package:bakhli/features/people/going/refine_people_sheet.dart';
import 'package:bakhli/features/people/people_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import '../../../support/real_phone.dart';
import 'people_kit.dart';

const _city = ExploreCityArg(cityKey: 7, name: 'Nainital');

void main() {
  useBuddyRenderScale();
  tearDown(Get.reset);

  Future<void> pump(
    WidgetTester t, {
    required bool on,
    bool eventCity = true,
    DateTimeRange? range,
    PeopleFilters filters = PeopleFilters.none,
    void Function(RefinePeopleResult?)? onResult,
    Future<DateTimeRange?> Function(DateTimeRange?)? pickDates,
    Size size = const Size(392, 800),
    double text = 1.0,
  }) async {
    await pumpPhone(
      t,
      Scaffold(
        body: Builder(
          builder: (c) => Center(
            child: TextButton(
              key: const ValueKey('open'),
              onPressed: () async {
                final r = await Sheet3D.show<RefinePeopleResult>(
                  c,
                  builder: (_) => RefinePeopleSheet(
                    city: _city,
                    range: range,
                    filters: filters,
                    anyTimeLabel: 'Any time',
                    onPickLocation: () async => const ExploreCityArg(cityKey: 9, name: 'Mussoorie'),
                    onPickDates: pickDates ?? (_) async => DateTimeRange(start: DateTime(2026, 12, 11), end: DateTime(2026, 12, 26)),
                    hasEventCity: eventCity,
                    switchOn: on,
                  ),
                );
                onResult?.call(r);
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
      size: size,
      textScale: text,
      toastHost: true,
    );
    await t.tap(find.byKey(const ValueKey('open')));
    await settle(t);
  }

  testWidgets('switch off: advanced block blurred, filters inert, not in semantics; Get Plus opens the gate', (t) async {
    final handle = t.ensureSemantics();
    await pump(t, on: false);
    expect(find.byKey(RefinePeopleSheet.lockedKey), findsOneWidget);
    expect(find.byKey(RefinePeopleSheet.advancedKey), findsNothing);
    expect(find.text(PeopleStrings.unlockFilters), findsOneWidget);
    expect(find.text(PeopleStrings.unlockFiltersLine), findsOneWidget);
    expect(find.bySemanticsLabel(PeopleStrings.male), findsNothing);
    final pill = find.byKey(RefinePeopleSheet.genderKey(PeopleGender.male));
    expect(find.ancestor(of: pill, matching: find.byType(IgnorePointer)), findsWidgets);
    expect(find.ancestor(of: pill, matching: find.byType(ImageFiltered)), findsOneWidget);
    await t.tap(find.byKey(RefinePeopleSheet.getPlusKey));
    await settle(t);
    expect(find.byKey(const ValueKey('plus_sheet_peopleSearch')), findsOneWidget);
    handle.dispose();
  });

  testWidgets('switch off: a tap on the blurred area opens the Plus sheet', (t) async {
    await pump(t, on: false);
    await t.tapAt(t.getTopLeft(find.byKey(RefinePeopleSheet.lockedKey)) + const Offset(12, 12));
    await settle(t);
    expect(find.byKey(const ValueKey('plus_sheet_peopleSearch')), findsOneWidget);
  });

  testWidgets('switch off: Apply never returns advanced filters', (t) async {
    RefinePeopleResult? got;
    await pump(t, on: false, filters: const PeopleFilters(gender: PeopleGender.female), onResult: (r) => got = r);
    await t.tap(find.byKey(RefinePeopleSheet.applyKey));
    await settle(t);
    expect(got!.filters.isEmpty, isTrue);
    expect(got!.city.cityKey, 7);
  });

  testWidgets('switch on: live filters, location and dates come back on Apply', (t) async {
    RefinePeopleResult? got;
    await pump(t, on: true, eventCity: true, onResult: (r) => got = r, size: const Size(392, 1000));
    expect(find.byKey(RefinePeopleSheet.advancedKey), findsOneWidget);
    expect(find.text('Any time'), findsOneWidget);
    await t.tap(find.byKey(RefinePeopleSheet.locationKey));
    await settle(t);
    expect(find.text('Mussoorie'), findsOneWidget);
    await t.tap(find.byKey(RefinePeopleSheet.dateKey));
    await settle(t);
    expect(find.byKey(RefinePeopleSheet.clearDatesKey), findsOneWidget);
    await t.tap(find.byKey(RefinePeopleSheet.genderKey(PeopleGender.female)));
    await t.tap(find.byKey(RefinePeopleSheet.activeKey(PeopleActive.today)));
    await t.tap(find.byKey(RefinePeopleSheet.sortKey(PeopleSort.distance)));
    await settle(t);
    await t.tap(find.byKey(RefinePeopleSheet.applyKey));
    await settle(t);
    expect(got!.city.name, 'Mussoorie');
    expect(got!.range!.start, DateTime(2026, 12, 11));
    expect(got!.filters, const PeopleFilters(sort: PeopleSort.distance, active: PeopleActive.today, gender: PeopleGender.female));
  });

  testWidgets('taps without a frame between keep every choice; the disabled Nearest first changes nothing', (t) async {
    RefinePeopleResult? got;
    await pump(t, on: true, eventCity: false, onResult: (r) => got = r, size: const Size(392, 1000));
    await t.tap(find.byKey(RefinePeopleSheet.genderKey(PeopleGender.female)));
    await t.tap(find.byKey(RefinePeopleSheet.activeKey(PeopleActive.today)));
    await t.tap(find.byKey(RefinePeopleSheet.sortKey(PeopleSort.distance)), warnIfMissed: false);
    await t.tap(find.byKey(RefinePeopleSheet.activeKey(PeopleActive.today)));
    await t.tap(find.byKey(RefinePeopleSheet.activeKey(PeopleActive.week)));
    await settle(t);
    await t.tap(find.byKey(RefinePeopleSheet.applyKey));
    await settle(t);
    expect(got!.filters, const PeopleFilters(active: PeopleActive.week, gender: PeopleGender.female));
  });

  testWidgets('x clears the dates; Reset clears dates and filters', (t) async {
    RefinePeopleResult? got;
    await pump(
      t,
      on: true,
      range: DateTimeRange(start: DateTime(2026, 12, 11), end: DateTime(2026, 12, 26)),
      filters: const PeopleFilters(gender: PeopleGender.male, ageMin: 25),
      onResult: (r) => got = r,
      size: const Size(392, 1000),
    );
    await t.tap(find.byKey(RefinePeopleSheet.clearDatesKey));
    await settle(t);
    expect(find.text('Any time'), findsOneWidget);
    await t.tap(find.byKey(RefinePeopleSheet.resetKey));
    await settle(t);
    await t.tap(find.byKey(RefinePeopleSheet.applyKey));
    await settle(t);
    expect(got!.range, isNull);
    expect(got!.filters.isEmpty, isTrue);
  });

  testWidgets('Nearest first is disabled without an event city', (t) async {
    RefinePeopleResult? got;
    await pump(t, on: true, eventCity: false, onResult: (r) => got = r, size: const Size(392, 1000));
    final pill = t.widget<ChoicePill>(find.byKey(RefinePeopleSheet.sortKey(PeopleSort.distance)));
    expect(pill.enabled, isFalse);
    expect(pill.onTap, isNull);
    await t.tap(find.byKey(RefinePeopleSheet.applyKey));
    await settle(t);
    expect(got!.filters.sort, PeopleSort.active);
  });

  for (final (size, text) in [(const Size(320, 640), 1.0), (const Size(320, 640), 1.3)]) {
    testWidgets('no overflow at ${size.width.toInt()}x${size.height.toInt()} text $text (off and on)', (t) async {
      await pump(t, on: false, size: size, text: text);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox.shrink());
      await pump(t, on: true, size: size, text: text);
      expect(t.takeException(), isNull);
    });
  }
}
