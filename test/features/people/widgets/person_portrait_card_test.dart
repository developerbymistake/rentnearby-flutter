import 'dart:convert';
import 'dart:io';

import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/explore/models/explore_models.dart';
import 'package:bakhli/features/friends/widgets/plus_crown.dart';
import 'package:bakhli/features/people/people_strings.dart';
import 'package:bakhli/features/people/widgets/person_portrait_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import '../../../support/five_sizes.dart';
import '../../../support/real_phone.dart';

Map<String, dynamic> _x(String name) => jsonDecode(File('test/features/explore/kit/samples/$name').readAsStringSync()) as Map<String, dynamic>;

PersonCard _card([Map<String, dynamic> over = const {}]) => PersonCard.fromJson({..._x('person_card.json'), ...over});

final _pages = [GetPage(name: AppRoutes.traveller, page: () => Scaffold(body: Text('TRAVELLER ${(Get.arguments as Map)['userId']}')))];

Widget _rail(PersonCard p, {PortraitSize size = PortraitSize.rail}) => Scaffold(
      body: LayoutBuilder(builder: (context, box) {
        final w = size == PortraitSize.rail ? box.maxWidth * 0.389 : (box.maxWidth - DS.s(13) * 3) / 2;
        return Align(alignment: Alignment.topLeft, child: PersonPortraitCard(person: p, width: w, size: size));
      }),
    );

