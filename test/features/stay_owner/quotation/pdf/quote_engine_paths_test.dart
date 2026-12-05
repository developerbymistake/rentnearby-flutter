import 'dart:async';
import 'dart:io';

import 'package:bakhli/features/stay_owner/quotation/controllers/quote_download_controller.dart';
import 'package:bakhli/features/stay_owner/quotation/controllers/quote_form_controller.dart';
import 'package:bakhli/features/stay_owner/quotation/data/quote_models.dart';
import 'package:bakhli/features/stay_owner/quotation/model/quote_source.dart';
import 'package:bakhli/features/stay_owner/quotation/pdf/quote_engine.dart';
import 'package:bakhli/features/stay_owner/quotation/pdf/quote_log.dart';
import 'package:bakhli/features/stay_owner/quotation/pdf/quote_page_image.dart';
import 'package:bakhli/features/stay_owner/quotation/pdf/quote_preview_runner.dart';
import 'package:bakhli/features/stay_owner/strings/stay_quote_strings.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../doc/quote_fakes.dart';

const _channel = MethodChannel('test/quote_pdf_paths');
const _kotlin = 'android/app/src/main/kotlin/com/rentnearby/rentnearby/QuotePdfChannel.kt';
const _printer = 'android/app/src/main/kotlin/android/print/QuotePdfPrinter.kt';

final _now = DateTime.utc(2026, 11, 27, 10);

QuoteFormController _form() =>
    QuoteFormController(initial: sampleDraft(), store: memoryStore(timers: TimerLog()), business: sampleBusiness(), ownerId: 'user-1', now: () => _now);

// Preview answers are completed by hand, so ordering is under the test's control.
class _SlowEngine extends FakeEngine {
  final pending = <Completer<QuotePreview>>[];
  final templates = <String>[];

  @override
  Future<QuotePreview> preview(template, doc, {required int widthPx, required bool watermark}) {
    templates.add(template);
    final c = Completer<QuotePreview>();
    pending.add(c);
    return c.future;
  }
}

class _ScriptEngine extends FakeEngine {
  _ScriptEngine(this.script);
  final List<Object> script;
  int previews = 0;

  @override
  Future<QuotePreview> preview(template, doc, {required int widthPx, required bool watermark}) async {
    previews++;
    final next = script.length > 1 ? script.removeAt(0) : script.first;
    if (next is QuotePreview) return next;
    throw next;
  }
}

class _ReserveThrows extends FakeSource {
  _ReserveThrows() : super(business0: sampleBusiness(), usage0: const QuoteUsage(used: 0, limit: 2, canUpgrade: true));

  @override
  Future<QuoteReserveOutcome> reserve(String documentId, kind, String fingerprint) async => throw StateError('boom');
}

QuotePreview _onePage({bool tooLong = false}) => QuotePreview(pages: [FakeEngine.tinyPage()], fit: 0, tooLong: tooLong);

