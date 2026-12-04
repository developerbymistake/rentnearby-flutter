import 'package:bakhli/services/pending_logout.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _Store implements PendingLogoutStore {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String v) async => value = v;
}

DioException _status(int? status) {
  final options = RequestOptions(path: PendingLogout.path);
  return DioException(
    requestOptions: options,
    response: status == null ? null : Response(requestOptions: options, statusCode: status),
  );
}

void main() {
  late _Store store;
  late List<String> sent;
  Object? failure;
  late int answered;

  PendingLogout make() => PendingLogout(
        store: store,
        send: (bearer) async {
          sent.add(bearer);
          final f = failure;
          if (f != null) throw f;
        },
        clock: () => DateTime.utc(2030),
      )..onSent = () => answered++;

  setUp(() {
    store = _Store();
    sent = [];
    failure = null;
    answered = 0;
  });

  Future<List<String>> left(PendingLogout p) async => [for (final e in await p.entries()) e['bearer'] as String];

  test('success removes the entry', () async {
    final p = make();
    await p.add('a', 'u1');
    expect(await left(p), ['a']);
    expect(sent, isEmpty);
    await p.flush();
    expect(await left(p), isEmpty);
    expect(answered, 1);
  });

  test('a 401 removes the entry', () async {
    final p = make();
    await p.add('a', 'u1');
    failure = _status(401);
    await p.flush();
    expect(await left(p), isEmpty);
  });

  test('offline and server errors keep it until a later try', () async {
    final p = make();
    await p.add('a', 'u1');
    for (final f in [_status(null), _status(500), StateError('x')]) {
      failure = f;
      await p.flush();
      expect(await left(p), ['a']);
    }
    expect(answered, 0);
    failure = null;
    await p.flush();
    expect(await left(p), isEmpty);
  });

  test('a refusal that cannot change (400, 403, 404) removes the entry', () async {
    for (final status in [400, 403, 404]) {
      final p = make();
      await p.add('a$status', 'u1');
      failure = _status(status);
      await p.flush();
      expect(await left(p), isEmpty, reason: '$status');
    }
  });

  test('a timeout or rate limit answer (408, 429, 503) keeps it', () async {
    final p = make();
    await p.add('a', 'u1');
    for (final status in [408, 429, 503]) {
      failure = _status(status);
      await p.flush();
      expect(await left(p), ['a'], reason: '$status');
    }
  });

  test('after 30 days a still failing entry is sent once more and given up', () async {
    var now = DateTime.utc(2030);
    final p = PendingLogout(
      store: store,
      send: (bearer) async {
        sent.add(bearer);
        throw _status(500);
      },
      clock: () => now,
    );
    await p.add('a', 'u1');
    now = DateTime.utc(2030, 1, 31);
    await p.flush();
    expect(await left(p), ['a']);
    // A phone clock set back never drops it.
    now = DateTime.utc(2029);
    await p.flush();
    expect(await left(p), ['a']);
    now = DateTime.utc(2030, 2, 1);
    sent.clear();
    await p.flush();
    expect(sent, ['a']);
    expect(await left(p), isEmpty);
  });

  test('a later account logging out offline keeps both, each sent with its own bearer', () async {
    final p = make();
    failure = _status(null);
    await p.add('a', 'u1');
    await p.flush();
    await p.add('b', 'u2');
    sent.clear();
    failure = null;
    await p.flush();
    expect(sent, ['a', 'b']);
    expect(await left(p), isEmpty);
  });

  test('at most five entries, oldest dropped', () async {
    final p = make();
    for (var i = 0; i < 7; i++) {
      await p.add('t$i', 'u');
    }
    expect(await left(p), ['t2', 't3', 't4', 't5', 't6']);
  });

  test('an entry added while a flush runs is sent too', () async {
    final p = make();
    await p.add('a', 'u');
    final first = p.flush();
    await p.add('b', 'u');
    await p.flush();
    await first;
    expect(sent, contains('b'));
    expect(await left(p), isEmpty);
  });
}
