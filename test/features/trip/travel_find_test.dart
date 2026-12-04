import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/features/trip/travel_find.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final opened = <(String, Map<String, dynamic>)>[];

  setUp(() {
    opened.clear();
    TravelFind.allowed = (_) => true;
    TravelFind.open = (route, args) async => opened.add((route, args));
  });

  tearDown(TravelFind.reset);

  test('Stay and Taxi open the trip city list with its name and point', () async {
    await TravelFind.stay(cityName: 'Nainital', lat: 29.38, lng: 79.45);
    await TravelFind.taxi(cityName: 'Nainital', lat: 29.38, lng: 79.45);
    expect(opened.map((o) => o.$1), [AppRoutes.stayBrowse, AppRoutes.taxiBrowse]);
    for (final o in opened) {
      expect(o.$2, {'cityName': 'Nainital', 'lat': 29.38, 'lng': 79.45});
    }
  });

  test('a tab switched off opens nothing', () async {
    TravelFind.allowed = (route) => route != AppRoutes.stayBrowse;
    expect(TravelFind.staysOn, isFalse);
    expect(TravelFind.taxiOn, isTrue);
    await TravelFind.stay(cityName: 'Nainital', lat: 29.38, lng: 79.45);
    expect(opened, isEmpty);
  });

  test('TravelCity reads only complete args; anything else keeps the usual list', () {
    final c = TravelCity.from({'cityName': 'Nainital', 'lat': 29, 'lng': 79.45})!;
    expect((c.name, c.lat, c.lng), ('Nainital', 29.0, 79.45));
    for (final bad in <Object?>[
      null,
      'x',
      <String, dynamic>{},
      {'cityName': '', 'lat': 1.0, 'lng': 2.0},
      {'cityName': 'A', 'lat': 1.0},
      {'cityName': 'A', 'lat': '1', 'lng': 2.0},
      {'cityName': 'A', 'lat': 91.0, 'lng': 2.0},
    ]) {
      expect(TravelCity.from(bad), isNull, reason: '$bad');
    }
  });
}
