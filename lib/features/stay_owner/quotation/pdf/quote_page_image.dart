import 'dart:async';
import 'dart:ui' as ui;

import 'quote_engine.dart';

// Raw RGBA from the channel straight into a ui.Image (no PNG encode / decode).
abstract final class QuotePageImage {
  static const Duration decodeTimeout = Duration(seconds: 10);

  static Future<ui.Image> decode(QuotePreviewPage p) async {
    if (p.width <= 0 || p.height <= 0 || p.rgba.length != p.width * p.height * 4) {
      throw QuoteEngineException(QuoteEngineFailure.renderFailed, '${p.width}x${p.height} ${p.rgba.length}', 'decode/size');
    }
    try {
      return await _decode(p).timeout(decodeTimeout);
    } catch (e) {
      throw QuoteEngineException.from(e, 'decode');
    }
  }

  static Future<ui.Image> _decode(QuotePreviewPage p) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(p.rgba);
    final descriptor = ui.ImageDescriptor.raw(buffer, width: p.width, height: p.height, pixelFormat: ui.PixelFormat.rgba8888);
    try {
      final codec = await descriptor.instantiateCodec();
      try {
        return (await codec.getNextFrame()).image;
      } finally {
        codec.dispose();
      }
    } finally {
      descriptor.dispose();
      buffer.dispose();
    }
  }

  static Future<List<ui.Image>> decodeAll(QuotePreview preview) async {
    final out = <ui.Image>[];
    try {
      for (final p in preview.pages) {
        out.add(await decode(p));
      }
    } catch (_) {
      disposeAll(out);
      rethrow;
    }
    return out;
  }

  static void disposeAll(Iterable<ui.Image> images) {
    for (final i in images) {
      i.dispose();
    }
  }
}
