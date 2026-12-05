import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/happening/widgets/teleport_banner.dart';
import 'package:bakhli/features/happening/widgets/event_poster_tile.dart';
import 'package:bakhli/features/outings/list/outing_format.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/trip/data/trip_city_catalog.dart';
import 'package:bakhli/features/trip/models/trip_city_model.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../support/buddy_render.dart';
import '../../support/real_phone.dart';
import 'happening_test_kit.dart';
import 'photo_test_kit.dart';

Outing _event({String title = 'Lake clean-up', String? place = 'Tallital Boat Club', String at = '2030-12-05T12:30:00Z'}) =>
    Outing.parse(eventJson('trip-1', title: title, place: place, eventAt: at));

Widget _grid(Outing o, {double width = 176}) => Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: SizedBox(width: width, height: EventPosterTile.heightOf(context, width), child: EventPosterTile(outing: o)),
        ),
      ),
    );

Outing _photoEvent({String? cover, String visibility = 'public', String title = 'Lake clean-up'}) => Outing.parse({
      ...eventJson('trip-1', title: title),
      'coverUrl': ?cover,
      'visibility': visibility,
    });

final _wheel = find.byWidgetPredicate((w) => w is Art3D && w.asset == ListingArt.ferrisWheel);

// WCAG contrast of white text over a white photo under navy of this alpha.
double _whiteOn(double alpha) {
  const navy = Color(0xFF0A0E28);
  final under = Color.alphaBlend(navy.withValues(alpha: alpha), Colors.white);
  return 1.05 / (under.computeLuminance() + 0.05);
}

double _scrimAlphaAt(WidgetTester t, Key key, double f) {
  final box = t.widget<DecoratedBox>(find.byKey(key));
  final g = (box.decoration as BoxDecoration).gradient! as LinearGradient;
  final stops = g.stops!;
  if (f <= stops.first) return g.colors.first.a;
  for (var i = 1; i < stops.length; i++) {
    if (f <= stops[i]) return g.colors[i - 1].a + (g.colors[i].a - g.colors[i - 1].a) * (f - stops[i - 1]) / (stops[i] - stops[i - 1]);
  }
  return g.colors.last.a;
}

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

  testWidgets('a loaded photo: no ferris wheel, the strong shade, white text and date chip as today', (tester) async {
    await servePhotos(tester);
    final o = _photoEvent(cover: whiteUrl);
    await pumpPhone(tester, _grid(o));
    await settlePhotos(tester);
    expect(_wheel, findsNothing);
    expect(find.byKey(EventPosterTile.photoScrimKey), findsOneWidget);
    expect(tester.widget<Text>(find.text('Lake clean-up')).style!.color, Colors.white);
    expect((tester.widget<Container>(find.byKey(EventPosterTile.dateKey)).decoration! as BoxDecoration).color, HappeningLook.dateChip);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no cover URL: the city photo of the event city, with the same shade', (tester) async {
    await servePhotos(tester);
    final o = _photoEvent();
    Get.put<TripCityCatalog>(TripCityCatalog()..seedForTest([TripCityModel(cityKey: o.city.key, name: o.city.name, latitude: 29, longitude: 79, coverUrl: cityUrl)]));
    await pumpPhone(tester, _grid(o));
    await settlePhotos(tester);
    expect(tester.widgetList<CachedNetworkImage>(find.byType(CachedNetworkImage)).map((i) => i.imageUrl), contains(cityUrl));
    expect(_wheel, findsNothing);
    expect(find.byKey(EventPosterTile.photoScrimKey), findsOneWidget);
  });

  testWidgets('a dead photo and no city photo keep today: ferris wheel, no photo shade', (tester) async {
    Get.put<TripCityCatalog>(TripCityCatalog()..seedForTest(const []));
    await pumpPhone(tester, _grid(_photoEvent(cover: 'https://photos.test/gone.png')));
    await settlePhotos(tester);
    expect(_wheel, findsOneWidget);
    expect(find.byKey(EventPosterTile.photoScrimKey), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('friends tag is shown and spoken; a public event has none', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpPhone(tester, _grid(_photoEvent(visibility: 'friends')));
    expect(find.text('Friends'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'going\. Friends$')), findsOneWidget);
    await pumpPhone(tester, _grid(_photoEvent()));
    expect(find.byKey(EventPosterTile.tagKey), findsNothing);
    expect(find.text('Friends'), findsNothing);
    semantics.dispose();
  });

  for (final scale in const [1.0, 1.3, 2.0]) {
    testWidgets('320 wide, text $scale: the tag never covers the date chip or the title, and the text stays readable on white', (tester) async {
      const width = 141.0;
      await servePhotos(tester);
      final o = _photoEvent(cover: whiteUrl, visibility: 'friends', title: 'Two line title of an evening event by the lake');
      await pumpPhone(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) => SingleChildScrollView(
              child: SizedBox(width: width, height: EventPosterTile.heightOf(context, width, tagged: true), child: EventPosterTile(outing: o)),
            ),
          ),
        ),
        size: const Size(320, 640),
        textScale: scale,
      );
      await settlePhotos(tester);
      expect(tester.takeException(), isNull);
      final tile = tester.getRect(find.byType(EventPosterTile));
      final chip = tester.getRect(find.byKey(EventPosterTile.dateKey));
      final tag = tester.getRect(find.byKey(EventPosterTile.tagKey));
      final title = tester.getRect(find.textContaining('Two line title'));
      expect(tag.overlaps(chip), isFalse);
      expect(tag.bottom, lessThanOrEqualTo(title.top));
      expect(chip.bottom, lessThanOrEqualTo(title.top));
      expect(tag.right, lessThanOrEqualTo(tile.right));
      expect(_whiteOn(_scrimAlphaAt(tester, EventPosterTile.photoScrimKey, (title.top - tile.top) / tile.height)), greaterThanOrEqualTo(4.5));
      // The only shade is at the bottom: the photo behind the date chip is left as it is.
      expect(_scrimAlphaAt(tester, EventPosterTile.photoScrimKey, 0), 0);
    });
  }
}
