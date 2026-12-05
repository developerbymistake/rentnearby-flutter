import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/explore/search/search_plan_card.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/trip/data/trip_city_catalog.dart';
import 'package:bakhli/features/trip/models/trip_city_model.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/real_phone.dart';
import 'search_test_kit.dart';

const _cover = 'https://res.cloudinary.com/demo/image/upload/c_fill,w_480,h_360/place.jpg';
const _city = 'https://res.cloudinary.com/demo/image/upload/c_fill,w_480,h_360/city.jpg';

Outing _outing({String? cover, String kind = 'plan'}) => Outing.parse({...cardJson('a', kind: kind, title: 'Lake weekend', myState: 'none'), 'coverUrl': ?cover});

void _catalogWithPhoto() => Get.put<TripCityCatalog>(
      TripCityCatalog()
        ..seedForTest(const [TripCityModel(cityKey: 210000001, name: 'Nainital', latitude: 29, longitude: 79, coverUrl: _city)]),
    );

Future<void> _pump(WidgetTester t, Outing o, {String? placeLine, Size size = phoneSize, double scale = 1}) =>
    pumpPhone(t, Scaffold(body: ListView(children: [SearchPlanCard(outing: o, placeLine: placeLine, onTap: () {})])), size: size, textScale: scale);

Color? _kindColor(WidgetTester t) => (t.widget<Container>(find.byKey(SearchPlanCard.kindKey)).decoration! as BoxDecoration).color;

void main() {
  tearDown(Get.reset);

  testWidgets('the cover URL wins; a dead one falls to the city photo', (t) async {
    _catalogWithPhoto();
    await _pump(t, _outing(cover: _cover));
    final image = t.widget<CachedNetworkImage>(find.byKey(SearchPlanCard.photoKey));
    expect(image.imageUrl, _cover);
    expect(image.memCacheWidth, isNotNull);
    final next = image.errorWidget!(t.element(find.byKey(SearchPlanCard.photoKey)), _cover, Exception('gone'));
    expect((next as CachedNetworkImage).imageUrl, _city);
  });

  testWidgets('no cover URL: the city photo of the catalog', (t) async {
    _catalogWithPhoto();
    await _pump(t, _outing());
    expect(t.widget<CachedNetworkImage>(find.byKey(SearchPlanCard.photoKey)).imageUrl, _city);
  });

  testWidgets('neither: the art, no image', (t) async {
    await _pump(t, _outing());
    expect(find.byType(CachedNetworkImage), findsNothing);
    expect(find.byType(Art3D), findsOneWidget);
  });

  testWidgets('the Event pill is orange, the Plan pill stays dark', (t) async {
    await _pump(t, _outing(kind: 'event'));
    expect(_kindColor(t), ListingPalette.sunrise.text);
    await _pump(t, _outing());
    expect(_kindColor(t), Ink3D.title.withValues(alpha: Alpha.v55));
  });

  testWidgets('a given place line replaces the place (320, large text)', (t) async {
    await _pump(t, _outing(cover: _cover), placeLine: 'Nainital · near Rishikesh', size: const Size(320, 640), scale: 1.3);
    expect(find.text('Nainital · near Rishikesh'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('a friend plan shows the Friends line, a public one does not', (t) async {
    await _pump(t, Outing.parse({...cardJson('a', myState: 'none'), 'visibility': 'friends'}));
    expect(find.text('Friends'), findsOneWidget);
    await _pump(t, _outing());
    expect(find.text('Friends'), findsNothing);
  });
}
