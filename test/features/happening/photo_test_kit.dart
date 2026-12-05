import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
// ignore: depend_on_referenced_packages
import 'package:file/memory.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/test_image_cache.dart';

const String brightUrl = 'https://photos.test/bright.png';
const String whiteUrl = 'https://photos.test/white.png';
const String cityUrl = 'https://photos.test/city.png';

/// Serves the pictures of [_files]; every other URL fails like the offline cache of the other tests.
class _PhotoCacheManager implements BaseCacheManager {
  _PhotoCacheManager(this._bytes);

  final Map<String, Uint8List> _bytes;
  final MemoryFileSystem _fs = MemoryFileSystem();

  @override
  Stream<FileResponse> getFileStream(String url, {String? key, Map<String, String>? headers, bool withProgress = false}) {
    final bytes = _bytes[url];
    if (bytes == null) return OfflineTestCacheManager.instance.getFileStream(url);
    final file = _fs.file('/${url.hashCode}.png')..writeAsBytesSync(bytes);
    return Stream.value(FileInfo(file, FileSource.Cache, DateTime(2100), url));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<Uint8List> _png(void Function(Canvas canvas, Size size) paint) async {
  const size = Size(480, 360);
  final recorder = ui.PictureRecorder();
  paint(Canvas(recorder), size);
  final image = await recorder.endRecording().toImage(size.width.toInt(), size.height.toInt());
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

// A very bright noon lake: pale sky, sun, white clouds, snow peaks, light water.
void _brightScene(Canvas c, Size s) {
  final w = s.width, h = s.height;
  c.drawRect(Offset.zero & s, Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(0, h), const [Color(0xFF9FD8FF), Color(0xFFF4FBFF)]));
  c.drawCircle(Offset(w * 0.72, h * 0.18), h * 0.11, Paint()..color = const Color(0xFFFFF3A6));
  final cloud = Paint()..color = Colors.white;
  for (final o in [const Offset(0.18, 0.2), const Offset(0.26, 0.17), const Offset(0.34, 0.21), const Offset(0.55, 0.34), const Offset(0.62, 0.32)]) {
    c.drawCircle(Offset(w * o.dx, h * o.dy), h * 0.08, cloud);
  }
  final peaks = Path()
    ..moveTo(0, h * 0.7)
    ..lineTo(w * 0.28, h * 0.38)
    ..lineTo(w * 0.45, h * 0.62)
    ..lineTo(w * 0.7, h * 0.4)
    ..lineTo(w, h * 0.68)
    ..lineTo(w, h)
    ..lineTo(0, h)
    ..close();
  c.drawPath(peaks, Paint()..color = const Color(0xFFDDEBF2));
  c.drawRect(Rect.fromLTRB(0, h * 0.72, w, h), Paint()..color = const Color(0xFFBDEBF0));
  for (var i = 0; i < 14; i++) {
    c.drawRect(Rect.fromLTWH(w * ((i * 37) % 100) / 100, h * (0.75 + (i % 5) * 0.045), w * 0.14, 4), cloud);
  }
}

/// Makes [brightUrl], [whiteUrl] and [cityUrl] load for the running test.
Future<void> servePhotos(WidgetTester tester) async {
  final bytes = <String, Uint8List>{};
  await tester.runAsync(() async {
    bytes[brightUrl] = await _png(_brightScene);
    bytes[whiteUrl] = await _png((c, s) => c.drawRect(Offset.zero & s, Paint()..color = Colors.white));
    bytes[cityUrl] = await _png((c, s) => c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFF3E8F5A)));
  });
  PaintingBinding.instance.imageCache
    ..clear()
    ..clearLiveImages();
  CachedNetworkImageProvider.defaultCacheManager = _PhotoCacheManager(bytes);
  addTearDown(() {
    OfflineTestCacheManager.install();
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();
  });
}

/// Lets the pictures decode and the cross-fade end.
Future<void> settlePhotos(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump(const Duration(milliseconds: 300));
  }
  await tester.pump(const Duration(seconds: 2));
}
