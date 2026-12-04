import 'dart:typed_data';

import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/stay_owner/quotation/controllers/quote_form_controller.dart';
import 'package:bakhli/features/stay_owner/quotation/data/quote_doc_store.dart';
import 'package:bakhli/features/stay_owner/quotation/data/quote_models.dart';
import 'package:bakhli/features/stay_owner/quotation/pdf/quote_engine.dart';
import 'package:bakhli/features/stay_owner/quotation/screens/quote_preview_screen.dart';
import 'package:bakhli/features/stay_owner/strings/stay_quote_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../../support/real_phone.dart';
import 'quote_fakes.dart';

// FIX-2 preview frames (Q6 page, preview error with Try again) at the phone size, real app fonts, UI_SCALE=approved.
const Size _phone = Size(392, 780);
const Key _root = ValueKey('quote_preview_frame');

// An A4-shaped page: white, a dark header band and grey text bars, like the engine's RGBA output.
QuotePreviewPage _page() {
  const w = 120;
  const h = 170;
  final rgba = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      final header = y < 18;
      final bar = !header && y % 12 < 3 && x > 8 && x < 104;
      final v = header ? 40 : (bar ? 170 : 255);
      rgba[i] = v;
      rgba[i + 1] = header ? 90 : v;
      rgba[i + 2] = header ? 60 : v;
      rgba[i + 3] = 255;
    }
  }
  return QuotePreviewPage(width: w, height: h, rgba: rgba);
}

void main() {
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

  Future<void> frame(WidgetTester t, FakeEngine engine) async {
    const usage = QuoteUsage(used: 0, limit: 2);
    await store.saveNow(sampleDraft());
    await pumpPhone(
      t,
      RepaintBoundary(
        key: _root,
        child: QuotePreviewScreen(
          args: const {'documentId': 'doc-00000001'},
          source: FakeSource(business0: sampleBusiness(usage: usage), usage0: usage),
          engine: engine,
          offline: () async => false,
        ),
      ),
      size: _phone,
    );
    await settle(t);
  }

  testWidgets('Q6 preview page golden', (t) async {
    await frame(t, FakeEngine()..previewPages = [_page()]);
    expect(find.byWidgetPredicate((w) => w is RawImage && w.fit == BoxFit.fill), findsOneWidget);
    await expectLater(find.byKey(_root), matchesGoldenFile('goldens/quote_preview_page.png'));
  });

  testWidgets('Q6 preview error golden: message, Try again, Download off', (t) async {
    await frame(
      t,
      FakeEngine()
        ..previewPages = [_page()]
        ..previewFailures.addAll([QuoteEngineFailure.renderFailed, QuoteEngineFailure.renderFailed]),
    );
    expect(find.text(StayQuoteStrings.renderFailed), findsOneWidget);
    expect(find.text(StayQuoteStrings.tryAgain), findsOneWidget);
    await expectLater(find.byKey(_root), matchesGoldenFile('goldens/quote_preview_error.png'));
  });
}
