import 'dart:async';

import 'package:bakhli/design/design.dart';
import 'package:bakhli/models/place_result_model.dart';
import 'package:bakhli/services/place_search_session.dart';
import 'package:bakhli/widgets/location_search_sheet.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../support/real_phone.dart';

PlaceResult place(String name) => PlaceResult(name: name, subtitle: 'Town · Uttarakhand', latLng: const LatLng(30.1, 78.3));

class _Calls {
  final queries = <String>[];
  final tokens = <CancelToken>[];
  final answers = <Completer<List<PlaceResult>>>[];

  Future<List<PlaceResult>> call(String q, CancelToken token) {
    queries.add(q);
    tokens.add(token);
    final c = Completer<List<PlaceResult>>();
    answers.add(c);
    return c.future;
  }
}

class _Run {
  bool done = false;
  Object? result = 'unset';
}

Future<_Run> _open(WidgetTester t, PlaceSearchCall search) async {
  late BuildContext ctx;
  await pumpPhone(
    t,
    Scaffold(body: Builder(builder: (c) {
      ctx = c;
      return const SizedBox.expand();
    })),
    size: const Size(360, 800),
    devicePixelRatio: 1.5,
  );
  final run = _Run();
  LocationSearchSheet.show(ctx, search: search).then((r) {
    run.result = r;
    run.done = true;
  });
  await t.pump();
  await t.pump(const Duration(milliseconds: 700));
  await settlePhone(t);
  return run;
}

Future<void> _type(WidgetTester t, String text) async {
  await t.enterText(find.byType(TextField), text);
  await t.pump();
}

Future<void> _afterDebounce(WidgetTester t) async {
  await t.pump(LocationSearchSheet.debounce + const Duration(milliseconds: 10));
}

Future<void> _settle(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 700));
}

void main() {
  testWidgets('a slow older answer never replaces the newer one, and the older call is cancelled', (t) async {
    final calls = _Calls();
    await _open(t, calls.call);
    await _type(t, 'Rish');
    await _afterDebounce(t);
    await _type(t, 'Rishikesh');
    await _afterDebounce(t);
    expect(calls.queries, ['Rish', 'Rishikesh']);
    expect(calls.tokens.first.isCancelled, isTrue);

    calls.answers[1].complete([place('Rishikesh')]);
    await _settle(t);
    calls.answers[0].complete([place('Rishikund')]);
    await _settle(t);

    expect(find.text('Rishikesh'), findsWidgets);
    expect(find.text('Rishikund'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('one letter makes no call and says to type at least 2 letters', (t) async {
    final calls = _Calls();
    await _open(t, calls.call);
    await _type(t, 'R');
    await t.pump(const Duration(seconds: 2));
    expect(calls.queries, isEmpty);
    expect(find.text(PlaceSearchStrings.tooShort), findsOneWidget);
  });

  testWidgets('typing shows loading at once, before the debounce fires', (t) async {
    final calls = _Calls();
    await _open(t, calls.call);
    await _type(t, 'Ri');
    expect(calls.queries, isEmpty);
    expect(find.byType(SkeletonListRow), findsWidgets);
    await _afterDebounce(t);
    calls.answers.single.complete(const []);
    await _settle(t);
  });

  testWidgets('empty answer shows the no results line, not an error', (t) async {
    await _open(t, (q, _) async => const []);
    await _type(t, 'zzqx');
    await _afterDebounce(t);
    await _settle(t);
    expect(find.text(PlaceSearchStrings.empty('zzqx')), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('offline has its own message and Retry runs the search again', (t) async {
    var n = 0;
    await _open(t, (q, _) async {
      n++;
      if (n == 1) throw DioException(requestOptions: RequestOptions(), type: DioExceptionType.connectionError);
      return [place('Mussoorie')];
    });
    await _type(t, 'Mussoorie');
    await _afterDebounce(t);
    await _settle(t);
    expect(find.text(PlaceSearchStrings.offline), findsOneWidget);
    await t.tap(find.text('Retry'));
    await _settle(t);
    expect(n, 2);
    expect(find.text('Mussoorie'), findsWidgets);
  });

  testWidgets('a timeout is retried once by itself, then shows the timeout message', (t) async {
    var n = 0;
    await _open(t, (q, _) async {
      n++;
      throw DioException(requestOptions: RequestOptions(), type: DioExceptionType.receiveTimeout);
    });
    await _type(t, 'Kasol');
    await _afterDebounce(t);
    await _settle(t);
    expect(n, 2);
    expect(find.text(PlaceSearchStrings.timeout), findsOneWidget);
  });

  testWidgets('a server error has its own message', (t) async {
    await _open(t, (q, _) async => throw DioException(requestOptions: RequestOptions(), type: DioExceptionType.badResponse));
    await _type(t, 'Kasol');
    await _afterDebounce(t);
    await _settle(t);
    expect(find.text(PlaceSearchStrings.server), findsOneWidget);
  });

  testWidgets('tapping a result returns it', (t) async {
    final run = await _open(t, (q, _) async => [place('Haridwar Railway Station')]);
    await _type(t, 'Haridwar railway station');
    await _afterDebounce(t);
    await _settle(t);
    await t.tap(find.text('Haridwar Railway Station'));
    await _settle(t);
    await settlePhone(t);
    expect(run.done, isTrue);
    expect((run.result as PlaceResult).name, 'Haridwar Railway Station');
  });
}
