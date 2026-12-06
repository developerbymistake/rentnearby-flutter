import 'dart:async';

import 'package:dio/dio.dart';

import '../services/api_service.dart';
import 'dio_error_mapper.dart';

typedef QuickGetter = Future<Map<String, dynamic>> Function(String path, {Map<String, dynamic>? params, CancelToken? cancelToken});

/// A foreground list read: [timeout] per try and at most one quick retry on a network failure.
Future<Map<String, dynamic>> quickGet(
  String path, {
  Map<String, dynamic>? params,
  Duration timeout = const Duration(seconds: 8),
  Duration retryGap = const Duration(milliseconds: 600),
  QuickGetter? getter,
}) async {
  final get = getter ?? ApiService.get;
  Future<Map<String, dynamic>> once() async {
    final token = CancelToken();
    final timer = Timer(timeout, () => token.cancel('timeout'));
    try {
      return await get(path, params: params, cancelToken: token);
    } on DioException catch (e) {
      if (CancelToken.isCancel(e) && e.error == 'timeout') {
        throw DioException(requestOptions: e.requestOptions, type: DioExceptionType.receiveTimeout);
      }
      rethrow;
    } finally {
      timer.cancel();
    }
  }

  try {
    return await once();
  } catch (e) {
    if (!DioErrorMapper.isNetworkError(e)) rethrow;
    await Future<void>.delayed(retryGap);
    return once();
  }
}
