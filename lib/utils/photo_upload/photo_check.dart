import 'package:dio/dio.dart' show DioException;

import '../dio_error_mapper.dart';

/// The server checks every profile, stay and taxi photo while the upload request waits.
abstract final class PhotoCheck {
  static const String rejectedType = 'PhotoRejected';
  static const String unavailableType = 'PhotoCheckUnavailable';

  static const String rejected = 'Please choose another photo';
  static const String unavailable = 'Could not check the photo. Please try again.';

  // Server limits per photo: PhotoService.DecodeWait 20 s, PhotoSafety queue 5 s + check 8 s, Cloudinary client 100 s; 7 s margin.
  static const Duration onePhotoTimeout = Duration(seconds: 140);

  /// The server does the photos of a set one after another.
  static Duration photoSetTimeout(int photos) => onePhotoTimeout * (photos < 1 ? 1 : photos);

  static bool isRejected(Object e) =>
      e is DioException && e.response?.statusCode == 422 && DioErrorMapper.errorType(e) == rejectedType;

  /// The form names (`new1`...) the server refused; empty when it names none.
  static List<String> refusedNames(Object e) {
    final names = DioErrorMapper.errorData(e)['photos'];
    return names is List ? names.whereType<String>().toList() : const [];
  }
}
