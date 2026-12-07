import 'dart:convert';
import 'dart:typed_data';

import 'package:bakhli/models/place_result_model.dart';
import 'package:bakhli/services/photon_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

class _Adapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  final answers = <String, List<Map<String, dynamic>>>{};

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests.add(options);
    final q = options.queryParameters['q'] as String;
    return ResponseBody.fromString(jsonEncode({'type': 'FeatureCollection', 'features': answers[q] ?? const []}), 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

Map<String, dynamic> feature(String name, double lat, double lon, {String value = 'village', String state = 'Uttarakhand', String? county}) => {
      'type': 'Feature',
      'geometry': {
        'type': 'Point',
        'coordinates': [lon, lat],
      },
      'properties': {'name': name, 'osm_key': 'place', 'osm_value': value, 'state': state, 'county': ?county},
    };

PlaceResult row(String name, double lat, double lon) => PlaceResult(name: name, subtitle: '', latLng: LatLng(lat, lon));

const dehradun = LatLng(30.3165, 78.0322);

void main() {
  late _Adapter adapter;

  setUp(() {
    adapter = _Adapter();
    PhotonService.dio = Dio(BaseOptions(baseUrl: 'https://photon.test'))..httpClientAdapter = adapter;
  });

  group('PhotonQuery.params', () {
    test('no include whitelist: every osm_tag is an exclude, and bus stands, airports, roads, villages, hotels stay searchable', () {
      final p = PhotonQuery.params('ISBT Dehradun', bias: dehradun);
      final tags = p['osm_tag'] as List<String>;
      expect(tags, isNotEmpty);
      expect(tags.every((t) => t.startsWith('!')), isTrue);
      for (final kept in ['amenity:bus_station', 'aeroway:aerodrome', 'highway:primary', 'place:hamlet', 'place:locality', 'tourism:hotel']) {
        expect(tags, isNot(contains('!$kept')));
      }
      expect(tags, containsAll(['!place:state', '!highway:footway', '!highway:bus_stop']));
    });

    test('bias sends lat, lon, zoom and bias scale; language and country are fixed; limit is sensible', () {
      final p = PhotonQuery.params('  Rajpur Road ', bias: dehradun);
      expect(p['q'], 'Rajpur Road');
      expect(p['lat'], 30.3165);
      expect(p['lon'], closeTo(78.0322, 1e-6), reason: 'LatLng wraps the longitude (x + 180) % 360 - 180: one ulp');
      expect(p['zoom'], PhotonQuery.biasZoom);
      expect(p['location_bias_scale'], PhotonQuery.biasScale);
      expect(p['lang'], 'en');
      expect(p['countrycode'], 'IN');
      expect(p['limit'], PhotonQuery.defaultLimit);
    });

    test('default bbox is the North India region; a box can be passed or switched off; no bias sends no lat/lon', () {
      expect(PhotonQuery.params('x')['bbox'], '72.5000,27.5000,81.5000,37.1000');
      expect(PhotonQuery.params('x', box: null).containsKey('bbox'), isFalse);
      final none = PhotonQuery.params('x');
      expect(none.containsKey('lat'), isFalse);
      expect(none.containsKey('zoom'), isFalse);
    });

    test('PhotonBox.around covers the radius on both axes', () {
      final b = PhotonBox.around(dehradun, 30);
      expect(b.maxLat - b.minLat, closeTo(60 / 111.32, 1e-6));
      expect(b.minLon, lessThan(dehradun.longitude));
      expect(b.maxLon - b.minLon, greaterThan(b.maxLat - b.minLat));
      expect(b.param.split(','), hasLength(4));
    });

    test('relaxed drops generic words only when something is left', () {
      expect(PhotonQuery.relaxed('Kainchi Dham'), 'Kainchi');
      expect(PhotonQuery.relaxed('Hanuman Mandir Rishikesh'), 'Hanuman Rishikesh');
      expect(PhotonQuery.relaxed('Kainchi'), isNull);
      expect(PhotonQuery.relaxed('Dham Mandir'), isNull);
      expect(PhotonQuery.relaxed('Jolly Grant Airport'), isNull);
    });

    test('weak = no row carries the first query word', () {
      expect(PhotonQuery.weak([row('Kainthgaon', 30.5, 78.0)], 'Kainchi Dham'), isTrue);
      expect(PhotonQuery.weak([row('Kainchi', 29.4, 79.5)], 'Kainchi'), isFalse);
      expect(PhotonQuery.weak(const [], 'x'), isTrue);
    });

    test('clean drops empty names and the same name at the same spot', () {
      final out = PhotonQuery.clean([
        row('', 30, 78),
        row('Rishikesh', 30.1077, 78.2876),
        row('Rishikesh', 30.1078, 78.2877),
        row('Rishikesh', 30.1357, 78.1963),
      ]);
      expect(out, hasLength(2));
    });
  });

  group('PhotonService.search (fake Dio)', () {
    test('sends the built params to /api, repeated osm_tag, parses [lon, lat]', () async {
      adapter.answers['ISBT Dehradun'] = [feature('ISBT Dehradun', 30.2879, 77.9980, value: 'bus_station', county: 'Dehradun')];
      final r = await PhotonService.search('ISBT Dehradun', bias: dehradun);
      expect(adapter.requests, hasLength(1));
      final req = adapter.requests.single;
      expect(req.path, '/api');
      expect(req.queryParameters['bbox'], PhotonQuery.region.param);
      expect(req.queryParameters['osm_tag'], PhotonQuery.excludeTags);
      expect(req.uri.query, contains('osm_tag=%21place%3Astate&osm_tag='));
      expect(r.single.latLng.latitude, 30.2879);
      expect(r.single.latLng.longitude, closeTo(77.9980, 1e-6), reason: 'LatLng wraps the longitude: one ulp');
      expect(r.single.subtitle, contains('Dehradun'));
    });

    test('Kainchi Dham: look-alikes only, so one relaxed call; the religious place ranks first', () async {
      adapter.answers['Kainchi Dham'] = [feature('Kainthgaon', 30.59, 78.03, value: 'hamlet')];
      adapter.answers['Kainchi'] = [
        feature('kainchhu', 30.47, 78.37, value: 'hamlet'),
        feature('Kainchi', 29.4312, 79.5053),
        feature('Kainchi Asshram Baba Neeb Karoli', 29.4219, 79.5125, value: 'religious'),
      ];
      final r = await PhotonService.search('Kainchi Dham', bias: dehradun);
      expect(adapter.requests.map((e) => e.queryParameters['q']), ['Kainchi Dham', 'Kainchi']);
      expect(r.map((e) => e.name).take(2), ['Kainchi Asshram Baba Neeb Karoli', 'Kainchi']);
    });

    test('a religious word in the query puts the religious place of that name first', () async {
      adapter.answers['Neem Karoli Ashram'] = [
        feature('Neem Karoli Vihar', 29.2049, 79.4842, value: 'residential'),
        feature('St. Neem Karoli Baba Public High School', 29.0707, 79.5404, value: 'school'),
        feature('Kainchi Asshram Baba Neeb Karoli', 29.4219, 79.5125, value: 'religious'),
        feature('Surya Ganga Needam Ashram', 29.45, 79.6, value: 'place_of_worship'),
      ];
      final r = await PhotonService.search('Neem Karoli Ashram', bias: dehradun);
      expect(r.first.name, 'Kainchi Asshram Baba Neeb Karoli');
      expect(r, hasLength(4));
    });

    test('the religious place carrying more of the asked words comes first; without a religious word nothing moves', () async {
      adapter.answers['Naina Devi Temple'] = [
        feature('Devi Temple', 30.32, 78.04, value: 'place_of_worship'),
        feature('Naina Devi Temple', 30.33, 78.05, value: 'place_of_worship'),
      ];
      expect((await PhotonService.search('Naina Devi Temple', bias: dehradun)).first.name, 'Naina Devi Temple');
      adapter.answers['Mall Road'] = [
        feature('Mall Road', 30.32, 78.04, value: 'primary'),
        feature('Mall Road Gurudwara', 30.33, 78.05, value: 'place_of_worship'),
      ];
      expect((await PhotonService.search('Mall Road', bias: dehradun)).first.name, 'Mall Road');
    });

    test('coarseBias sends the bias rounded to 0.1 degree and still ranks by the exact point', () async {
      adapter.answers['Clock Tower'] = [
        feature('Clock Tower', 31.10, 77.17, value: 'attraction'),
        feature('Clock Tower', 30.3166, 78.0323, value: 'attraction'),
      ];
      final r = await PhotonService.search('Clock Tower', bias: dehradun, box: null, coarseBias: true);
      final q = adapter.requests.single.queryParameters;
      expect(q['lat'], 30.3);
      expect(q['lon'], 78.0);
      expect(r.first.latLng.latitude, 30.3166, reason: 'distance ranking keeps the exact point');
      await PhotonService.search('Clock Tower', bias: dehradun, box: null);
      expect(adapter.requests.last.queryParameters['lat'], dehradun.latitude, reason: 'other callers send the exact bias');
    });

    test('a good first answer makes no second call', () async {
      adapter.answers['Rajpur Road'] = [feature('Rajpur Road', 30.3245, 78.0421, value: 'primary')];
      await PhotonService.search('Rajpur Road', bias: dehradun);
      expect(adapter.requests, hasLength(1));
    });

    test('equal names: the nearer one first, then place type', () async {
      adapter.answers['Rampur'] = [
        feature('Rampur', 28.8, 79.0, value: 'city', state: 'Uttar Pradesh'),
        feature('Rampur', 30.35, 78.05, value: 'village'),
      ];
      final r = await PhotonService.search('Rampur', bias: dehradun);
      expect(r.first.state, 'Uttarakhand');
    });

    test('blank query makes no call', () async {
      expect(await PhotonService.search('   '), isEmpty);
      expect(adapter.requests, isEmpty);
    });
  });
}
