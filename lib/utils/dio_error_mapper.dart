import 'package:dio/dio.dart';

import '../config/error_messages.dart';
import '../features/buddy/shared/buddy_json.dart';
import '../features/buddy/shared/buddy_result.dart';

/// Shared DioException-to-user-message translation, previously hand-copied as
/// `_errorMessage`/`_dioMessage` across controllers. Callers pass which
/// status codes (beyond the always-shown 400) are safe to show verbatim for their endpoint —
/// this varies per feature (e.g. chat's block/report flow treats 403 as clear,
/// user-facing messages).
class DioErrorMapper {
  const DioErrorMapper._();

  /// True for a genuine connectivity failure (timeout, dropped connection,
  /// DNS/socket-level issue reported as connectionError) — as opposed to a
  /// clean HTTP response the server chose to send (4xx/5xx). Callers that
  /// want to retry-on-transient-failure (e.g. payment verify)
  /// should gate on this, not on "any exception at all" — retrying a clean
  /// rejection (bad signature, etc.) wastes calls without helping. Does NOT
  /// include sendTimeout in the original 3-type check this was extracted
  /// from — added here since a slow upload during checkout is the same kind
  /// of transient failure as the others.
  static bool isNetworkError(dynamic e) {
    if (e is! DioException) return false;
    return e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.sendTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.connectionError;
  }

  /// The request never reached the server, so sending it again cannot do the work twice.
  static bool isUnsent(dynamic e) =>
      e is DioException &&
      (e.type == DioExceptionType.connectionError || e.type == DioExceptionType.connectionTimeout);

  /// The backend's machine-readable `error.type` (e.g. `PlanLimitReached`,
  /// `ALREADY_PROCESSED`, `TabInactive`) — null if absent or the
  /// response isn't in the expected `ApiResponse` envelope shape.
  static String? errorType(dynamic e) {
    if (e is! DioException) return null;
    final responseData = e.response?.data;
    if (responseData is Map<String, dynamic>) {
      final error = responseData['error'];
      if (error is Map<String, dynamic>) return BuddyJson.strOrNull(error['type']);
    }
    return null;
  }

  /// The `data` object an error envelope carries (e.g. `count` of a RemoveMembersFirst refusal); empty when absent.
  static Map<String, dynamic> errorData(dynamic e) {
    if (e is! DioException) return const {};
    final responseData = e.response?.data;
    if (responseData is Map<String, dynamic>) {
      final data = responseData['data'];
      if (data is Map<String, dynamic>) return data;
    }
    return const {};
  }

  static String? serverMessage(dynamic e) {
    if (e is! DioException) return null;
    final responseData = e.response?.data;
    if (responseData is Map<String, dynamic>) {
      final error = responseData['error'];
      if (error is Map<String, dynamic>) return BuddyJson.strOrNull(error['message']);
    }
    return null;
  }

  static const Set<String> _passThroughTypes = {'TooManySpotsPerDay', 'TooManySpotsForDays'};

  static String toMessage(
    dynamic e,
    String fallback, {
    Set<int> showRawMessageForStatusCodes = const {400},
  }) {
    if (e is DioException) {
      final status = e.response?.statusCode;
      if (status == 401 && e.requestOptions.extra['skipAuth'] != true) return '';
      if (BuddyResult.isSlow(e)) return ErrorMessages.slow;
      if (isNetworkError(e)) {
        return 'No internet connection. Please check your network.';
      }
      if (e.response != null && ErrorMessages.isLimit(e)) return ErrorMessages.messageFor(e)!;
      String? message;
      final responseData = e.response?.data;
      if (responseData is Map<String, dynamic>) {
        message = BuddyJson.strOrNull(BuddyJson.map(responseData['error'])['message']) ??
            BuddyJson.strOrNull(responseData['message']);
      } else if (responseData is String) {
        final t = responseData.trim();
        if (t.isNotEmpty && t.length <= 160 && !t.startsWith('<') && !t.startsWith('{')) message = t;
      }
      final type = errorType(e);
      final typed = type != null;
      if (message != null && _passThroughTypes.contains(type)) return message;
      if (status != null && showRawMessageForStatusCodes.contains(status) && message != null) {
        return message;
      }
      if (typed && message != null && (status == 403 || status == 409 || status == 429)) return message;
      if (status == 503 && typed && type != BuddyResult.genericServerErrorType && message != null) {
        return type == 'PhotoBusy' ? ErrorMessages.photoBusy : message;
      }
      if (status == 502 || status == 503 || status == 504) return 'Server is busy. Please try again in a moment.';
      if (status != null && status >= 500) return ErrorMessages.serverLine(message);
      if (message != null) return message;
    }
    return fallback;
  }
}
