import 'package:dio/dio.dart';

import '../../../utils/dio_error_mapper.dart';
import 'buddy_json.dart';

sealed class BuddyResult<T> {
  const BuddyResult();

  T? get valueOrNull => switch (this) {
        BuddyOk<T>(:final value) => value,
        _ => null,
      };

  bool get isOk => this is BuddyOk<T>;

  /// The Backend's catch-all 500 type (ApiResults.ServerErrorResponse): it names no cause, so it maps like a bare 5xx.
  static const String genericServerErrorType = 'InternalServerError';

  /// A typed 5xx (CityCatalogUnavailable, PhotoBusy...) stays a [BuddyRefused] with its type.
  static BuddyResult<T> fromError<T>(Object error) {
    if (error is! DioException) return BuddyFailed<T>(message: error.toString());
    if (isSlow(error)) return BuddyOffline<T>(slow: true);
    final response = error.response;
    if (DioErrorMapper.isNetworkError(error) || response == null) return BuddyOffline<T>();
    final status = response.statusCode ?? 0;
    final body = BuddyJson.map(response.data);
    final err = BuddyJson.map(body['error']);
    final type = BuddyJson.strOrNull(err['type']);
    final message = BuddyJson.strOrNull(err['message']);
    if (status >= 500 && (type == null || type == genericServerErrorType)) {
      return BuddyFailed<T>(message: message ?? 'Server error', statusCode: status, type: type, serverMessage: message);
    }
    final header = _header(response);
    final stated = statedWait(BuddyJson.map(body['data'])) ?? statedWait(BuddyJson.map(err['data']));
    return BuddyRefused<T>(
      type: type,
      statusCode: status,
      message: message,
      data: BuddyJson.map(body['data']),
      retryAfterSeconds: status == 429 ? (header == null || header < 1 ? 1 : header) : null,
      waitSeconds: stated ?? (header != null && header > defaultStampSeconds ? header : null),
      shortThrottle: stated == null && status == 429 && header != null && header <= defaultStampSeconds,
    );
  }

  static bool isSlow(Object error) =>
      error is DioException && (error.type == DioExceptionType.sendTimeout || error.type == DioExceptionType.receiveTimeout);

  /// The Backend stamps this Retry-After on any 429 that names no wait of its own, so it is never shown as a wait.
  static const int defaultStampSeconds = 2;

  static int? statedWait(Map<String, dynamic> data) {
    final raw = data['retryAfterSeconds'];
    final seconds = raw is num ? raw.ceil() : (raw is String ? int.tryParse(raw) : null);
    return seconds == null || seconds < 1 ? null : seconds;
  }

  static int? _header(Response<dynamic> response) => int.tryParse(response.headers.value('retry-after')?.trim() ?? '');
}

class BuddyOk<T> extends BuddyResult<T> {
  const BuddyOk(this.value);

  final T value;
}

class BuddyRefused<T> extends BuddyResult<T> {
  const BuddyRefused({
    required this.type,
    required this.statusCode,
    this.message,
    this.data = const {},
    this.retryAfterSeconds,
    int? waitSeconds,
    this.shortThrottle = false,
  }) : _waitSeconds = waitSeconds;

  final String? type;
  final int statusCode;
  final String? message;
  final Map<String, dynamic> data;

  /// Retry pacing only (1 when a 429 names nothing); copy uses [waitSeconds].
  final int? retryAfterSeconds;
  final int? _waitSeconds;
  final bool shortThrottle;

  int? get waitSeconds => _waitSeconds ?? BuddyResult.statedWait(data);

  bool get rateLimited => statusCode == 429;

  bool get signedOut => statusCode == 401;

  BuddyRefused<R> cast<R>() => BuddyRefused<R>(
        type: type,
        statusCode: statusCode,
        message: message,
        data: data,
        retryAfterSeconds: retryAfterSeconds,
        waitSeconds: _waitSeconds,
        shortThrottle: shortThrottle,
      );
}

class BuddyOffline<T> extends BuddyResult<T> {
  const BuddyOffline({this.slow = false});

  final bool slow;
}

class BuddyFailed<T> extends BuddyResult<T> {
  const BuddyFailed({required this.message, this.statusCode, this.type, this.serverMessage});

  final String message;
  final int? statusCode;
  final String? type;
  final String? serverMessage;
}
