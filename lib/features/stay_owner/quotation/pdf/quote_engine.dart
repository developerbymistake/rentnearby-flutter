import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../data/quote_models.dart';
import '../model/quote_doc.dart';
import '../model/quote_file_name.dart';
import 'quote_log.dart';

enum QuoteEngineFailure { tooLong, renderFailed, storageDenied, noSpace, unsupported, busy }

class QuoteEngineException implements Exception {
  const QuoteEngineException(this.failure, [this.detail, this.diagnostic, this.superseded = false]);

  final QuoteEngineFailure failure;
  final String? detail;
  final String? diagnostic;
  final bool superseded;

  static const int maxCode = 64;

  String get code {
    final raw = (diagnostic ?? detail ?? failure.name).replaceAll(RegExp(r'\s+'), ' ').trim();
    if (raw.isEmpty) return failure.name;
    return raw.length > maxCode ? raw.substring(0, maxCode) : raw;
  }

  static QuoteEngineException from(Object error, String step) => error is QuoteEngineException
      ? error
      : QuoteEngineException(QuoteEngineFailure.renderFailed, '$error', '$step/${error.runtimeType}');

  static QuoteEngineFailure parse(String? code) => switch (code) {
        'TooLong' => QuoteEngineFailure.tooLong,
        'StorageDenied' => QuoteEngineFailure.storageDenied,
        'NoSpace' => QuoteEngineFailure.noSpace,
        'Unsupported' => QuoteEngineFailure.unsupported,
        'Busy' || 'Superseded' => QuoteEngineFailure.busy,
        _ => QuoteEngineFailure.renderFailed,
      };

  @override
  String toString() => 'QuoteEngineException(${failure.name}, $code)';
}

class QuoteLayout {
  const QuoteLayout({required this.ok, required this.pages, required this.fit, this.reason});

  final bool ok;
  final int pages;
  final int fit;
  final String? reason;

  bool get tooLong => !ok && reason == 'TooLong';

  factory QuoteLayout.fromMap(Map<Object?, Object?> m) => QuoteLayout(
        ok: m['ok'] == true,
        pages: (m['pages'] as num?)?.toInt() ?? 0,
        fit: (m['fit'] as num?)?.toInt() ?? 0,
        reason: m['reason'] as String?,
      );
}

class QuotePreviewPage {
  const QuotePreviewPage({required this.width, required this.height, required this.rgba});

  final int width;
  final int height;
  final Uint8List rgba;
}

class QuotePreview {
  const QuotePreview({required this.pages, required this.fit, this.tooLong = false});

  final List<QuotePreviewPage> pages;
  final int fit;
  final bool tooLong;
}

class QuoteFile {
  const QuoteFile({required this.uri, required this.displayName, required this.pages, required this.engine, required this.bytes});

  final String uri;
  final String displayName;
  final int pages;
  final String engine;
  final int bytes;
}

enum QuoteOpenResult { opened, missing, noApp }

abstract class QuoteEngineApi {
  Future<String> storageDir();
  Future<void> putImage({required String userId, required QuoteImageKind kind, required int version, required Uint8List bytes});
  Future<void> clearUser(String userId);
  Future<void> warmUp(String template);
  Future<QuoteLayout> layout(String template, QuoteDoc doc);
  Future<QuotePreview> preview(String template, QuoteDoc doc, {required int widthPx, required bool watermark});
  Future<QuoteFile> render(String template, QuoteDoc doc, {required String fileName, String? replaceUri});
  Future<QuoteOpenResult> open(String uri);
  Future<void> delete(String uri);
  Future<void> dispose();
}

class QuoteEngine implements QuoteEngineApi {
  QuoteEngine({MethodChannel? channel}) : _channel = channel ?? const MethodChannel(channelName);

  static const String channelName = 'bakhli/quote_pdf';
  static const int maxJsonBytes = 256 * 1024;
  static const int maxImageBytes = 200 * 1024;

  // Above the native hard cap per job (52 s), so Kotlin normally answers first.
  static const Duration jobTimeout = Duration(seconds: 60);
  static const Duration callTimeout = Duration(seconds: 10);

  static QuoteEngineApi instance = QuoteEngine();

  final MethodChannel _channel;
  int _jobSeq = 0;

  static QuoteEngineException _logged(QuoteEngineException e) {
    if (!e.superseded) QuoteLog.warn('${e.failure.name} ${e.code} ${e.detail ?? ''}');
    return e;
  }

  static QuoteEngineException _bad(String code, [String? detail]) => _logged(QuoteEngineException(QuoteEngineFailure.renderFailed, detail ?? code, code));

  Future<T?> _call<T>(String method, [Map<String, Object?>? args, Duration? limit = callTimeout]) async {
    if (defaultTargetPlatform != TargetPlatform.android || kIsWeb) {
      throw QuoteEngineException(QuoteEngineFailure.unsupported, null, '$method/not-android');
    }
    try {
      final call = _channel.invokeMethod<T>(method, args);
      return await (limit == null ? call : call.timeout(limit));
    } on PlatformException catch (e) {
      final details = e.details;
      throw _logged(QuoteEngineException(
        QuoteEngineException.parse(e.code),
        e.message,
        details is String && details.isNotEmpty ? details : '$method/${e.message ?? e.code}',
        e.code == 'Superseded',
      ));
    } on MissingPluginException {
      throw _logged(QuoteEngineException(QuoteEngineFailure.unsupported, null, '$method/no-plugin'));
    } on TimeoutException {
      throw _bad('$method/timeout', 'timeout');
    } catch (e) {
      throw _bad('$method/${e.runtimeType}', '$e');
    }
  }

