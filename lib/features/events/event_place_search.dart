import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'package:dio/dio.dart' show CancelToken, DioException, DioExceptionType;
import 'package:maplibre_gl/maplibre_gl.dart' show LatLng;

import '../../models/place_result_model.dart';
import '../../services/photon_service.dart';
import '../../utils/search_fold.dart';
import '../outings/create/outing_draft.dart';
import '../outings/models/outing_models.dart';
import '../trip/data/trip_repository.dart';

/// One row of E2: a city spot (local) or a searched place (Photon).
class EventPlaceCandidate {
  const EventPlaceCandidate({required this.name, this.detail = '', this.spotId, required this.latitude, required this.longitude, this.imageUrl});

  final String name;
  final String detail;
  final String? spotId;
  final double latitude;
  final double longitude;
  final String? imageUrl;

  String get id => spotId ?? '${latitude.toStringAsFixed(5)},${longitude.toStringAsFixed(5)}';

  EventPlaceDraft toDraft() => EventPlaceDraft(name: name, detail: detail, spotId: spotId, latitude: latitude, longitude: longitude, imageUrl: imageUrl);
}

class PlaceSearchResult {
  const PlaceSearchResult({this.local = const [], this.remote = const [], this.down = false, this.paused = false, this.outsideOnly = false, this.stale = false});

  final List<EventPlaceCandidate> local;
  final List<EventPlaceCandidate> remote;

  /// Photon failed or the breaker is open: local rows stay and one line says search is not working.
  final bool down;

  /// [down] because the breaker is open after repeated failures: search comes back by itself in a minute.
  final bool paused;

  /// Photon found places, but all of them are outside this city.
  final bool outsideOnly;

  /// A newer search started; the caller drops this answer.
  final bool stale;

  List<EventPlaceCandidate> get all => [...local, ...remote];
}

typedef SpotLoader = Future<List<EventPlaceCandidate>> Function(int cityKey);

typedef SpotPage = ({List<EventPlaceCandidate> items, String? nextCursor, String version});
typedef SpotPageLoader = Future<SpotPage> Function(int cityKey, String? cursor);

class _CitySpots {
  final List<EventPlaceCandidate> items = [];
  final Set<String> ids = {};
  final List<void Function(List<EventPlaceCandidate>)> listeners = [];
  String? cursor;
  String? version;
  bool done = false;
  bool restarted = false;
  Future<List<EventPlaceCandidate>>? flight;

  void clear() {
    items.clear();
    ids.clear();
    cursor = null;
    version = null;
  }
}
typedef PhotonCall = Future<List<EventPlaceCandidate>> Function(String query, GeoPoint bias);

/// E2 search budget (RC-3): local city spots first; Photon only with fewer than [localEnough] local rows and a query of
/// [minRemoteChars]+ characters, [timeout] per call, an LRU of [lruSize] queries per city, and a breaker that opens for
/// [breakerOpen] after [breakerFailures] failures in a row. A newer query makes an older answer stale.
class EventPlaceSearch {
  EventPlaceSearch({SpotLoader? spots, SpotPageLoader? pages, PhotonCall? photon, DateTime Function()? clock})
      : _pages = pages ?? (spots == null ? _defaultPage : _whole(spots)),
        _photon = photon ?? _defaultPhoton,
        _clock = clock ?? DateTime.now;

  static const int localEnough = 5;
  static const int minRemoteChars = 2;
  static const Duration timeout = Duration(seconds: 4);
  static const Duration debounce = Duration(milliseconds: 400);
  static const int lruSize = 50;
  static const int breakerFailures = 3;
  static const Duration breakerOpen = Duration(seconds: 60);

  // Server re-checks with PlaceOutsideCity; this only drops far rows before they are shown.
  static const double cityRadiusKm = 30;

  final SpotPageLoader _pages;
  final PhotonCall _photon;
  final DateTime Function() _clock;
  final Map<int, _CitySpots> _spotCache = {};
  final LinkedHashMap<String, List<EventPlaceCandidate>> _lru = LinkedHashMap();
  int _failures = 0;
  DateTime? _openUntil;
  int _gen = 0;
  int calls = 0;

  bool get breakerOpenNow => _openUntil != null && _clock().isBefore(_openUntil!);

  static SpotPageLoader _whole(SpotLoader load) => (cityKey, cursor) async => (items: await load(cityKey), nextCursor: null, version: '');

  static Future<SpotPage> _defaultPage(int cityKey, String? cursor) async {
    final page = await const TripRepository().spots(cityKey, cursor: cursor);
    return (
      items: [
        for (final s in page.items)
          EventPlaceCandidate(
            name: s.title,
            detail: [if (s.category.isNotEmpty) s.category, if (page.cityName.isNotEmpty) page.cityName].join(', '),
            spotId: s.id,
            latitude: s.latitude,
            longitude: s.longitude,
            imageUrl: s.photos.isEmpty ? null : s.photos.first,
          ),
      ],
      nextCursor: page.hasMore ? page.nextCursor : null,
      version: page.version,
    );
  }

  static CancelToken? _photonCall;