void main() {
  useBuddyRenderScale();
  tearDown(Get.reset);

  test('pill mapping: the two wire lines, anything else no pill', () {
    expect(PeopleStrings.activeLabel('active today'), 'Active today');
    expect(PeopleStrings.activeLabel('Active This Week '), 'Active this week');
    expect(PeopleStrings.activeLabel('active this month'), isNull);
    expect(PeopleStrings.activeLabel(null), isNull);
  });

  testWidgets('first name, pill, crown for a Plus member; no age, no button', (t) async {
    await pumpPhone(t, _rail(_card()), pages: _pages);
    expect(find.text('Aman'), findsOneWidget);
    expect(find.text('Active today'), findsOneWidget);
    expect(find.byKey(PlusCrown.crownKey), findsOneWidget);
    expect(find.textContaining('27'), findsNothing);
    expect(find.byType(GradientPillButton), findsNothing);
    expect(find.byType(ElevatedButton), findsNothing);
    expect(find.byType(TextButton), findsNothing);
    expect(find.bySemanticsLabel('Aman Rawat'), findsOneWidget);
  });

  testWidgets('no crown without Plus, no pill without an active line', (t) async {
    await pumpPhone(t, _rail(_card({'plus': false, 'activeLine': null})), pages: _pages);
    expect(find.byKey(PlusCrown.crownKey), findsNothing);
    expect(find.text('Active today'), findsNothing);
    expect(find.text('Active this week'), findsNothing);
  });

  testWidgets('pin + home city under the name; no home city = no line', (t) async {
    await pumpPhone(t, _rail(_card(), size: PortraitSize.grid), pages: _pages);
    final city = t.getRect(find.text('Dehradun'));
    expect(city.top, greaterThanOrEqualTo(t.getRect(find.text('Aman')).bottom));
    for (final none in [null, '  ']) {
      await t.pumpWidget(const SizedBox.shrink());
      await pumpPhone(t, _rail(_card({'homeCity': none})), pages: _pages);
      expect(find.byWidgetPredicate((w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName == ListingArt.roundPushpin), findsNothing);
    }
  });

  testSevenSizes('long name and long city stay under the active pill',
      () => _rail(_card({'name': 'Abhimanyuvardhanaditya Rawat', 'homeCity': 'Thiruvananthapuram Cantonment Area', 'activeLine': 'active this week'}), size: PortraitSize.grid),
      sizes: const [Size(320, 640), Size(392, 800)], check: (t, size, scale) async {
    final city = find.text('Thiruvananthapuram Cantonment Area');
    expect(t.widget<Text>(city).overflow, TextOverflow.ellipsis);
    expect(t.getRect(find.text('Abhimanyuvardhanaditya')).top, greaterThan(t.getRect(find.text('Active this week')).bottom));
  });

  testWidgets('the whole card opens the traveller profile', (t) async {
    await pumpPhone(t, _rail(_card()), pages: _pages);
    await t.tap(find.byType(PersonPortraitCard));
    await t.pumpAndSettle();
    expect(find.text('TRAVELLER 11111111-1111-4111-8111-111111111111'), findsOneWidget);
  });

  testWidgets('no photo = tint, hex pattern and initial', (t) async {
    await pumpPhone(t, _rail(_card({'photoUrl': null, 'cardPhotoUrl': null})), pages: _pages);
    final fill = find.byType(PersonTintFill);
    expect(fill, findsOneWidget);
    expect(find.descendant(of: fill, matching: find.byType(CustomPaint)), findsWidgets);
    expect(find.descendant(of: fill, matching: find.text('A')), findsOneWidget);
    final bg = t.widget<DecoratedBox>(find.descendant(of: fill, matching: find.byType(DecoratedBox)).first);
    expect((bg.decoration as BoxDecoration).gradient, PersonTint.of('11111111-1111-4111-8111-111111111111').gradient);
    expect(find.text('Aman'), findsOneWidget);
  });

  testWidgets('a photo that is loading or failed shows the tint card, not the old bright gradient', (t) async {
    await pumpPhone(t, _rail(_card()), pages: _pages);
    expect(find.byType(PersonTintFill), findsOneWidget);
  });

  testWidgets('bottomLine is part of the semantics label', (t) async {
    final h = t.ensureSemantics();
    await pumpPhone(t, SizedBox(width: 200, child: PersonPortraitCard(person: _card(), width: 200, bottomLine: '2 days ago')), pages: _pages);
    expect(find.bySemanticsLabel('Aman Rawat, 2 days ago'), findsOneWidget);
    h.dispose();
  });

  testWidgets('grid card keeps the 1.40 ratio and shows no dates', (t) async {
    await pumpPhone(t, _rail(_card(), size: PortraitSize.grid), pages: _pages);
    expect(find.textContaining('Dec'), findsNothing);
    final s = t.getSize(find.byType(PersonPortraitCard));
    expect(s.height / s.width, closeTo(1.40, 0.01));
  });

  testWidgets('rail ratio is 1.43 at normal text', (t) async {
    await pumpPhone(t, _rail(_card()), pages: _pages);
    final s = t.getSize(find.byType(PersonPortraitCard));
    expect(s.height / s.width, closeTo(1.43, 0.01));
  });

  testSevenSizes('a long name ellipsizes on one line, nothing overflows', () => _rail(_card({'name': 'Abhimanyuvardhanaditya Singhania Rawat', 'activeLine': 'active this week'})), check: (t, size, scale) async {
    final name = t.widget<Text>(find.text('Abhimanyuvardhanaditya'));
    expect(name.maxLines, 1);
    expect(name.overflow, TextOverflow.ellipsis);
  }, sizes: const [Size(320, 640), Size(392, 800), Size(800, 1280)]);

  testSevenSizes('grid card fits', () => _rail(_card({'activeLine': 'active this week'}), size: PortraitSize.grid),
      sizes: const [Size(320, 640), Size(392, 800)]);

  testWidgets('heightOf grows with large text so nothing is clipped', (t) async {
    late double normal, large;
    await pumpPhone(t, Builder(builder: (c) {
      normal = PersonPortraitCard.heightOf(c, 60);
      return const SizedBox.shrink();
    }));
    await t.pumpWidget(const SizedBox.shrink());
    await pumpPhone(t, Builder(builder: (c) {
      large = PersonPortraitCard.heightOf(c, 60);
      return const SizedBox.shrink();
    }), textScale: 2.0);
    expect(large, greaterThan(normal));
    expect(normal, greaterThan(60 * 1.43));
  });
}