  // A job that never answers ends as renderFailed and is cancelled natively, so it can never publish a file later.
  Future<T?> _job<T>(String method, Map<String, Object?> args) async {
    final id = ++_jobSeq;
    try {
      return await _call<T>(method, {...args, 'job': id}, null).timeout(jobTimeout);
    } on TimeoutException {
      unawaited(_cancel(id));
      throw _logged(QuoteEngineException(QuoteEngineFailure.renderFailed, 'timeout', '$method/timeout'));
    }
  }

  Future<void> _cancel(int id) async {
    try {
      await _channel.invokeMethod<void>('cancel', {'job': id});
    } catch (_) {}
  }

  static T _read<T>(String method, T Function() parse) {
    try {
      return parse();
    } on QuoteEngineException {
      rethrow;
    } catch (e) {
      throw _bad('$method/bad-reply', '$e');
    }
  }

  static String encode(QuoteDoc doc) {
    final json = jsonEncode(doc.toJson());
    if (utf8.encode(json).length > maxJsonBytes) throw const QuoteEngineException(QuoteEngineFailure.tooLong);
    return json;
  }

  static bool isJpeg(Uint8List b) => b.length >= 3 && b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF;

  @override
  Future<String> storageDir() async {
    final m = await _call<Map<Object?, Object?>>('storageDir');
    return _read('storageDir', () {
      final path = m?['path'] as String?;
      if (path == null || path.isEmpty) throw _bad('storageDir/empty');
      return path;
    });
  }

  @override
  Future<void> putImage({required String userId, required QuoteImageKind kind, required int version, required Uint8List bytes}) async {
    if (!isJpeg(bytes) || bytes.length > maxImageBytes) throw _bad('putImage/image', 'image');
    await _call<void>('putImage', {'userId': userId, 'kind': kind.wire, 'version': version, 'bytes': bytes});
  }

  @override
  Future<void> clearUser(String userId) => _call<void>('clearUser', {'userId': userId});

  @override
  Future<void> warmUp(String template) => _job<void>('warmUp', {'template': template});

  @override
  Future<QuoteLayout> layout(String template, QuoteDoc doc) async {
    final m = await _job<Map<Object?, Object?>>('layout', {'template': template, 'json': encode(doc)});
    if (m == null) throw _bad('layout/empty');
    return _read('layout', () => QuoteLayout.fromMap(m));
  }

  @override
  Future<QuotePreview> preview(String template, QuoteDoc doc, {required int widthPx, required bool watermark}) async {
    final m = await _job<Map<Object?, Object?>>('preview', {'template': template, 'json': encode(doc), 'widthPx': widthPx, 'watermark': watermark});
    return _read('preview', () {
      final pages = [
        for (final p in ((m?['pages'] as List?) ?? const []).cast<Map<Object?, Object?>>())
          QuotePreviewPage(width: (p['width'] as num).toInt(), height: (p['height'] as num).toInt(), rgba: p['rgba'] as Uint8List),
      ];
      if (pages.isEmpty) throw _bad('preview/empty');
      return QuotePreview(fit: (m?['fit'] as num?)?.toInt() ?? 0, tooLong: m?['tooLong'] == true, pages: pages);
    });
  }

  @override
  Future<QuoteFile> render(String template, QuoteDoc doc, {required String fileName, String? replaceUri}) async {
    final safe = fileName.toLowerCase().endsWith('.pdf') ? fileName : '$fileName.pdf';
    final m = await _job<Map<Object?, Object?>>('render', {'template': template, 'json': encode(doc), 'fileName': safe, 'replaceUri': ?replaceUri});
    if (m == null) throw _bad('render/empty');
    return _read('render', () {
      final uri = m['uri'] as String? ?? '';
      if (uri.isEmpty) throw _bad('render/no-uri');
      return QuoteFile(
        uri: uri,
        displayName: m['displayName'] as String? ?? safe,
        pages: (m['pages'] as num?)?.toInt() ?? 0,
        engine: m['engine'] as String? ?? '',
        bytes: (m['bytes'] as num?)?.toInt() ?? 0,
      );
    });
  }

  @override
  Future<QuoteOpenResult> open(String uri) async {
    final m = await _call<Map<Object?, Object?>>('open', {'uri': uri});
    if (m?['missing'] == true) return QuoteOpenResult.missing;
    if (m?['noApp'] == true) return QuoteOpenResult.noApp;
    return QuoteOpenResult.opened;
  }

  @override
  Future<void> delete(String uri) async {
    try {
      await _call<void>('delete', {'uri': uri});
    } on QuoteEngineException {
      return;
    }
  }

  @override
  Future<void> dispose() async {
    try {
      await _call<void>('dispose');
    } on QuoteEngineException {
      return;
    }
  }

  static String fileNameFor(String display, String guest) => QuoteFileName.of(display, guest);
}
