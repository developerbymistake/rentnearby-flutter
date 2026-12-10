import 'package:dio/dio.dart' show DioException;

import '../dio_error_mapper.dart';

/// The server checks every profile, stay and taxi photo while the upload request waits.
abstract final class PhotoCheck {
  static const String rejectedType = 'PhotoRejected';
  static const String unavailableType = 'PhotoCheckUnavailable';

  static const String rejected = 'Please choose another photo';
  static const String unavailable = 'Could not check the photo. Please try again.';

  // The server waits up to 5 s for a slot and 8 s for the check of EACH photo, then stores it.
  static const Duration onePhotoTimeout = Duration(seconds: 30);
  static const Duration photoSetTimeout = Duration(seconds: 60);

  static bool isRejected(Object e) =>
      e is DioException && e.response?.statusCode == 422 && DioErrorMapper.errorType(e) == rejectedType;

  /// The form names (`new1`...) the server refused; empty when it names none.
  static List<String> refusedNames(Object e) {
    final names = DioErrorMapper.errorData(e)['photos'];
    return names is List ? names.whereType<String>().toList() : const [];
  }
}