  // A newer query cancels the older HTTP call itself, not only its answer.
  static Future<List<EventPlaceCandidate>> _defaultPhoton(String q, GeoPoint bias) async {
    _photonCall?.cancel();
    final call = CancelToken();
    _photonCall = call;
    final List<PlaceResult> rows;
    try {
      final centre = LatLng(bias.latitude, bias.longitude);
      rows = await PhotonService.search(q, bias: centre, box: PhotonBox.around(centre, cityRadiusKm), cancelToken: call, receiveTimeout: timeout);
    } finally {
      if (identical(_photonCall, call)) _photonCall = null;
    }
    return [
      for (final r in rows)
        EventPlaceCandidate(name: r.name, detail: r.subtitle, latitude: r.latLng.latitude, longitude: r.latLng.longitude),
    ];
  }

  Future<List<EventPlaceCandidate>> spots(int cityKey, {void Function(List<EventPlaceCandidate>)? onPart}) {
    final city = _spotCache.putIfAbsent(cityKey, _CitySpots.new);
    if (city.done) return Future.value(List.of(city.items));
    if (onPart != null) {
      city.listeners.add(onPart);
      if (city.items.isNotEmpty) onPart(List.of(city.items));
    }
    return city.flight ??= _walk(cityKey, city).whenComplete(() {
      city.flight = null;
      city.listeners.clear();
    });
  }

  Future<List<EventPlaceCandidate>> _walk(int cityKey, _CitySpots city) async {
    while (true) {
      final sent = city.cursor;
      final page = await _pages(cityKey, sent);
      // The list was rebuilt between two pages: read it again from page 1, once.
      if (sent != null && page.version != city.version && !city.restarted) {
        city.restarted = true;
        city.clear();
        continue;
      }
      city.version = page.version;
      city.items.addAll([for (final c in page.items) if (city.ids.add(c.id)) c]);
      final next = page.nextCursor == sent ? null : page.nextCursor;
      city.cursor = next;
      if (next == null) {
        city.done = true;
        return List.of(city.items);
      }
      for (final listener in city.listeners) {
        listener(List.of(city.items));
      }
    }
  }

  static List<EventPlaceCandidate> filterLocal(List<EventPlaceCandidate> all, String query) {
    final q = SearchFold.fold(query);
    if (q.isEmpty) return all;
    return [for (final c in all) if (SearchFold.contains(c.name, q) || SearchFold.contains(c.detail, q)) c];
  }

  /// Local rows sorted by distance from [from] (the Nearby list).
  static List<EventPlaceCandidate> nearest(List<EventPlaceCandidate> all, GeoPoint from) {
    final out = [...all];
    out.sort((a, b) => _km(from, a.latitude, a.longitude).compareTo(_km(from, b.latitude, b.longitude)));
    return out;
  }

  static double _km(GeoPoint a, double lat, double lng) {
    const r = 6371.0;
    double rad(double d) => d * math.pi / 180;
    final dLat = rad(lat - a.latitude);
    final dLng = rad(lng - a.longitude);
    final h = math.pow(math.sin(dLat / 2), 2) + math.cos(rad(a.latitude)) * math.cos(rad(lat)) * math.pow(math.sin(dLng / 2), 2);
    return 2 * r * math.asin(math.sqrt(h.toDouble()));
  }

  void cancel() => _gen++;

  Future<PlaceSearchResult> search(String query, {required List<EventPlaceCandidate> local, required int cityKey, required GeoPoint center}) async {
    final gen = ++_gen;
    final q = query.trim();
    final hits = filterLocal(local, q);
    if (hits.length >= localEnough || q.length < minRemoteChars) return PlaceSearchResult(local: hits);
    if (breakerOpenNow) return PlaceSearchResult(local: hits, down: true, paused: true);
    final key = '$cityKey:${SearchFold.fold(q)}';
    final cached = _lru.remove(key);
    if (cached != null) {
      _lru[key] = cached;
      return PlaceSearchResult(local: hits, remote: _merge(hits, cached));
    }
    try {
      calls++;
      final rows = await _photon(q, center).timeout(timeout);
      if (gen != _gen) return const PlaceSearchResult(stale: true);
      _failures = 0;
      _openUntil = null;
      final near = [for (final r in rows) if (_km(center, r.latitude, r.longitude) <= cityRadiusKm) r];
      _lru[key] = near;
      while (_lru.length > lruSize) {
        _lru.remove(_lru.keys.first);
      }
      return PlaceSearchResult(local: hits, remote: _merge(hits, near), outsideOnly: near.isEmpty && rows.isNotEmpty);
    } catch (e) {
      if (gen != _gen || (e is DioException && e.type == DioExceptionType.cancel)) return const PlaceSearchResult(stale: true);
      _failures++;
      if (_failures >= breakerFailures) _openUntil = _clock().add(breakerOpen);
      return PlaceSearchResult(local: hits, down: true);
    }
  }

  static List<EventPlaceCandidate> _merge(List<EventPlaceCandidate> local, List<EventPlaceCandidate> remote) {
    final names = {for (final l in local) SearchFold.fold(l.name)};
    return [for (final r in remote) if (!names.contains(SearchFold.fold(r.name))) r];
  }
}
