import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

/// The image cache of every test: no store, so no 10 s cleanup timer; every photo fails like an offline phone.
class OfflineTestCacheManager implements BaseCacheManager {
  OfflineTestCacheManager._();

  static final OfflineTestCacheManager instance = OfflineTestCacheManager._();

  static void install() => CachedNetworkImageProvider.defaultCacheManager = instance;

  static HttpExceptionWithStatus _offline(String url) => HttpExceptionWithStatus(400, 'No photo host in tests', uri: Uri.tryParse(url));

  @override
  getSingleFile(url, {String? key, Map<String, String>? headers}) async => throw _offline(url);

  @override
  getFile(url, {String? key, Map<String, String>? headers}) => Stream.error(_offline(url));

  @override
  getFileStream(url, {key, headers, withProgress = false}) => Stream.error(_offline(url));

  @override
  downloadFile(url, {key, authHeaders, force = false}) async => throw _offline(url);

  @override
  getFileFromCache(key, {ignoreMemCache = false}) async => null;

  @override
  getFileFromMemory(key) async => null;

  @override
  putFile(url, fileBytes, {key, eTag, maxAge = const Duration(days: 30), fileExtension = 'file'}) async => throw _offline(url);

  @override
  putFileStream(url, source, {key, eTag, maxAge = const Duration(days: 30), fileExtension = 'file'}) async => throw _offline(url);

  @override
  removeFile(key) async {}

  @override
  emptyCache() async {}

  @override
  dispose() async {}
}
