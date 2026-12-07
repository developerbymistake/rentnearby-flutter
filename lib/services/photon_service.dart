import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import '../config/app_constants.dart';
import '../models/place_result_model.dart';
import '../utils/geo_distance.dart';
import '../utils/place_search_rank.dart';
import '../utils/search_fold.dart';

class PhotonBox {
  const PhotonBox(this.minLon, this.minLat, this.maxLon, this.maxLat);

  factory PhotonBox.around(LatLng c, double km) {
    final dLat = km / 111.32;
    final dLon = km / (111.32 * math.max(math.cos(c.latitude * math.pi / 180), 0.01));
    return PhotonBox(c.longitude - dLon, c.latitude - dLat, c.longitude + dLon, c.latitude + dLat);
  }

  final double minLon;
  final double minLat;
  final double maxLon;
  final double maxLat;

  String get param => [minLon, minLat, maxLon, maxLat].map((v) => v.toStringAsFixed(4)).join(',');
}

class PhotonQuery {
  PhotonQuery._();

  // North India: the launch states plus the plains a traveller starts from (Delhi, Punjab, Haryana, west UP, J&K, Ladakh).
  static const region = PhotonBox(72.5, 27.5, 81.5, 37.1);

  static const int defaultLimit = 10;
  static const int biasZoom = 12;
  static const double biasScale = 0.3;
  static const String lang = 'en';
  static const String country = 'IN';

  // Only noise is excluded; an include list would hide bus stands, airports, roads, villages and hotels.
  static const excludeTags = [
    '!place:county',
    '!place:state',
    '!place:country',
    '!place:region',
    '!place:province',
    '!place:islet',
    '!place:archipelago',
    '!place:polder',
    '!place:allotments',
    '!place:farm',
    '!place:isolated_dwelling',
    '!place:house',
    '!place:plot',
    '!highway:footway',
    '!highway:path',
    '!highway:steps',
    '!highway:bus_stop',
    '!highway:service',
    '!highway:track',
    '!highway:cycleway',
    '!highway:platform',
    '!highway:bridleway',
    '!highway:corridor',
    '!highway:crossing',
    '!highway:traffic_signals',
    '!highway:street_lamp',
    '!highway:turning_circle',
    '!highway:give_way',
    '!highway:stop',
    '!highway:elevator',
    '!amenity:toilets',
    '!amenity:atm',
    '!amenity:waste_basket',
    '!amenity:bench',
    '!amenity:drinking_water',
    '!amenity:parking_space',
    '!amenity:parking_entrance',
    '!amenity:vending_machine',
    '!amenity:post_box',
    '!amenity:waste_disposal',
    '!amenity:recycling',
    '!amenity:bicycle_parking',
    '!tourism:information',
    '!building:yes',
    '!building:house',
    '!building:residential',
    '!building:apartments',
  ];

  // Indian names often carry a word OSM leaves out ("Kainchi Dham" is mapped as "Kainchi").
  static const genericWords = {'dham', 'mandir', 'temple', 'ashram', 'math', 'ji'};

  /// The bias rounded to 0.1 degree (about 11 km), so nearby users send the same URL and the CDN cache can answer.
  static LatLng coarse(LatLng b) => LatLng((b.latitude * 10).roundToDouble() / 10, (b.longitude * 10).roundToDouble() / 10);

  static Map<String, dynamic> params(String query, {LatLng? bias, PhotonBox? box = region, int limit = defaultLimit}) {
    final p = <String, dynamic>{
      'q': query.trim(),
      'limit': limit,
      'lang': lang,
      'countrycode': country,
    };
    if (bias != null) {
      p['lat'] = bias.latitude;
      p['lon'] = bias.longitude;
      p['zoom'] = biasZoom;
      p['location_bias_scale'] = biasScale;
    }
    if (box != null) p['bbox'] = box.param;
    p['osm_tag'] = excludeTags;
    return p;
  }

  static List<String> _words(String q) => SearchFold.fold(q).split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();

