import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/happening/widgets/event_poster_tile.dart';
import 'package:bakhli/features/outings/list/outing_format.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../support/buddy_render.dart';
import '../../support/real_phone.dart';
import 'happening_test_kit.dart';

Outing _event({String title = 'Lake clean-up', String? place = 'Tallital Boat Club', String at = '2030-12-05T12:30:00Z'}) =>
    Outing.parse(eventJson('trip-1', title: title, place: place, eventAt: at));

Widget _grid(Outing o, {double width = 176}) => Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: SizedBox(width: width, height: EventPosterTile.heightOf(context, width), child: EventPosterTile(outing: o)),
        ),
      ),
    );

void main() {
  useBuddyRenderScale();
  tearDown(Get.reset);

  test('date chip values: day number, month upper case, IST-free local time from OutingFormat', () {
    final o = _event();
    final at = (o.when as OutingAt).eventAt;
    final (day, month, time) = EventPosterTile.dateOf(o)!;
    expect(day, '${at.toLocal().day}');
    expect(month, OutingFormat.day(at.toLocal()).split(' ').first.toUpperCase());
    expect(month, month.toUpperCase());
    expect(time, OutingFormat.time(at));
    final plan = Outing.parse(cardJson('p1'));
    expect(EventPosterTile.dateOf(plan), isNull);
  });

  testWidgets('tile: title, place, going, date chip, ferris wheel art, semantics like FeedCard, no lock', (tester) async {
    final semantics = tester.ensureSemantics();
    final o = _event();
    await pumpPhone(tester, _grid(o));
    final (day, month, time) = EventPosterTile.dateOf(o)!;
    expect(find.text('Lake clean-up'), findsOneWidget);
    expect(find.text('Tallital Boat Club'), findsOneWidget);
    expect(find.text(OutingStrings.going(3)), findsOneWidget);
    expect(find.text(day), findsOneWidget);
    expect(find.text(month), findsOneWidget);
    expect(find.text(time), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is Art3D && w.asset == ListingArt.ferrisWheel), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is Art3D && w.asset == ListingArt.locked), findsNothing);
    expect(find.bySemanticsLabel(RegExp('^Event\\. Lake clean-up\\. Tallital Boat Club\\.')), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('title is 2 lines + ellipsis, place 1 line + ellipsis; no place row when unknown', (tester) async {
    final long = _event(title: 'A very long event title that keeps going across many many words to the end', place: 'A place with a long long name near the lake shore');
    await pumpPhone(tester, _grid(long, width: 142), size: const Size(320, 640), textScale: 1.3);
    final title = tester.renderObject<RenderParagraph>(find.textContaining('A very long event'));
    expect(title.maxLines, 2);
    expect(title.overflow, TextOverflow.ellipsis);
    final place = tester.renderObject<RenderParagraph>(find.textContaining('A place with'));
    expect(place.maxLines, 1);
    expect(place.overflow, TextOverflow.ellipsis);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    final noPlace = Outing.parse({...eventJson('trip-2', place: null), 'city': {'key': 1, 'name': '', 'state': ''}});
    await pumpPhone(tester, _grid(noPlace));
    expect(find.byIcon(Icons.place_rounded), findsNothing);
    expect(find.byIcon(Icons.people_alt_rounded), findsOneWidget);
  });

  testWidgets('tap opens the existing event page (E1)', (tester) async {
    await pumpPhone(
      tester,
      _grid(_event()),
      pages: [GetPage(name: OutingRouteNames.page, page: () => Text('page ${Get.arguments['tripId']}'))],
    );
    await tester.tap(find.byKey(EventPosterTile.keyOf('trip-1')));
    await tester.pumpAndSettle();
    expect(find.text('page trip-1'), findsOneWidget);
  });

  for (final size in const [Size(320, 640), Size(392, 800), Size(800, 1280)]) {
    for (final scale in const [1.0, 1.3]) {
      testWidgets('grid tile fits at ${size.width.toInt()} text $scale and grows with the text scale', (tester) async {
        final width = ((size.width > 640 ? 640 : size.width) - 24 * 0.8 - 12 * 0.72) / 2;
        await pumpPhone(tester, _grid(_event(title: 'Two line title of an evening event by the lake'), width: width), size: size, textScale: scale);
        expect(tester.takeException(), isNull);
        final h = tester.getSize(find.byType(EventPosterTile)).height;
        expect(h, greaterThanOrEqualTo(DS.s(238) - 0.01));
      });
    }
  }
}
