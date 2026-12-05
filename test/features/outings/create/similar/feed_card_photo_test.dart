import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/outings/feed/feed_card.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/trip/data/trip_city_catalog.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../../support/real_phone.dart';
import '../../../happening/photo_test_kit.dart';
import 'similar_test_kit.dart';

Outing _outing({String? cover, String visibility = 'public'}) => Outing.parse({...simCard('a', visibility: visibility), 'coverUrl': ?cover});

Future<void> _pump(WidgetTester t, Outing o, {double scale = 1}) =>
    pumpPhone(t, Scaffold(body: ListView(children: [FeedCard(outing: o, onTap: () {})])), textScale: scale);

final _art = find.byWidgetPredicate((w) => w is Art3D && w.asset == ListingArt.mountain);

void main() {
  setUp(() => Get.put<TripCityCatalog>(TripCityCatalog()..seedForTest(const [])));
  tearDown(Get.reset);

  testWidgets('a loaded photo replaces the art; the frame height does not change', (t) async {
    await _pump(t, _outing());
    final height = t.getSize(find.byType(FeedCard)).height;
    expect(find.byType(CachedNetworkImage), findsNothing);
    expect(_art, findsOneWidget);

    await servePhotos(t);
    await t.pumpWidget(const SizedBox.shrink());
    await _pump(t, _outing(cover: brightUrl));
    await settlePhotos(t);
    expect(find.byType(RawImage), findsWidgets);
    expect(_art, findsNothing);
    expect(t.getSize(find.byType(FeedCard)).height, height);
    expect(find.text('Plan'), findsOneWidget);
  });

  testWidgets('a dead photo keeps the art', (t) async {
    await _pump(t, _outing(cover: 'https://photos.test/gone.png'));
    await settlePhotos(t);
    expect(_art, findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('a friend plan carries the Friends chip, large text included', (t) async {
    await _pump(t, _outing(visibility: 'friends'), scale: 1.3);
    expect(find.text('Friends'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
