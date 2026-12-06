import 'package:bakhli/utils/city_typo_match.dart';
import 'package:bakhli/utils/search_fold.dart';
import 'package:flutter_test/flutter_test.dart';

TypoMatch? _m(String name, String q) => CityTypoMatch.of(SearchFold.fold(name), SearchFold.fold(q));

void main() {
  test('distance counts insert, delete, replace and a swap of neighbours', () {
    expect(CityTypoMatch.distance('bhim', 'bhim'), 0);
    expect(CityTypoMatch.distance('bheem', 'bhim'), 2);
    expect(CityTypoMatch.distance('nianital', 'nainital'), 1);
    expect(CityTypoMatch.distance('', 'abc'), 3);
  });

  test('bheem finds Bhimtal; the match starts at the word', () {
    final m = _m('Bhimtal', 'bheem');
    expect(m, isNotNull);
    expect(m!.distance, 2);
    expect(m.start, 0);
  });

  test('a later word of the name can match', () {
    final m = _m('Ram Nagar', 'nagr');
    expect(m!.start, 4);
  });

  test('accents and case are folded by the caller; a swap inside the name is one edit', () {
    expect(_m('Nainital', 'nianital')!.distance, 1);
  });

  test('short queries, other first letters and far names do not match', () {
    expect(_m('Bhimtal', 'bhi'), isNull);
    expect(_m('Bhimtal', 'shimtal'), isNull);
    expect(_m('Haldwani', 'bheem'), isNull);
    expect(_m('Rani', 'rampur'), isNull);
  });

  test('about 200 names are scanned quickly', () {
    final names = [for (var i = 0; i < 200; i++) SearchFold.fold('Village Number $i')];
    final sw = Stopwatch()..start();
    for (final n in names) {
      CityTypoMatch.of(n, 'vilage');
    }
    expect(sw.elapsedMilliseconds, lessThan(200));
  });
}
