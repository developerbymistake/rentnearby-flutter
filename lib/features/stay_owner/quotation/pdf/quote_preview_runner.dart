import 'dart:ui' as ui;

import '../model/quote_doc.dart';
import 'quote_engine.dart';
import 'quote_log.dart';
import 'quote_page_image.dart';

sealed class QuotePreviewOutcome {
  const QuotePreviewOutcome();
}

class QuotePreviewReady extends QuotePreviewOutcome {
  const QuotePreviewReady(this.images, {required this.tooLong});
  final List<ui.Image> images;
  final bool tooLong;
}

class QuotePreviewFailed extends QuotePreviewOutcome {
  const QuotePreviewFailed(this.failure, this.code);
  final QuoteEngineFailure failure;
  final String code;
}

class QuotePreviewStale extends QuotePreviewOutcome {
  const QuotePreviewStale();
}

class QuotePreviewRunner {
  QuotePreviewRunner(this.engine, {Future<List<ui.Image>> Function(QuotePreview preview)? decode, this.busyWait = const Duration(milliseconds: 500)})
      : _decode = decode ?? QuotePageImage.decodeAll;

  static const int maxBusy = 6;

  final QuoteEngineApi engine;
  final Duration busyWait;
  final Future<List<ui.Image>> Function(QuotePreview preview) _decode;
  int _latest = 0;

  void cancel() => _latest++;

  Future<QuotePreviewOutcome> run(String template, QuoteDoc Function() doc, {required int widthPx, required bool watermark}) async {
    final mine = ++_latest;
    var failures = 0;
    var busy = 0;
    while (true) {
      try {
        final preview = await engine.preview(template, doc(), widthPx: widthPx, watermark: watermark);
        if (mine != _latest) return const QuotePreviewStale();
        if (preview.pages.isEmpty) throw const QuoteEngineException(QuoteEngineFailure.renderFailed, 'empty', 'preview/empty');
        final images = await _decode(preview);
        if (mine != _latest) {
          QuotePageImage.disposeAll(images);
          return const QuotePreviewStale();
        }
        return QuotePreviewReady(images, tooLong: preview.tooLong);
      } catch (e) {
        if (mine != _latest) return const QuotePreviewStale();
        final f = QuoteEngineException.from(e, 'preview');
        if (f.failure == QuoteEngineFailure.busy && ++busy <= maxBusy) {
          await Future<void>.delayed(busyWait);
          if (mine != _latest) return const QuotePreviewStale();
          continue;
        }
        QuoteLog.warn('preview failed: ${f.failure.name} ${f.code} ${f.detail ?? ''}');
        if (f.failure == QuoteEngineFailure.renderFailed && ++failures < 2) continue;
        return QuotePreviewFailed(f.failure, f.code);
      }
    }
  }
}
