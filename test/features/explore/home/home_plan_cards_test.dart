import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/explore/home/home_plan_cards.dart';
import 'package:bakhli/features/explore/widgets/rail_chevron.dart';
import 'package:bakhli/features/outings/list/outing_cover_card.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/trip/data/trip_city_catalog.dart';
import 'package:bakhli/features/trip/models/trip_city_model.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import '../../../support/real_phone.dart';
import '../../happening/happening_test_kit.dart';
import '../../happening/photo_test_kit.dart';

Outing _plan({String? cover, String visibility = 'public', String title = 'Lake weekend'}) =>
    Outing.parse({...cardJson('p1', title: title), 'coverUrl': ?cover, 'visibility': visibility});

TripCityCatalog _catalog([String? photo]) {
  final city = _plan().city;
  return Get.put<TripCityCatalog>(
    TripCityCatalog()
      ..seedForTest([if (photo != null) TripCityModel(cityKey: city.key, name: city.name, latitude: 29, longitude: 79, coverUrl: photo)]),
  );
}

Widget _trending(Outing o, {double width = 280}) => Scaffold(
      body: SingleChildScrollView(
        child: Align(alignment: Alignment.topLeft, child: TrendingPlanCard(outing: o, width: width, minHeight: 176, onTap: () {})),
      ),
    );

Widget _upcoming(Outing o) => Scaffold(body: ListView(padding: const EdgeInsets.all(14), children: [UpcomingTicket(outing: o, onTap: () {})]));

List<String> _urls(WidgetTester t) => t.widgetList<CachedNetworkImage>(find.byType(CachedNetworkImage)).map((i) => i.imageUrl).toList();

Color? _glass(WidgetTester t, String title) =>
    (t.widget<Container>(find.ancestor(of: find.text(title), matching: find.byType(Container)).first).decoration! as BoxDecoration).color;

void main() {
  useBuddyRenderScale();
  tearDown(Get.reset);

  testWidgets('Trending: the cover photo fills the card, the glass panel keeps its dark text', (t) async {
    _catalog();
    await servePhotos(t);
    await pumpPhone(t, _trending(_plan(cover: brightUrl)));
    await settlePhotos(t);
    expect(_urls(t), [brightUrl]);
    expect(find.byType(MountainScene), findsNothing);
    expect(t.getSize(find.byType(RawImage).first), t.getSize(find.byType(TrendingPlanCard)));
    expect(_glass(t, 'Lake weekend'), ExploreLook.glass);
    expect(t.widget<Text>(find.text('Lake weekend')).style!.color, Ink3D.title);
  });

  testWidgets('Trending: no cover URL = city photo; dead photos and no photo = the mountains of today', (t) async {
    _catalog(cityUrl);
    await servePhotos(t);
    await pumpPhone(t, _trending(_plan()));
    await settlePhotos(t);
    expect(_urls(t), [cityUrl]);
    expect(find.byType(MountainScene), findsNothing);

    Get.reset();
    _catalog();
    for (final o in [_plan(), _plan(cover: 'https://photos.test/gone.png')]) {
      await t.pumpWidget(const SizedBox.shrink());
      await pumpPhone(t, _trending(o));
      await settlePhotos(t);
      final scene = t.widget<MountainScene>(find.byType(MountainScene));
      expect(scene.palette, MountainPalette.of(o.tripId));
      expect(t.takeException(), isNull);
    }
  });

  testWidgets('Friends tag on Trending and Upcoming, spoken; none for public', (t) async {
    final semantics = t.ensureSemantics();
    _catalog();
    for (final card in [_trending, _upcoming]) {
      await pumpPhone(t, card(_plan(visibility: 'friends')));
      expect(find.text('Friends'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'\. Friends$')), findsOneWidget);
      await pumpPhone(t, card(_plan()));
      expect(find.text('Friends'), findsNothing);
      expect(find.text('Public'), findsNothing);
    }
    semantics.dispose();
  });

  for (final scale in const [1.0, 1.3, 2.0]) {
    testWidgets('320 wide, text $scale: the tags do not cover the title or the date stub', (t) async {
      _catalog();
      const title = 'A long weekend plan around the lake and the hills';
      final o = _plan(visibility: 'friends', title: title);
      await pumpPhone(t, _upcoming(o), size: const Size(320, 640), textScale: scale);
      expect(t.takeException(), isNull);
      final tag = t.getRect(find.text('Friends'));
      final kind = t.getRect(find.text('Plan'));
      expect(tag.right, lessThan(kind.left));
      expect(tag.left, greaterThanOrEqualTo(0));
      expect(tag.bottom, lessThanOrEqualTo(t.getRect(find.text(title)).top));
      final day = find.text('JAN').evaluate().isEmpty ? null : t.getRect(find.text('JAN'));
      if (day != null) expect(tag.overlaps(day), isFalse);

      await pumpPhone(t, _trending(o, width: 240), size: const Size(320, 640), textScale: scale);
      expect(t.takeException(), isNull);
      expect(t.getRect(find.text('Friends')).overlaps(t.getRect(find.text('Plan'))), isFalse);
      expect(t.getRect(find.text('Friends')).bottom, lessThanOrEqualTo(t.getRect(find.text(title)).top));
    });
  }

  for (final (name, card) in <(String, Widget Function(Outing))>[
    ('PlanListCard', (o) => PlanListCard(outing: o, onTap: () {})),
    ('HubOutingCard', (o) => HubOutingCard(outing: o)),
  ]) {
    testWidgets('$name: cover photo, else the city photo (also when the cover is dead), else the colour of today', (t) async {
      Future<void> show(Outing o) async {
        await t.pumpWidget(const SizedBox.shrink());
        await pumpPhone(t, Scaffold(body: ListView(children: [card(o)])));
        await settlePhotos(t);
        expect(t.takeException(), isNull);
      }

      final art = name == 'PlanListCard' ? findsOneWidget : findsNothing;
      _catalog(cityUrl);
      await servePhotos(t);
      await show(_plan(cover: brightUrl));
      expect(_urls(t), [brightUrl]);
      expect(find.byType(RawImage), findsOneWidget);
      expect(find.byType(Art3D), findsNothing, reason: 'no drawing over a photo');
      await show(_plan(cover: 'https://photos.test/gone.png'));
      expect(_urls(t), contains(cityUrl));
      expect(find.byType(Art3D), findsNothing);
      await show(_plan());
      expect(_urls(t), [cityUrl]);

      Get.reset();
      _catalog();
      for (final o in [_plan(), _plan(cover: 'https://photos.test/gone.png')]) {
        await show(o);
        expect(find.byType(MountainScene), findsNothing);
        expect(find.byType(Art3D), art);
      }
    });
  }

  testWidgets('see-all card (PlanListCard) already shows the friends tag', (t) async {
    _catalog();
    await pumpPhone(t, Scaffold(body: ListView(children: [PlanListCard(outing: _plan(visibility: 'friends'), onTap: () {})])));
    expect(find.text('Friends'), findsOneWidget);
  });
}