QuotePreviewRunner _runner(QuoteEngineApi engine) => QuotePreviewRunner(engine, decode: (_) async => const [], busyWait: Duration.zero);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final logged = <String>[];
  final original = QuoteLog.sink;

  setUp(() {
    logged.clear();
    QuoteLog.sink = logged.add;
  });
  tearDown(() {
    QuoteLog.sink = original;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_channel, null);
    Get.reset();
  });

  void answer(Future<Object?>? Function(MethodCall call) handler) =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_channel, handler);

  QuoteEngine engine() => QuoteEngine(channel: _channel);

  Matcher failsWith(String code, [QuoteEngineFailure failure = QuoteEngineFailure.renderFailed]) =>
      throwsA(isA<QuoteEngineException>().having((e) => e.code, 'code', code).having((e) => e.failure, 'failure', failure));

  group('every exit is a coded, logged engine error', () {
    test('the native short code is kept and logged', () async {
      answer((_) async => throw PlatformException(code: 'RenderFailed', message: 'js-timeout', details: 'preview/fill/js-timeout/A29/W120'));
      await expectLater(engine().preview('classic', _form().doc(), widthPx: 720, watermark: true), failsWith('preview/fill/js-timeout/A29/W120'));
      expect(logged.single, contains('preview/fill/js-timeout/A29/W120'));
    });

    test('without native details the code is built from the call and the reason', () async {
      answer((_) async => throw PlatformException(code: 'RenderFailed', message: 'watchdog'));
      await expectLater(engine().layout('classic', _form().doc()), failsWith('layout/watchdog'));
    });

    test('a wrong reply type or shape is renderFailed, never a raw TypeError', () async {
      answer((_) async => 'nonsense');
      await expectLater(engine().layout('classic', _form().doc()), throwsA(isA<QuoteEngineException>().having((e) => e.code, 'code', startsWith('layout/'))));
      answer((_) async => {'pages': 'x'});
      await expectLater(engine().preview('classic', _form().doc(), widthPx: 720, watermark: true), failsWith('preview/bad-reply'));
    });

    test('an empty answer is not a success', () async {
      answer((_) async => null);
      final doc = _form().doc();
      await expectLater(engine().layout('classic', doc), failsWith('layout/empty'));
      await expectLater(engine().preview('classic', doc, widthPx: 720, watermark: true), failsWith('preview/empty'));
      await expectLater(engine().render('classic', doc, fileName: 'a.pdf'), failsWith('render/empty'));
      await expectLater(engine().storageDir(), failsWith('storageDir/empty'));
    });

    test('a render without a file uri is not a success', () async {
      answer((_) async => {'uri': '', 'pages': 1});
      await expectLater(engine().render('classic', _form().doc(), fileName: 'a.pdf'), failsWith('render/no-uri'));
    });

    testWidgets('a storage call that never answers ends, so the form cannot load for ever', (tester) async {
      answer((_) => Completer<Object?>().future);
      Object? error;
      unawaited(engine().storageDir().then((_) {}, onError: (Object e) {
        error = e;
      }));
      await tester.pump(QuoteEngine.callTimeout + const Duration(seconds: 1));
      expect((error! as QuoteEngineException).code, 'storageDir/timeout');
    });

    test('a long or multi line detail becomes one short code', () {
      final code = QuoteEngineException(QuoteEngineFailure.renderFailed, 'a\nb ${'x' * 200}').code;
      expect(code.length, QuoteEngineException.maxCode);
      expect(code.contains('\n'), isFalse);
      expect(const QuoteEngineException(QuoteEngineFailure.renderFailed).code, 'renderFailed');
    });

    test('a superseded job is flagged, not logged', () async {
      answer((_) async => throw PlatformException(code: 'Superseded', message: 'superseded'));
      await expectLater(
        engine().preview('classic', _form().doc(), widthPx: 720, watermark: true),
        throwsA(isA<QuoteEngineException>().having((e) => e.superseded, 'superseded', isTrue)),
      );
      expect(logged, isEmpty);
    });

    test('render sends replaceUri only when there is an old copy; preview reports clipped pages', () async {
      final sent = <Map<Object?, Object?>>[];
      answer((call) async {
        if (call.method == 'preview') {
          return {
            'pages': [
              {'width': 2, 'height': 3, 'rgba': Uint8List(24)},
            ],
            'fit': 2,
            'tooLong': true,
          };
        }
        sent.add(call.arguments as Map<Object?, Object?>);
        return {'uri': 'content://x/1', 'pages': 1};
      });
      final doc = _form().doc();
      await engine().render('classic', doc, fileName: 'a.pdf');
      await engine().render('classic', doc, fileName: 'a.pdf', replaceUri: 'content://x/0');
      expect(sent[0].containsKey('replaceUri'), isFalse);
      expect(sent[1]['replaceUri'], 'content://x/0');
      expect((await engine().preview('classic', doc, widthPx: 720, watermark: false)).tooLong, isTrue);
    });
  });

  group('page images', () {
    testWidgets('a good page decodes and a short buffer fails instead of never answering', (tester) async {
      await tester.runAsync(() async {
        final image = await QuotePageImage.decode(FakeEngine.tinyPage());
        expect((image.width, image.height), (2, 3));
        image.dispose();
        await expectLater(
          QuotePageImage.decodeAll(QuotePreview(fit: 0, pages: [FakeEngine.tinyPage(), QuotePreviewPage(width: 2, height: 3, rgba: Uint8List(5))])),
          failsWith('decode/size'),
        );
      });
    });
  });

  group('preview runner', () {
    final doc = _form().doc();

    Future<QuotePreviewOutcome> run(QuotePreviewRunner r, [String template = 'classic']) => r.run(template, () => doc, widthPx: 720, watermark: true);

    test('one failure is retried and the retry really renders again', () async {
      final e = _ScriptEngine([const QuoteEngineException(QuoteEngineFailure.renderFailed, 'x'), _onePage(tooLong: true)]);
      final out = await run(_runner(e));
      expect(e.previews, 2);
      expect((out as QuotePreviewReady).tooLong, isTrue);
    });

    test('two failures end with the code; a later Try again succeeds', () async {
      final e = _ScriptEngine([
        const QuoteEngineException(QuoteEngineFailure.renderFailed, 'x', 'preview/a'),
        const QuoteEngineException(QuoteEngineFailure.renderFailed, 'x', 'preview/b'),
        _onePage(),
      ]);
      final runner = _runner(e);
      final out = await run(runner);
      expect((out as QuotePreviewFailed).code, 'preview/b');
      expect(await run(runner), isA<QuotePreviewReady>());
      expect(e.previews, 3);
    });

    test('any other error, from the engine, the document or the decoder, is a failure with a code', () async {
      final fromEngine = await run(_runner(_ScriptEngine([StateError('boom')])));
      expect((fromEngine as QuotePreviewFailed).code, 'preview/StateError');
      final fromDoc = await _runner(_ScriptEngine([_onePage()])).run('classic', () => throw const FormatException('bad'), widthPx: 720, watermark: true);
      expect((fromDoc as QuotePreviewFailed).code, 'preview/FormatException');
      final fromDecode = await run(QuotePreviewRunner(_ScriptEngine([_onePage()]), decode: (_) async => throw ArgumentError('x')));
      expect((fromDecode as QuotePreviewFailed).code, 'preview/ArgumentError');
      final empty = await run(_runner(_ScriptEngine([const QuotePreview(pages: [], fit: 0)])));
      expect((empty as QuotePreviewFailed).code, 'preview/empty');
    });

    test('unsupported is not retried', () async {
      final e = _ScriptEngine([const QuoteEngineException(QuoteEngineFailure.unsupported)]);
      expect((await run(_runner(e)) as QuotePreviewFailed).failure, QuoteEngineFailure.unsupported);
      expect(e.previews, 1);
    });

    test('Busy and superseded are waited out, not shown', () async {
      final e = _ScriptEngine([
        const QuoteEngineException(QuoteEngineFailure.busy),
        const QuoteEngineException(QuoteEngineFailure.busy, 'superseded', null, true),
        _onePage(),
      ]);
      expect(await run(_runner(e)), isA<QuotePreviewReady>());
      expect(e.previews, 3);
    });

    test('latest wins: the older template never overwrites the newer one, even when it fails', () async {
      final e = _SlowEngine();
      final runner = _runner(e);
      final first = run(runner, 'classic');
      final second = run(runner, 'band');
      final third = run(runner, 'modern');
      e.pending[2].complete(_onePage());
      e.pending[0].complete(_onePage());
      e.pending[1].completeError(const QuoteEngineException(QuoteEngineFailure.renderFailed));
      expect(await third, isA<QuotePreviewReady>());
      expect(await first, isA<QuotePreviewStale>());
      expect(await second, isA<QuotePreviewStale>());
      expect(e.templates, ['classic', 'band', 'modern']);
    });

    test('cancel makes the running one stale', () async {
      final e = _SlowEngine();
      final runner = _runner(e);
      final first = run(runner);
      runner.cancel();
      e.pending.single.complete(_onePage());
      expect(await first, isA<QuotePreviewStale>());
    });
  });

  group('download', () {
    QuoteDownloadController make(FakeEngine engine, {FakeSource? source, QuoteFormController? form}) => QuoteDownloadController(
          form: form ?? _form(),
          source: source ?? FakeSource(business0: sampleBusiness(), usage0: const QuoteUsage(used: 0, limit: 2, canUpgrade: true)),
          engine: engine,
          offline: () async => false,
          askStorage: () async => true,
          now: () => _now,
        );

    test('the second download replaces the first file', () async {
      final e = FakeEngine();
      final dl = make(e);
      final first = await dl.download() as QuoteDownloadSaved;
      await dl.download();
      expect(e.replaced, [null, first.file.uri]);
    });

    test('a failed render shows the same sentence plus the code, and the next tap works', () async {
      final e = FakeEngine()..renderFailures.addAll([QuoteEngineFailure.renderFailed, QuoteEngineFailure.renderFailed]);
      final dl = make(e);
      final r = await dl.download() as QuoteDownloadMessage;
      expect(r.message, StayQuoteStrings.renderFailed);
      expect(r.code, 'renderFailed');
      expect(r.text, '${StayQuoteStrings.renderFailed}\nError code: renderFailed');
      expect(await dl.download(), isA<QuoteDownloadSaved>());
    });

    test('an error before the number is reserved is a coded message, not a thrown error', () async {
      final dl = make(FakeEngine(), source: _ReserveThrows());
      final r = await dl.download() as QuoteDownloadMessage;
      expect(r.code, 'download/StateError');
      expect(dl.busy.value, isFalse);
      expect(logged.single, contains('boom'));
    });

    test('a layout that is not ok carries its reason', () async {
      final e = FakeEngine()..layoutResult = const QuoteLayout(ok: false, pages: 0, fit: 0, reason: 'RenderFailed');
      expect((await make(e).download() as QuoteDownloadMessage).code, 'layout/RenderFailed');
    });

    test('a storage failure keeps its sentence and shows its code', () async {
      final e = FakeEngine()..renderFailures.add(QuoteEngineFailure.noSpace);
      final r = await make(e).download() as QuoteDownloadMessage;
      expect(r.message, StayQuoteStrings.noSpace);
      expect(r.code, 'noSpace');
    });

    test('a cause the owner can fix himself shows no code', () async {
      final e = FakeEngine()..layoutResult = const QuoteLayout(ok: false, pages: 2, fit: 2, reason: 'TooLong');
      final r = await make(e).download() as QuoteDownloadMessage;
      expect(r.text, StayQuoteStrings.tooLong);
      expect(r.code, isNull);
    });
  });

  group('native and template contracts (the WebView itself runs only on a phone)', () {
    final kt = File(_kotlin).readAsStringSync();

    test('a failed or hung WebView is dropped and the page errors are heard', () {
      expect(kt, contains('if (dirty || fail?.code == "RenderFailed") destroyWebView()'));
      expect(kt, contains('if (request.isForMainFrame) pageFailed(v, "page error'));
      expect(kt, contains('if (request.isForMainFrame) pageFailed(v, "page http'));
      expect(kt, contains(r'if (!l.ok && l.reason != "TooLong") job.done(null, jsFail(l))'));
    });

    test('latest preview wins natively and every failure carries a short code and reaches logcat', () {
      expect(kt, contains('dropOlderPreviews()'));
      expect(kt, contains('it.refuse(Fail("Superseded", "superseded"))'));
      expect(kt, contains('result.error(fail.code, fail.message, code)'));
      expect(kt, contains('"log" ->'));
    });

    test('a hung print goes to the image PDF and a blank page is a failure', () {
      expect(kt, contains('main.postDelayed(timer, PRINT_TIMEOUT_MS)'));
      expect(kt, contains('!hung && !retried && l.fit < 2'));
      expect(kt, contains(r'if (drawnBlank(page)) return "blank page ${i + 1}"'));
      expect(kt, contains(r'Log.w(TAG, "blank check skipped'));
      expect(kt, contains('!hasInk(b)'));
      expect(File(_printer).readAsStringSync(), contains('catch (t: Throwable)'));
    });

    test('the earlier PDF is removed only after the new one is complete and the job is alive', () {
      final stage = kt.substring(kt.indexOf('private fun stage('), kt.indexOf('private fun register('));
      expect(stage.indexOf('IS_PENDING, 0'), lessThan(stage.indexOf('removeUri(replace)')));
      expect(stage.indexOf('removeUri(replace)'), greaterThan(stage.indexOf('commit = {')));
      final commit = kt.substring(kt.indexOf('private fun commitRender('));
      expect(commit.indexOf('if (!job.alive)'), lessThan(commit.indexOf('staged.commit()')));
      expect(RegExp(r'removeUri\(replace\)').allMatches(kt).length, 2);
    });

    test('the page width never changes, so the page scale cannot depend on earlier jobs', () {
      expect(kt, isNot(contains('LayoutParams(w,')));
      final widths = RegExp(r'LayoutParams\((\w+), PAGE_H').allMatches(kt).map((m) => m.group(1)).toSet();
      expect(widths, {'PAGE_W'});
      expect(kt, contains('c.scale(widthPx.toFloat() / PAGE_W'));
      expect(kt, contains('bc.scale(scale, scale)'));
    });

    test('every image PDF page keeps its own pixels until the file is written', () {
      final raster = kt.substring(kt.indexOf('private fun printE2('), kt.indexOf('private fun closeQuietly('));
      expect(raster, isNot(contains('drawBitmap(b,')));
      expect(raster, contains('b.copy(Bitmap.Config.ARGB_8888, false)'));
    });

    test('the Dart limit stays above the native hard cap', () {
      final cap = int.parse(RegExp(r'HARD_CAP_MS = ([\d_]+)L').firstMatch(kt)!.group(1)!.replaceAll('_', ''));
      expect(QuoteEngine.jobTimeout.inMilliseconds, greaterThan(cap));
    });

    test('the template script reports what went wrong', () {
      final js = File('assets/quote_templates/quote.js').readAsStringSync();
      expect(js, contains('console.error(detail)'));
      for (final step in ['decode', 'fill', 'layout']) {
        expect(js, contains("fail(id, '$step', e)"));
      }
      expect(kt, contains('state.optString("detail")'));
    });
  });
}
