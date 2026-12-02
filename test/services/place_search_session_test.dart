import 'dart:async';

import 'package:bakhli/models/place_result_model.dart';
import 'package:bakhli/services/place_search_session.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

PlaceResult place(String name) => PlaceResult(name: name, subtitle: '', latLng: const LatLng(30, 78));

DioException dio(DioExceptionType type) => DioException(requestOptions: RequestOptions(), type: type);

void main() {
  test('classify: timeout, offline, server and cancel are told apart', () {
    expect(PlaceSearchSession.classify(dio(DioExceptionType.receiveTimeout)), PlaceSearchStatus.timeout);
    expect(PlaceSearchSession.classify(dio(DioExceptionType.connectionTimeout)), PlaceSearchStatus.timeout);
    expect(PlaceSearchSession.classify(TimeoutException('x')), PlaceSearchStatus.timeout);
    expect(PlaceSearchSession.classify(dio(DioExceptionType.connectionError)), PlaceSearchStatus.offline);
    expect(PlaceSearchSession.classify(dio(DioExceptionType.badResponse)), PlaceSearchStatus.server);
    expect(PlaceSearchSession.classify(StateError('x')), PlaceSearchStatus.server);
    expect(PlaceSearchSession.classify(dio(DioExceptionType.cancel)), PlaceSearchStatus.stale);
  });

  test('under 2 letters makes no call', () async {
    var calls = 0;
    final s = PlaceSearchSession((q, _) async {
      calls++;
      return const [];
    });
    expect((await s.run(' a ')).status, PlaceSearchStatus.tooShort);
    expect(calls, 0);
    expect((await s.run('ab')).status, PlaceSearchStatus.empty);
    expect(calls, 1);
  });

  test('a newer run cancels the older call and the older answer comes back stale', () async {
    final first = Completer<List<PlaceResult>>();
    final tokens = <CancelToken>[];
    var n = 0;
    final s = PlaceSearchSession((q, token) {
      tokens.add(token);
      return n++ == 0 ? first.future : Future.value([place('Rishikesh')]);
    });
    final a = s.run('Rish');
    final b = s.run('Rishikesh');
    expect(tokens.first.isCancelled, isTrue);
    first.complete([place('Rishikund')]);
    expect((await a).status, PlaceSearchStatus.stale);
    final out = await b;
    expect(out.status, PlaceSearchStatus.results);
    expect(out.results.single.name, 'Rishikesh');
  });

  test('a cancelled call that throws is stale, not an error', () async {
    final s = PlaceSearchSession((q, token) async {
      await token.whenCancel;
      throw dio(DioExceptionType.cancel);
    });
    final a = s.run('Kasol');
    s.cancel();
    expect((await a).status, PlaceSearchStatus.stale);
  });

  test('one automatic retry on timeout only', () async {
    var n = 0;
    final s = PlaceSearchSession((q, _) async {
      if (n++ == 0) throw dio(DioExceptionType.receiveTimeout);
      return [place('Kasol')];
    });
    final out = await s.run('Kasol');
    expect(n, 2);
    expect(out.status, PlaceSearchStatus.results);

    var m = 0;
    final off = PlaceSearchSession((q, _) async {
      m++;
      throw dio(DioExceptionType.connectionError);
    });
    expect((await off.run('Kasol')).status, PlaceSearchStatus.offline);
    expect(m, 1);
  });
}
