import 'dart:convert';
import 'dart:io';

import 'package:bakhli/features/explore/search/place_index_store.dart';
import 'package:bakhli/features/explore/search/place_search_logic.dart';
import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/design/design.dart';
import 'package:flutter_test/flutter_test.dart';

List<int> _body(List<Object?> spots) => utf8.encode(jsonEncode({'version': 'v1', 'spots': spots}));

PlaceIndexAnswer _ok(List<Object?> spots, [String etag = '"v1"']) => PlaceIndexAnswer(status: 200, bytes: _body(spots), etag: etag);

void main() {
  test('the body is read plain, gzipped or in the data envelope; broken rows are skipped; not an index = null', () {
    final rows = [
      ['Naini Lake', 1, 'lake'],
      ['No city', null, 'lake'],
      ['', 2, 'lake'],
      ['Short', 3],
      'junk',
    ];
    for (final bytes in [_body(rows), gzip.encode(_body(rows)), utf8.encode(jsonEncode({'data': {'version': 'v1', 'spots': rows}}))]) {
      final places = decodePlaceIndex(bytes)!.places;
      expect(places.map((p) => (p.name, p.cityKey, p.category)), [('Naini Lake', 1, 'lake'), ('Short', 3, '')]);
    }
    expect(decodePlaceIndex(utf8.encode('{"oops":1}')), isNull);
    expect(decodePlaceIndex(utf8.encode('not json')), isNull);
  });

  test('disk copy first, the tag sent back, at most one ask per 10 minutes, a 304 keeps the copy', () async {
    final box = MemoryOutingBox();
    var now = DateTime(2030, 1, 1, 10);
    final tags = <String?>[];
    var answer = _ok([
      ['Naini Lake', 1, 'lake'],
    ]);
    PlaceIndexStore make() => PlaceIndexStore(
          box: box,
          clock: () => now,
          fetch: (tag) async {
            tags.add(tag);
            return answer;
          },
        );
    final first = make();
    await first.load();
    await first.load();
    expect(tags, [null]);
    expect(first.state, PlaceIndexState.ready);
    now = now.add(const Duration(minutes: 11));
    answer = const PlaceIndexAnswer(status: 304);
    await first.load();
    expect(tags, [null, '"v1"']);
    expect(first.places.single.name, 'Naini Lake');

    final second = make();
    await second.load();
    expect(tags.last, '"v1"', reason: 'the disk copy brings its tag');
    expect(second.places.single.name, 'Naini Lake');
  });

  test('no network: failed without a copy, still ready with one; force asks again', () async {
    var asked = 0;
    final empty = PlaceIndexStore(
      box: MemoryOutingBox(),
      fetch: (_) async {
        asked++;
        throw Exception('offline');
      },
    );
    await empty.load();
    expect(empty.state, PlaceIndexState.failed);
    await empty.load(force: true);
    expect(asked, 2);

    final box = MemoryOutingBox();
    await PlaceIndexStore(box: box, fetch: (_) async => _ok([['Naini Lake', 1, 'lake']])).load();
    final offline = PlaceIndexStore(box: box, fetch: (_) async => throw Exception('offline'));
    await offline.load();
    expect(offline.state, PlaceIndexState.ready);
    expect(offline.places, hasLength(1));
  });

  test('match: at least 2 letters, prefix before word and middle, ready cities only, 10 rows', () async {
    final store = PlaceIndexStore(
      box: MemoryOutingBox(),
      fetch: (_) async => _ok([
        ['Upper Naina', 1, ''],
        ['Sunaina point', 1, ''],
        ['Naina Peak', 1, ''],
        ['Naina Closed', 9, ''],
        for (var i = 0; i < 20; i++) ['Zed Naina $i', 1, ''],
      ]),
    );
    await store.load();
    expect(store.match('n', (_) => true), isEmpty);
    final hits = store.match('NAINA', (k) => k == 1);
    expect(hits, hasLength(PlaceIndexStore.matchMax));
    expect(hits.first.name, 'Naina Peak');
    expect(hits.any((p) => p.cityKey == 9), isFalse);
    expect(hits.any((p) => p.name == 'Sunaina point'), isFalse, reason: 'a middle match comes after the word matches');
  });

  test('art by category; the pin where none fits', () {
    expect(PlaceSearchLogic.artOf('lake'), ListingArt.canoe);
    expect(PlaceSearchLogic.artOf('Temple'), ListingArt.hinduTemple);
    expect(PlaceSearchLogic.artOf('attraction'), ListingArt.roundPushpin);
  });
}
