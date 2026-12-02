import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bakhli/features/buddy/buddies/data/buddies_api.dart';
import 'package:bakhli/features/buddy/buddy_live.dart';
import 'package:bakhli/services/api_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.status);
  final int status;
  final paths = <String>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    paths.add(options.path);
    final body = status < 300 ? {'data': null} : {'error': {'type': 'Refused', 'message': 'x'}};
    return ResponseBody.fromString(jsonEncode(body), status, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  setUp(() {
    Get.testMode = true;
    ApiService.init();
  });

  tearDown(Get.reset);

  _Adapter respond(int status) {
    final a = _Adapter(status);
    ApiService.dio.httpClientAdapter = a;
    return a;
  }

  test('C2-2: block, unblock and report with block bump BuddyLive.blocks once each', () async {
    const api = BuddiesApi();
    respond(200);
    final start = BuddyLive.blocks.value;
    await api.block('u1');
    expect(BuddyLive.blocks.value, start + 1);
    await api.unblock('u1');
    expect(BuddyLive.blocks.value, start + 2);
    await api.report('u1', reasonId: 'r1', alsoBlock: true, context: 'Profile');
    expect(BuddyLive.blocks.value, start + 3);
    await api.report('u1', reasonId: 'r1', alsoBlock: false, context: 'Profile');
    expect(BuddyLive.blocks.value, start + 3);
  });

  test('C2-2: a refused block or unblock leaves BuddyLive.blocks alone', () async {
    const api = BuddiesApi();
    respond(400);
    final start = BuddyLive.blocks.value;
    await api.block('u1');
    await api.unblock('u1');
    expect(BuddyLive.blocks.value, start);
  });

  test('C2-2, C2-12: no code calls the deleted /buddies/summary or /trips/invite-options routes', () {
    const deleted = ['/buddies/summary', '/trips/invite-options'];
    final hits = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final src = f.readAsStringSync();
      for (final r in deleted) {
        if (src.contains(r)) hits.add('${f.path} $r');
      }
    }
    expect(hits, isEmpty);
  });
}
