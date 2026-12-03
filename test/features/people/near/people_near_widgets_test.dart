import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/explore/widgets/rail_chevron.dart';
import 'package:bakhli/features/people/near/locked_people_block.dart';
import 'package:bakhli/features/people/near/people_near_rail.dart';
import 'package:bakhli/features/people/people_strings.dart';
import 'package:bakhli/features/people/widgets/locked_person_card.dart';
import 'package:bakhli/features/people/widgets/person_portrait_card.dart';
import 'package:bakhli/features/plan_limits/item_limit_strings.dart';
import 'package:bakhli/widgets/empty_section_line.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import '../../../support/real_phone.dart';
import '../going/people_kit.dart';

final _pages = [GetPage(name: AppRoutes.traveller, page: () => Scaffold(body: Text('TRAVELLER ${(Get.arguments as Map)['userId']}')))];

Widget _host(Widget child) => Scaffold(body: SingleChildScrollView(child: child));

void main() {
  useBuddyRenderScale();
  tearDown(Get.reset);

  group('PeopleNearRail (H1)', () {
    testWidgets('title + chevron calls onMore; cards have no age and no button', (t) async {
      var more = 0;
      await pumpPhone(t, _host(PeopleNearRail(people: [person('a'), person('b', name: 'Riya Shah')], onMore: () => more++)), pages: _pages);
      expect(find.text(PeopleStrings.nearTitle), findsOneWidget);
      await t.tap(find.byType(RailChevron));
      expect(more, 1);
      expect(find.byType(PersonPortraitCard), findsNWidgets(2));
      expect(find.byType(GradientPillButton), findsNothing);
      expect(find.textContaining('27'), findsNothing);
    });

    testWidgets('a card opens the traveller profile', (t) async {
      await pumpPhone(t, _host(PeopleNearRail(people: [person('a')], onMore: () {})), pages: _pages);
      await t.tap(find.byKey(PeopleNearRail.cardKey('a')));
      await t.pumpAndSettle();
      expect(find.text('TRAVELLER a'), findsOneWidget);
    });

    testWidgets('card width is 0.389 of the width (fixed extent rail)', (t) async {
      await pumpPhone(t, _host(PeopleNearRail(people: [person('a'), person('b'), person('c')], onMore: () {})), size: const Size(392, 800));
      expect(t.getSize(find.byKey(PeopleNearRail.cardKey('a'))).width, closeTo(392 * 0.389, 0.5));
    });

    testWidgets('empty list keeps the heading with one line, no chevron', (t) async {
      await pumpPhone(t, _host(PeopleNearRail(people: const [], onMore: () {})));
      expect(find.text(PeopleStrings.nearTitle), findsOneWidget);
      expect(find.text(PeopleStrings.noneNear), findsOneWidget);
      expect(find.byType(RailChevron), findsNothing);
      expect(find.byKey(PeopleNearRail.railKey), findsNothing);
    });
  });

  group('LockedPeopleBlock (H1b)', () {
    testWidgets('at 0: heading and one line, no card, no button', (t) async {
      await pumpPhone(t, _host(const LockedPeopleBlock(count: 0)));
      expect(find.text(PeopleStrings.nearTitle), findsOneWidget);
      expect(find.byType(EmptySectionLine), findsOneWidget);
      expect(find.byType(LockedPersonCard), findsNothing);
      expect(find.byKey(LockedPeopleBlock.getPlusKey), findsNothing);
    });

    for (final (count, cards) in [(1, 1), (2, 2), (3, 3), (9, 3)]) {
      testWidgets('count $count draws $cards locked cards, no chevron, one Get Plus', (t) async {
        await pumpPhone(t, _host(LockedPeopleBlock(count: count)), size: const Size(800, 900));
        expect(find.byType(LockedPersonCard), findsNWidgets(cards));
        expect(find.byType(RailChevron), findsNothing);
        expect(find.text(ItemLimitStrings.getPlus), findsOneWidget);
        expect(find.text(PeopleStrings.nearLockedLine), findsOneWidget);
      });
    }

    testWidgets('Get Plus opens the nearMe sheet with the PEOPLE line, not the digest line', (t) async {
      await pumpPhone(t, _host(const LockedPeopleBlock(count: 2)), toastHost: true);
      await t.tap(find.byKey(LockedPeopleBlock.getPlusKey));
      await settle(t);
      expect(find.byKey(const ValueKey('plus_sheet_nearMe')), findsOneWidget);
      expect(find.text(PeopleStrings.nearLockedLine), findsNWidgets(2), reason: 'block line + sheet body');
      expect(find.text(ItemLimitStrings.featureLine('nearMe')), findsNothing);
    });

    testWidgets('a locked card opens the nearMe sheet, never a profile', (t) async {
      await pumpPhone(t, _host(const LockedPeopleBlock(count: 1)), pages: _pages, toastHost: true);
      await t.tap(find.byKey(LockedPeopleBlock.cardKey(0)));
      await settle(t);
      expect(find.byKey(const ValueKey('plus_sheet_nearMe')), findsOneWidget);
      expect(find.textContaining('TRAVELLER'), findsNothing);
    });
  });

  for (final (size, text) in [(const Size(320, 640), 1.0), (const Size(320, 640), 1.3), (const Size(800, 1280), 1.0)]) {
    testWidgets('rail and locked block fit at ${size.width.toInt()}x${size.height.toInt()} text $text', (t) async {
      await pumpPhone(
        t,
        _host(Column(children: [
          PeopleNearRail(people: [person('a', name: 'Bartholomew-Alexandria Longname'), person('b')], onMore: () {}),
          const LockedPeopleBlock(count: 3),
        ])),
        size: size,
        textScale: text,
      );
      expect(t.takeException(), isNull);
    });
  }
}
