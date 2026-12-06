import 'package:bakhli/features/events/event_city_logic.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/trip/models/trip_city_model.dart';
import 'package:flutter_test/flutter_test.dart';

TripCityModel _c(int k, String n, double lat, double lon) => TripCityModel(cityKey: k, name: n, stateName: 'Uttarakhand', latitude: lat, longitude: lon);

final _cities = [
  _c(1, 'Nainital', 29.38, 79.45),
  _c(2, 'Bhimtal', 29.34, 79.55),
  _c(3, 'Haldwani', 29.22, 79.51),
  _c(4, 'Amritpur', 29.30, 79.50),
  _c(5, 'Bhimeshwar', 29.60, 79.70),
  _c(6, 'Bheemtal Gaon', 29.35, 79.56),
  _c(7, 'Ramnagar', 29.39, 79.12),
];
const _phone = GeoPoint(latitude: 29.39, longitude: 79.46);

void main() {
  test('km is a straight line; under one km reads <1 km', () {
    expect(EventCityLogic.km(29.0, 79.0, 29.0, 79.0), 0);
    expect(EventCityLogic.km(29.0, 79.0, 30.0, 79.0), closeTo(111.2, 0.5));
    expect(EventCityLogic.kmText(0.4), '<1 km');
    expect(EventCityLogic.kmText(22.4), '22 km');
  });

  test('browse: three nearest with km, then every city A to Z in letter groups', () {
    final b = EventCityLogic(_cities, from: _phone).browse();
    expect(b.near, hasLength(3));
    expect(b.near.first.city.name, 'Nainital');
    expect(b.near.every((h) => h.km != null), isTrue);
    expect(b.groups.map((g) => g.letter), ['A', 'B', 'H', 'N', 'R']);
    expect(b.groups[1].hits.map((h) => h.city.name), ['Bheemtal Gaon', 'Bhimeshwar', 'Bhimtal']);
  });

  test('without a phone fix there is no Near you and no km', () {
    final b = EventCityLogic(_cities).browse();
    expect(b.near, isEmpty);
    expect(b.groups.expand((g) => g.hits).every((h) => h.km == null), isTrue);
  });

  test('typing a prefix lists plain matches with the typed letters marked', () {
    final r = EventCityLogic(_cities, from: _phone).search('hal');
    expect(r.didYouMean, isNull);
    expect(r.matches.map((h) => h.city.name), ['Haldwani']);
    expect(r.matches.single.markStart, 0);
    expect(r.matches.single.markEnd, 3);
  });

  test('bheem with no plain match: Did you mean Bhimtal, the other typo hits under Other matches', () {
    final r = EventCityLogic(_cities.where((c) => c.cityKey != 6).toList(), from: _phone).search('bheem');
    expect(r.didYouMean!.city.name, 'Bhimtal');
    expect(r.others.map((h) => h.city.name), contains('Bhimeshwar'));
    expect(r.matches, isEmpty);
    expect(r.didYouMean!.km, isNotNull);
  });

  test('a real prefix match stays on top: no Did you mean, typo hits go under Other matches', () {
    final r = EventCityLogic(_cities, from: _phone).search('bheem');
    expect(r.didYouMean, isNull);
    expect(r.matches.map((h) => h.city.name), ['Bheemtal Gaon']);
    expect(r.others.map((h) => h.city.name), contains('Bhimtal'));
  });

  test('an exact name never shows Did you mean', () {
    final r = EventCityLogic(_cities).search('bhimtal');
    expect(r.didYouMean, isNull);
    expect(r.matches.first.city.name, 'Bhimtal');
  });

  test('no match at all is empty', () {
    expect(EventCityLogic(_cities).search('zzzz').isEmpty, isTrue);
    expect(EventCityLogic(_cities).search('   ').isEmpty, isTrue);
  });
}
