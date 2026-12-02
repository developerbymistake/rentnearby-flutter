import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:dio/dio.dart';

const String samplesDir = 'test/contract_samples/outings';

Map<String, dynamic> sample(String name) => jsonDecode(File('$samplesDir/$name').readAsStringSync()) as Map<String, dynamic>;

Map<String, dynamic> envelope(Object? data) => {'success': true, 'data': data};

DioException refusal(String path, int status, String type, [Object? data]) => DioException(
      requestOptions: RequestOptions(path: path),
      type: DioExceptionType.badResponse,
      response: Response<dynamic>(
        requestOptions: RequestOptions(path: path),
        statusCode: status,
        data: {
          'success': false,
          'message': type,
          'error': {'type': type, 'message': type},
          'data': data,
        },
      ),
    );

class RecordedCall {
  RecordedCall(this.method, this.path, {this.params, this.body, this.ifNoneMatch, this.headers});

  final String method;
  final String path;
  final Map<String, dynamic>? params;
  final Map<String, dynamic>? body;
  final String? ifNoneMatch;
  final Map<String, String>? headers;
}

/// Answers by method + path; a handler may return an [OutingWire], a body map, or throw a DioException.
class FakeOutingTransport implements OutingTransport {
  final List<RecordedCall> calls = [];
  final Map<String, FutureOr<Object?> Function(RecordedCall c)> handlers = {};
  Completer<void>? gate;

  void when(String method, String path, FutureOr<Object?> Function(RecordedCall c) answer) => handlers['$method $path'] = answer;

  Future<Object?> _answer(RecordedCall c) async {
    calls.add(c);
    final g = gate;
    if (g != null) await g.future;
    final h = handlers['${c.method} ${c.path}'];
    if (h == null) throw refusal(c.path, 404, 'TripNotFound');
    return h(c);
  }

  @override
  Future<OutingWire> get(String path, {Map<String, dynamic>? params, String? ifNoneMatch}) async {
    final r = await _answer(RecordedCall('GET', path, params: params, ifNoneMatch: ifNoneMatch));
    if (r is OutingWire) return r;
    return OutingWire(status: 200, body: r as Map<String, dynamic>);
  }

  @override
  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body, {Map<String, String>? headers}) async =>
      (await _answer(RecordedCall('POST', path, body: body, headers: headers))) as Map<String, dynamic>;

  @override
  Future<Map<String, dynamic>> put(String path, Map<String, dynamic> body) async =>
      (await _answer(RecordedCall('PUT', path, body: body))) as Map<String, dynamic>;

  @override
  Future<Map<String, dynamic>> delete(String path) async => (await _answer(RecordedCall('DELETE', path))) as Map<String, dynamic>;
}