  static String? relaxed(String query) {
    final words = query.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.length < 2) return null;
    final kept = [for (final w in words) if (!genericWords.contains(SearchFold.fold(w))) w];
    if (kept.isEmpty || kept.length == words.length) return null;
    return kept.join(' ');
  }

  static const _religiousWords = {'dham', 'mandir', 'temple', 'ashram', 'math'};

  // "Kainchi Dham", "Neem Karoli Ashram": a temple or ashram carrying the asked name goes first, more words first.
  static List<PlaceResult> religiousFirst(List<PlaceResult> rows, String query) {
    final words = _words(query);
    if (!words.any(_religiousWords.contains)) return rows;
    final asked = words.where((w) => !genericWords.contains(w)).toList();
    final matches = <PlaceResult, int>{};
    for (final r in rows) {
      if (r.osmValue != 'place_of_worship' && r.osmValue != 'religious') continue;
      final name = SearchFold.fold(r.name);
      final n = asked.where(name.contains).length;
      if (n > 0) matches[r] = n;
    }
    return [
      for (var n = asked.length; n > 0; n--) ...rows.where((r) => matches[r] == n),
      ...rows.where((r) => !matches.containsKey(r)),
    ];
  }

  // No row carries the first word of the query: Photon only found fuzzy look-alikes.
  static bool weak(List<PlaceResult> rows, String query) {
    final words = _words(query);
    if (words.isEmpty) return false;
    return !rows.any((r) => SearchFold.fold(r.name).contains(words.first));
  }

  static const double sameSpotKm = 0.3;

  static List<PlaceResult> clean(List<PlaceResult> rows) {
    final out = <PlaceResult>[];
    for (final r in rows) {
      if (r.name.trim().isEmpty) continue;
      final folded = SearchFold.fold(r.name);
      final dup = out.any((o) =>
          SearchFold.fold(o.name) == folded &&
          GeoDistance.km(o.latLng.latitude, o.latLng.longitude, r.latLng.latitude, r.latLng.longitude) <= sameSpotKm);
      if (!dup) out.add(r);
    }
    return out;
  }
}

/// Self-hosted Photon client: own Dio, no auth. One call per query plus one relaxed retry when the answer is only look-alikes.
class PhotonService {
  static Dio _photonDio = Dio(BaseOptions(
    baseUrl: AppConstants.photonUrl,
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 8),
    headers: {'User-Agent': 'Bakhli/1.0 (support@bakhli.in)'},
  ));

  @visibleForTesting
  static set dio(Dio d) => _photonDio = d;

  static Future<List<PlaceResult>> _fetch(String q, LatLng? bias, PhotonBox? box, int limit, CancelToken? cancelToken, Duration? receiveTimeout) async {
    final res = await _photonDio.get<Map<String, dynamic>>(
      '/api',
      queryParameters: PhotonQuery.params(q, bias: bias, box: box, limit: limit),
      cancelToken: cancelToken,
      options: receiveTimeout == null ? null : Options(receiveTimeout: receiveTimeout),
    );
    final features = (res.data?['features'] as List?) ?? const [];
    return features.cast<Map<String, dynamic>>().map(PlaceResult.fromFeature).toList();
  }

  static Future<List<PlaceResult>> search(String query,
      {LatLng? bias,
      PhotonBox? box = PhotonQuery.region,
      int limit = PhotonQuery.defaultLimit,
      String? preferState,
      bool coarseBias = false,
      CancelToken? cancelToken,
      Duration? receiveTimeout}) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return [];
    final sent = coarseBias && bias != null ? PhotonQuery.coarse(bias) : bias;

    var rows = PhotonQuery.clean(await _fetch(trimmed, sent, box, limit, cancelToken, receiveTimeout));
    var rankQuery = trimmed;
    final relaxed = PhotonQuery.relaxed(trimmed);
    if (relaxed != null && PhotonQuery.weak(rows, trimmed)) {
      final more = PhotonQuery.clean(await _fetch(relaxed, sent, box, limit, cancelToken, receiveTimeout));
      if (!PhotonQuery.weak(more, relaxed)) {
        rows = more;
        rankQuery = relaxed;
      }
    }

    final ranked = PlaceSearchRank.rank<PlaceResult>(
      rows,
      rankQuery,
      name: (r) => r.name,
      state: (r) => r.state,
      type: (r) => r.osmValue,
      preferState: preferState,
      distanceKm: bias == null ? null : (r) => GeoDistance.km(bias.latitude, bias.longitude, r.latLng.latitude, r.latLng.longitude),
    );
    return PhotonQuery.religiousFirst(ranked, trimmed);
  }
}
