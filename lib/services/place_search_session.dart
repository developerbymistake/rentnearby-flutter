import 'dart:async';

import 'package:dio/dio.dart';

import '../models/place_result_model.dart';

enum PlaceSearchStatus { results, empty, tooShort, offline, timeout, server, stale }

class PlaceSearchOutcome {
  const PlaceSearchOutcome(this.status, [this.results = const []]);

  final PlaceSearchStatus status;
  final List<PlaceResult> results;

  bool get isError => status == PlaceSearchStatus.offline || status == PlaceSearchStatus.timeout || status == PlaceSearchStatus.server;
}

typedef PlaceSearchCall = Future<List<PlaceResult>> Function(String query, CancelToken cancelToken);

class PlaceSearchStrings {
  PlaceSearchStrings._();

  static const String idle = 'Search area, locality or landmark';
  static const String tooShort = 'Type at least 2 letters';
  static String empty(String q) => 'No results for "$q". Try another name or a nearby town.';
  static const String offline = 'You are offline. Check your internet and try again.';
  static const String timeout = 'Search is taking too long. Please try again.';
  static const String server = 'Search is not working right now. Please try again.';

  static String? forStatus(PlaceSearchStatus s, String q) => switch (s) {
        PlaceSearchStatus.tooShort => tooShort,
        PlaceSearchStatus.empty => empty(q),
        PlaceSearchStatus.offline => offline,
        PlaceSearchStatus.timeout => timeout,
        PlaceSearchStatus.server => server,
        _ => null,
      };
}

/// One place search at a time: a newer query cancels the older HTTP call and its answer is dropped as stale.
class PlaceSearchSession {
  PlaceSearchSession(this._call);

  static const int minChars = 2;

  final PlaceSearchCall _call;
  CancelToken? _token;
  int _id = 0;

  static bool longEnough(String q) => q.trim().length >= minChars;

  static PlaceSearchStatus classify(Object e) {
    if (e is TimeoutException) return PlaceSearchStatus.timeout;
    if (e is DioException) {
      return switch (e.type) {
        DioExceptionType.cancel => PlaceSearchStatus.stale,
        DioExceptionType.connectionTimeout || DioExceptionType.receiveTimeout || DioExceptionType.sendTimeout => PlaceSearchStatus.timeout,
        DioExceptionType.connectionError => PlaceSearchStatus.offline,
        _ => PlaceSearchStatus.server,
      };
    }
    return PlaceSearchStatus.server;
  }

  void cancel() {
    _id++;
    _token?.cancel();
    _token = null;
  }

  Future<PlaceSearchOutcome> run(String query) async {
    cancel();
    final q = query.trim();
    if (!longEnough(q)) return const PlaceSearchOutcome(PlaceSearchStatus.tooShort);
    final id = _id;
    for (var attempt = 0;; attempt++) {
      final token = CancelToken();
      _token = token;
      try {
        final rows = await _call(q, token);
        if (id != _id) return const PlaceSearchOutcome(PlaceSearchStatus.stale);
        _token = null;
        return PlaceSearchOutcome(rows.isEmpty ? PlaceSearchStatus.empty : PlaceSearchStatus.results, rows);
      } catch (e) {
        if (id != _id) return const PlaceSearchOutcome(PlaceSearchStatus.stale);
        final status = classify(e);
        if (status == PlaceSearchStatus.timeout && attempt == 0) continue;
        _token = null;
        return PlaceSearchOutcome(status);
      }
    }
  }

  void dispose() => cancel();
}
