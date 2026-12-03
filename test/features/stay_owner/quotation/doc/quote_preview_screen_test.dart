import 'dart:async';

import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/stay_owner/quotation/controllers/quote_form_controller.dart';
import 'package:bakhli/features/stay_owner/quotation/data/quote_doc_store.dart';
import 'package:bakhli/features/stay_owner/quotation/data/quote_models.dart';
import 'package:bakhli/features/stay_owner/quotation/pdf/quote_engine.dart';
import 'package:bakhli/features/stay_owner/quotation/screens/quote_preview_screen.dart';
import 'package:bakhli/features/stay_owner/strings/stay_quote_strings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:toastification/toastification.dart';

import '../../../../support/page_keyboard_probe.dart';

import 'quote_fakes.dart';

final _shownPage = find.byWidgetPredicate((w) => w is RawImage && w.fit == BoxFit.fill);

void main() {
  late FakeEngine engine;
  late FakeSource source;
  late QuoteDocStore store;
  final realOpen = QuoteFormController.openStore;

  setUp(() {
    DS.applyApproved();
    store = memoryStore(timers: TimerLog(), now: () => DateTime(2026, 11, 27));
    QuoteFormController.openStore = (_) async => store;
  });

  tearDown(() {
    QuoteFormController.openStore = realOpen;
    DS.debugReset();
    Get.reset();
  });

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pump(
    WidgetTester t, {
    QuoteUsage usage = const QuoteUsage(used: 0, limit: 2),
    bool watermark = true,
    List<QuotePreviewPage>? pages,
    List<QuoteEngineFailure> failures = const [],
  }) async {
    engine = FakeEngine()
      ..previewPages = pages ?? [FakeEngine.tinyPage()]
      ..previewFailures.addAll(failures);
    source = FakeSource(business0: sampleBusiness(usage: usage, previewWatermark: watermark), usage0: usage);
    await store.saveNow(sampleDraft());
    await t.pumpWidget(GetMaterialApp(
      home: QuotePreviewScreen(args: const {'documentId': 'doc-00000001'}, source: source, engine: engine, offline: () async => false),
    ));
    await settle(t);
  }

  testWidgets('Q11 the preview uses only QuoteEngineApi.preview: no layout, no PDF, no reserve; watermark from the hub', (t) async {
    await pump(t);
    expect(engine.calls, ['preview:true']);
    expect(source.reserves, isEmpty);
    expect(source.log.contains('reserve'), isFalse);
    expect(find.text(StayQuoteStrings.previewOnly), findsOneWidget);
  });

  testWidgets('Q11 previewWatermark false from the hub reaches the engine', (t) async {
    await pump(t, watermark: false);
    expect(engine.calls, ['preview:false']);
  });

  testWidgets('B1 limit reached: the calm sheet opens, and after it closes the hub is reloaded', (t) async {
    await pump(t, usage: const QuoteUsage(used: 2, limit: 2), pages: [FakeEngine.tinyPage()]);
    await t.tap(find.text(StayQuoteStrings.downloadPdf));
    await settle(t);
    expect(find.text(StayQuoteStrings.allUsed(2)), findsOneWidget);
    expect(source.reserves, isEmpty);
    await t.tap(find.text(StayQuoteStrings.ok));
    await settle(t);
    expect(source.refreshes, 1);
  });

  testWidgets('Q7 a good download opens the saved sheet; Open file opens the new file', (t) async {
    await pump(t, pages: [FakeEngine.tinyPage()]);
    await t.tap(find.text(StayQuoteStrings.downloadPdf));
    await settle(t);
    expect(source.reserves.length, 1);
    expect(engine.calls.contains('render'), isTrue);
    expect(find.text(StayQuoteStrings.savedTitle), findsOneWidget);
    expect(find.text(StayQuoteStrings.savedSub('Q-0042_Harshit_Mansi.pdf', 1)), findsOneWidget);
    await t.tap(find.text(StayQuoteStrings.openFile));
    await settle(t);
    expect(engine.opened, ['content://media/external/downloads/1']);
  });

  group('FIX-2 preview failure path', () {
    testWidgets('one renderFailed (killed renderer) is retried once automatically and the page shows', (t) async {
      await pump(t, pages: [FakeEngine.tinyPage()], failures: [QuoteEngineFailure.renderFailed]);
      expect(engine.calls, ['preview:true', 'preview:true']);
      expect(find.text(StayQuoteStrings.renderFailed), findsNothing);
      expect(_shownPage, findsOneWidget);
    });

    testWidgets('two renderFailed show the message with Try again; Download stays off until a page exists', (t) async {
      await pump(t, pages: [FakeEngine.tinyPage()], failures: [QuoteEngineFailure.renderFailed, QuoteEngineFailure.renderFailed]);
      expect(find.text(StayQuoteStrings.renderFailed), findsOneWidget);
      expect(find.text(StayQuoteStrings.tryAgain), findsOneWidget);
      final button = t.widget<PrimaryButton>(find.widgetWithText(PrimaryButton, StayQuoteStrings.downloadPdf));
      expect(button.onPressed, isNull);

      await t.tap(find.text(StayQuoteStrings.tryAgain));
      await settle(t);
      expect(engine.calls.length, 3);
      expect(find.text(StayQuoteStrings.renderFailed), findsNothing);
      expect(_shownPage, findsOneWidget);
      expect(t.widget<PrimaryButton>(find.widgetWithText(PrimaryButton, StayQuoteStrings.downloadPdf)).onPressed, isNotNull);
    });

    testWidgets('a non-render failure is not retried and shows its own message', (t) async {
      await pump(t, pages: [FakeEngine.tinyPage()], failures: [QuoteEngineFailure.unsupported]);
      expect(engine.calls, ['preview:true']);
      expect(find.text(StayQuoteStrings.unsupported), findsOneWidget);
      expect(find.text(StayQuoteStrings.tryAgain), findsOneWidget);
    });

    testWidgets('an engine that returns no page ends in the error card, never an endless skeleton', (t) async {
      await pump(t, pages: const []);
      expect(find.text(StayQuoteStrings.renderFailed), findsOneWidget);
      expect(find.text(StayQuoteStrings.errorCode('preview/empty')), findsOneWidget);
      expect(t.widget<PrimaryButton>(find.widgetWithText(PrimaryButton, StayQuoteStrings.downloadPdf)).onPressed, isNull);
    });

    testWidgets('a failure while opening the document shows the error card with Try again', (t) async {
      await store.saveNow(sampleDraft());
      engine = FakeEngine()..previewPages = [FakeEngine.tinyPage()];
      source = FakeSource(business0: sampleBusiness())..bankError = StateError('secure storage');
      await t.pumpWidget(GetMaterialApp(
        home: QuotePreviewScreen(args: const {'documentId': 'doc-00000001'}, source: source, engine: engine, offline: () async => false),
      ));
      await settle(t);
      expect(find.text(StayQuoteStrings.renderFailed), findsOneWidget);
      source.bankError = null;
      await t.tap(find.text(StayQuoteStrings.tryAgain));
      await settle(t);
      expect(_shownPage, findsOneWidget);
    });
  });

  group('design chips', () {
    testWidgets('three designs on the preview; a tap previews that design and keeps it; no PDF, no count', (t) async {
      await pump(t);
      expect(find.text(StayQuoteStrings.classic), findsOneWidget);
      expect(find.text(StayQuoteStrings.band), findsOneWidget);
      expect(find.text(StayQuoteStrings.modern), findsOneWidget);
      expect(find.text(StayQuoteStrings.classicSub), findsOneWidget);
      await t.tap(find.text(StayQuoteStrings.modern));
      await settle(t);
      expect(store.index.readTemplate(), 'modern');
      expect(find.text(StayQuoteStrings.modernSub), findsOneWidget);
      expect(engine.calls, ['preview:true', 'preview:true']);
      expect(source.reserves, isEmpty);
      expect(_shownPage, findsOneWidget);
    });

    testWidgets('quick taps end on the last design with no error and no Busy', (t) async {
      await pump(t);
      await t.tap(find.text(StayQuoteStrings.band));
      await t.tap(find.text(StayQuoteStrings.modern));
      await t.tap(find.text(StayQuoteStrings.classic));
      await t.tap(find.text(StayQuoteStrings.band));
      await settle(t);
      expect(store.index.readTemplate(), 'band');
      expect(_shownPage, findsOneWidget);
      expect(find.text(StayQuoteStrings.renderFailed), findsNothing);
      expect(find.text(StayQuoteStrings.busy), findsNothing);
    });
  });

  group('slow images and open errors', () {
    testWidgets('images that never arrive do not hold the preview; it is drawn again when they arrive', (t) async {
      await store.saveNow(sampleDraft());
      final gate = Completer<void>();
      engine = FakeEngine()..previewPages = [FakeEngine.tinyPage()];
      source = FakeSource(business0: sampleBusiness())..imagesGate = gate.future;
      await t.pumpWidget(GetMaterialApp(
        home: QuotePreviewScreen(args: const {'documentId': 'doc-00000001'}, source: source, engine: engine, offline: () async => false),
      ));
      await settle(t);
      expect(engine.calls, isEmpty);
      await t.pump(QuotePreviewScreen.imageWait);
      await settle(t);
      expect(engine.calls, ['preview:true']);
      expect(_shownPage, findsOneWidget);
      gate.complete();
      await settle(t);
      expect(engine.calls, ['preview:true', 'preview:true']);
      expect(_shownPage, findsOneWidget);
    });

    testWidgets('Open file failing after a download says no app, never that the file is gone', (t) async {
      await pump(t);
      engine.openError = const QuoteEngineException(QuoteEngineFailure.renderFailed, 'timeout', 'open/timeout');
      await t.tap(find.text(StayQuoteStrings.downloadPdf));
      await settle(t);
      await t.tap(find.text(StayQuoteStrings.openFile));
      await settle(t);
      expect(find.text(StayQuoteStrings.noPdfApp), findsOneWidget);
      expect(find.text(StayQuoteStrings.fileGone), findsNothing);
      Toastification().dismissAll(delayForAnimation: false);
      await t.pumpAndSettle(const Duration(seconds: 5));
    });
  });

  group('320x568 with large text', () {
    Future<void> small(WidgetTester t, {bool tooLong = false, List<QuoteEngineFailure> failures = const []}) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = pageProbeSize;
      addTearDown(t.view.reset);
      engine = FakeEngine()
        ..previewPages = [FakeEngine.tinyPage(), if (tooLong) FakeEngine.tinyPage()]
        ..previewTooLong = tooLong
        ..previewFailures.addAll(failures);
      const usage = QuoteUsage(used: 0, limit: 2);
      source = FakeSource(business0: sampleBusiness(usage: usage), usage0: usage);
      await store.saveNow(sampleDraft());
      await t.pumpWidget(GetMaterialApp(
        builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(pageProbeTextScale)), child: w!),
        home: QuotePreviewScreen(args: const {'documentId': 'doc-00000001'}, source: source, engine: engine, offline: () async => false),
      ));
      await settle(t);
    }

    testWidgets('page: no overflow', (t) async {
      await small(t);
      expect(_shownPage, findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('too-long warning: no overflow', (t) async {
      await small(t, tooLong: true);
      expect(find.text(StayQuoteStrings.tooLong), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('error with code: no overflow, Try again reachable', (t) async {
      await small(t, failures: [QuoteEngineFailure.renderFailed, QuoteEngineFailure.renderFailed]);
      expect(find.text(StayQuoteStrings.errorCode('test')), findsOneWidget);
      await t.ensureVisible(find.text(StayQuoteStrings.tryAgain));
      await settle(t);
      expect(t.takeException(), isNull);
    });
  });
}
