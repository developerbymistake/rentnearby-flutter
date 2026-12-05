import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart' show ResponseType;
import 'package:flutter/foundation.dart';

import '../../../services/api_service.dart';
import '../../../utils/city_search_rank.dart';
import '../../../utils/search_fold.dart';
import '../../outings/data/outing_cache.dart';
import '../../outings/data/outing_paths.dart';

/// One place (spot) name of the index; [folded] is made once, for matching on the phone.
class PlaceName {
  PlaceName({required this.name, required this.cityKey, this.category = '', this.spotId}) : folded = SearchFold.fold(name);

  final String name;
  final int cityKey;
  final String category;
  final String? spotId;
  final String folded;
}

class PlaceIndexAnswer {
  const PlaceIndexAnswer({required this.status, this.bytes = const [], this.etag});

  final int status;
  final List<int> bytes;
  final String? etag;
}

/// `GET /trips/places/index` with `If-None-Match`. Throws on a refusal or no network.
typedef PlaceIndexFetch = Future<PlaceIndexAnswer> Function(String? etag);

enum PlaceIndexState { idle, loading, ready, failed }

typedef PlaceIndexBody = ({String text, List<PlaceName> places});

/// `{version, spots: [[name, cityKey, category, spotId?]]}`, bare or inside the `data` envelope, plain or still gzipped.
/// Null = not an index.
PlaceIndexBody? decodePlaceIndex(List<int> bytes) {
  try {
    final raw = bytes.length > 1 && bytes[0] == 0x1f && bytes[1] == 0x8b ? gzip.decode(bytes) : bytes;
    final text = utf8.decode(raw);
    var json = jsonDecode(text);
    if (json is Map && json['data'] is Map) json = json['data'];
    final rows = json is Map ? json['spots'] : null;
    if (rows is! List) return null;
    final places = <PlaceName>[];
    for (final row in rows) {
      if (row is! List || row.length < 2) continue;
      final name = row[0];
      final key = row[1];
      if (name is! String || name.trim().isEmpty || key is! num || key <= 0) continue;
      final category = row.length > 2 && row[2] is String ? row[2] as String : '';
      final spotId = row.length > 3 && row[3] is String && (row[3] as String).isNotEmpty ? row[3] as String : null;
      places.add(PlaceName(name: name.trim(), cityKey: key.toInt(), category: category, spotId: spotId));
    }
    return (text: text, places: places);
  } catch (_) {
    return null;
  }
}

/// The place name index: the disk copy first, revalidated at most every [revalidateAfter], matched on the phone. Nothing is
/// requested while typing.
class PlaceIndexStore extends ChangeNotifier {
  PlaceIndexStore({PlaceIndexFetch? fetch, OutingBox? box, DateTime Function()? clock})
      : _fetch = fetch ?? _api,
        _box = box ?? GetStorageOutingBox(boxName),
        _clock = clock ?? DateTime.now;

  static PlaceIndexStore instance = PlaceIndexStore();

  static const String boxName = 'place_index_v1';
  static const Duration revalidateAfter = Duration(minutes: 10);
  static const int matchMin = 2;
  static const int matchMax = 10;

  // From this size on, decoding leaves the UI isolate.
  static const int _isolateFrom = 100000;
  static const String _textKey = 'body';
  static const String _etagKey = 'etag';

  final PlaceIndexFetch _fetch;
  final OutingBox _box;
  final DateTime Function() _clock;

  List<PlaceName>? _places;
  String? _etag;
  DateTime? _checkedAt;
  bool _diskRead = false;
  Future<void>? _flight;
  PlaceIndexState _state = PlaceIndexState.idle;

  PlaceIndexState get state => _state;
  List<PlaceName> get places => _places ?? const [];

  static Future<PlaceIndexAnswer> _api(String? etag) async {
    final res = await ApiService.getRaw(OutingPaths.placesIndex, headers: etag == null ? null : {'If-None-Match': etag}, responseType: ResponseType.bytes);
    final data = res.data;
    return PlaceIndexAnswer(status: res.statusCode ?? 200, bytes: data is List<int> ? data : const [], etag: res.headers.value('etag'));
  }

  Future<void> load({bool force = false}) => _flight ??= _load(force).whenComplete(() => _flight = null);

  Future<void> _load(bool force) async {
    await _readDisk();
    final checked = _checkedAt;
    if (!force && checked != null && _clock().difference(checked) < revalidateAfter) return;
    if (_places == null) _set(PlaceIndexState.loading);
    try {
      final answer = await _fetch(_places == null ? null : _etag);
      if (answer.status != 304) {
        final body = await _decode(answer.bytes);
        if (body == null) throw const FormatException('place index');
        _places = body.places;
        _etag = answer.etag;
        await _save(body.text);
      }
      _checkedAt = _clock();
    } catch (_) {
      // The disk copy stays; the next opening asks again.
    }
    _set(_places == null ? PlaceIndexState.failed : PlaceIndexState.ready);
  }

  Future<PlaceIndexBody?> _decode(List<int> bytes) async => bytes.length < _isolateFrom ? decodePlaceIndex(bytes) : await compute(decodePlaceIndex, bytes);

  Future<void> _readDisk() async {
    if (_diskRead) return;
    _diskRead = true;
    try {
      await _box.init();
      final text = _box.read(_textKey);
      if (text is! String) return;
      final body = await _decode(utf8.encode(text));
      if (body == null) return;
      _places = body.places;
      final etag = _box.read(_etagKey);
      _etag = etag is String ? etag : null;
      _set(PlaceIndexState.ready);
    } catch (_) {}
  }

  Future<void> _save(String text) async {
    try {
      await _box.write(_textKey, text);
      await _box.write(_etagKey, _etag);
    } catch (_) {}
  }

  void _set(PlaceIndexState next) {
    _state = next;
    notifyListeners();
  }

  /// At most [matchMax] places of the cities [ready] allows: the name starts with the text, then a word of it, then contains it.
  List<PlaceName> match(String query, bool Function(int cityKey) ready) {
    final q = SearchFold.fold(query);
    if (q.length < matchMin) return const [];
    final tiers = List.generate(CitySearchRank.contains + 1, (_) => <PlaceName>[]);
    for (final p in places) {
      final tier = CitySearchRank.tier(p.folded, q);
      if (tier == CitySearchRank.none || tier >= tiers.length) continue;
      if (tiers[tier].length < matchMax && ready(p.cityKey)) tiers[tier].add(p);
    }
    return [for (final t in tiers) ...t].take(matchMax).toList();
  }
}
