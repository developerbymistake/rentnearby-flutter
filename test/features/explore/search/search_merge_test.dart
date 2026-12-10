import 'package:bakhli/utils/search_merge.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _City = ({String name, String district});

List<String> _run(String query, List<_City> cities, List<String> places) => [
      for (final r in mergeSearch<_City, String>(
        query,
        cities: cities,
        cityName: (c) => c.name,
        cityDistrict: (c) => c.district,
        places: places,
        placeName: (p) => p,
      ))
        r is String ? r : (r as _City).name,
    ];

void main() {
  test('"kinnaur": a place named so is first, cities that only lie in the district are last', () {
    final got = _run(
      'Kinnaur',
      const [(name: 'Kalpa', district: 'Kinnaur'), (name: 'Sangla', district: 'Kinnaur')],
      const ['Old Kinnaur Fort', 'Kinnaur Kailash'],
    );
    expect(got, ['Kinnaur Kailash', 'Old Kinnaur Fort', 'Kalpa', 'Sangla']);
  });

  test('an exact city beats a prefix place; inside one tier cities come first', () {
    final got = _run(
      'manali',
      const [(name: 'Manali', district: 'Kullu'), (name: 'Manali South', district: 'Kullu'), (name: 'Old Manali', district: 'Kullu')],
      const ['Manali Sanctuary', 'Manali', 'New Manali', 'Upmanali'],
    );
    expect(got, ['Manali', 'Manali', 'Manali South', 'Manali Sanctuary', 'Old Manali', 'New Manali', 'Upmanali']);
  });

  test('the incoming order is kept inside a group', () {
    expect(_run('na', const [(name: 'Naz', district: ''), (name: 'Nab', district: '')], const ['Nay', 'Naa']), ['Naz', 'Nab', 'Nay', 'Naa']);
  });
}
