import 'dart:async';

import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/sheet_close_button.dart';
import 'package:bakhli/features/outings/controllers/outing_create_controller.dart';
import 'package:bakhli/features/outings/create/similar/similar_outings_sheet.dart';
import 'package:bakhli/features/outings/create/similar/similar_strings.dart';
import 'package:bakhli/features/outings/create/steps/size_step.dart';
import 'package:bakhli/features/outings/feed/feed_card.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../create_frames.dart';
import '../create_test_kit.dart';
import 'similar_test_kit.dart';

Future<void> _next(WidgetTester tester) async {
  await tester.tap(find.byKey(FlowCta.nextKey));
  await tester.pumpAndSettle();
}

ScrollPosition _listPos(WidgetTester tester) =>
    tester.state<ScrollableState>(find.descendant(of: find.byKey(SimilarOutingsSheet.listKey), matching: find.byType(Scrollable)).first).position;

void main() {
  setUp(() {
    Get.reset();
    seedCatalog();
  });
  tearDown(Get.reset);

  group('4a plan, exact dates, 2 or more matches', () {
    testWidgets('Continue on When opens the sheet over step 3: handle, title, sub, FeedCard rows, no buttons', (tester) async {
      final r = await pumpSimilar(tester, simPlanExact, answer: (_) => simPage(mockPlans));
      await _next(tester);
      expect(find.byKey(SimilarOutingsSheet.sheetKey), findsOneWidget);
      expect(find.byKey(SimilarOutingsSheet.handleKey), findsOneWidget);
      expect(find.text(SimilarStrings.title(OutingKind.plan, 'Nainital')), findsOneWidget);
      expect(find.text(SimilarStrings.sub(OutingKind.plan)), findsOneWidget);
      expect(find.descendant(of: find.byKey(SimilarOutingsSheet.sheetKey), matching: find.byType(FeedCard)), findsWidgets);
      expect(find.byType(SheetCloseButton), findsNothing, reason: 'handle only, like Hopsiko');
      expect(find.descendant(of: find.byKey(SimilarOutingsSheet.sheetKey), matching: find.byType(GradientPillButton)), findsNothing);
      expect(r.c.stepId, OutingStepId.when, reason: 'the sheet sits over step 3');
      expect(feedCalls(r).single.params, {'kind': 'all', 'cityKey': simCity.key, 'limit': 20, 'from': '2026-12-06', 'to': '2026-12-08'});
    });

    testWidgets('closing the sheet continues to step 4 with all draft data kept', (tester) async {
      final r = await pumpSimilar(tester, simPlanExact, answer: (_) => simPage(mockPlans));
      await _next(tester);
      await tester.tapAt(const Offset(180, 60));
      await tester.pumpAndSettle();
      expect(find.byKey(SimilarOutingsSheet.sheetKey), findsNothing);
      final c = r.c;
      expect(c.stepId, OutingStepId.size);
      expect(find.byType(SizeStep), findsOneWidget);
      final d = c.draft.value;
      expect((d.city?.key, d.title, d.start, d.end), (simCity.key, 'Nainital trip', DateTime(2026, 12, 6), DateTime(2026, 12, 8)));
    });

    testWidgets('phone back closes the sheet and continues to step 4', (tester) async {
      final r = await pumpSimilar(tester, simPlanExact, answer: (_) => simPage(mockPlans));
      await _next(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(SimilarOutingsSheet.sheetKey), findsNothing);
      expect(r.c.stepId, OutingStepId.size);
    });

    testWidgets('not shown again for the same city and dates in this flow (no second read)', (tester) async {
      final r = await pumpSimilar(tester, simPlanExact, answer: (_) => simPage(mockPlans));
      await _next(tester);
      await tester.tapAt(const Offset(180, 60));
      await tester.pumpAndSettle();
      r.c.back();
      await tester.pumpAndSettle();
      expect(r.c.stepId, OutingStepId.when);
      await _next(tester);
      expect(find.byKey(SimilarOutingsSheet.sheetKey), findsNothing);
      expect(r.c.stepId, OutingStepId.size);
      expect(feedCalls(r), hasLength(1));
    });

    testWidgets('changed dates check again', (tester) async {
      final r = await pumpSimilar(tester, simPlanExact, answer: (_) => simPage(mockPlans));
      await _next(tester);
      await tester.tapAt(const Offset(180, 60));
      await tester.pumpAndSettle();
      final c = r.c;
      c.back();
      c.setRange(DateTime(2026, 12, 6), DateTime(2026, 12, 9));
      await tester.pumpAndSettle();
      await _next(tester);
      expect(find.byKey(SimilarOutingsSheet.sheetKey), findsOneWidget);
      expect(feedCalls(r), hasLength(2));
    });
  });

  group('proper navigation: card -> page -> Back = the same sheet', () {
    testWidgets('tap a card opens its page over the sheet; Back returns to the SAME sheet, scroll and draft intact, no reload', (tester) async {
      final many = [for (var i = 0; i < 6; i++) simCard('p$i', title: 'Plan number $i')];
      final r = await pumpSimilar(tester, simPlanExact, answer: (_) => simPage(many));
      await _next(tester);
      final sheetState = tester.state(find.byType(SimilarOutingsSheet));
      final pos = _listPos(tester);
      await tester.drag(find.byKey(SimilarOutingsSheet.listKey), const Offset(0, -260));
      await tester.pumpAndSettle();
      final offset = pos.pixels;
      expect(offset, greaterThan(0));
      final card = find.byKey(SimilarOutingsSheet.cardKey('p3'));
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();
      final offsetBeforeTap = _listPos(tester).pixels;
      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(find.byKey(fakePageKey), findsOneWidget);
      expect(find.text('page p3'), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byKey(fakePageKey), findsNothing);
      expect(find.byKey(SimilarOutingsSheet.sheetKey), findsOneWidget, reason: 'back lands on the same sheet');
      expect(identical(tester.state(find.byType(SimilarOutingsSheet)), sheetState), isTrue, reason: 'not rebuilt from scratch');
      expect(_listPos(tester).pixels, offsetBeforeTap, reason: 'scroll position kept');
      expect(find.byKey(SimilarOutingsSheet.cardKey('p3')), findsOneWidget);
      final c = r.c;
      expect(c.stepId, OutingStepId.when, reason: 'still over step 3');
      expect((c.draft.value.title, c.draft.value.start), ('Nainital trip', DateTime(2026, 12, 6)));
      expect(feedCalls(r), hasLength(1), reason: 'no new check');

      await tester.tapAt(const Offset(180, 60));
      await tester.pumpAndSettle();
      expect(c.stepId, OutingStepId.size);
    });

    testWidgets('phone back on the page also returns to the sheet', (tester) async {
      final r = await pumpSimilar(tester, simPlanExact, answer: (_) => simPage(mockPlans));
      await _next(tester);
      await tester.tap(find.byKey(SimilarOutingsSheet.cardKey('p1')));
      await tester.pumpAndSettle();
      expect(find.byKey(fakePageKey), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(SimilarOutingsSheet.sheetKey), findsOneWidget);
      expect(r.c.stepId, OutingStepId.when);
    });

    testWidgets('two pages in a row, then Back twice: still the sheet', (tester) async {
      await pumpSimilar(tester, simPlanExact, answer: (_) => simPage(mockPlans));
      await _next(tester);
      for (final id in ['p1', 'p2']) {
        await tester.tap(find.byKey(SimilarOutingsSheet.cardKey(id)));
        await tester.pumpAndSettle();
        expect(find.text('page $id'), findsOneWidget);
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(find.byKey(SimilarOutingsSheet.sheetKey), findsOneWidget);
      }
    });
  });

  group('states', () {
    testWidgets('4b one match (rough dates): a content-high sheet with one card; query today .. +2 months', (tester) async {
      final r = await pumpSimilar(tester, simPlanRough, answer: (_) => simPage([mockPlans.first]));
      await _next(tester);
      expect(find.byKey(SimilarOutingsSheet.sheetKey), findsOneWidget);
      expect(find.byType(FeedCard), findsOneWidget);
      expect(tester.getSize(find.byKey(Sheet3D.panelKey)).height, lessThan(800 * 0.75));
      expect(feedCalls(r).single.params, containsPair('from', '2026-12-02'));
      expect(feedCalls(r).single.params, containsPair('to', '2027-02-02'));
    });

    testWidgets('no match: no sheet, straight to step 4 (no empty text)', (tester) async {
      final r = await pumpSimilar(tester, simPlanExact, answer: (_) => simPage([]));
      await _next(tester);
      expect(find.byKey(SimilarOutingsSheet.sheetKey), findsNothing);
      expect(r.c.stepId, OutingStepId.size);
    });

    testWidgets('only blocked kinds in the answer (own, requested, full, friends, private): no sheet', (tester) async {
      final r = await pumpSimilar(tester, simPlanExact, answer: (_) => simPage([
            simCard('a', myState: 'owner'),
            simCard('b', myState: 'requested'),
            simCard('c', seatsLeft: 0),
            simCard('d', visibility: 'friends'),
            simCard('e', visibility: 'private'),
            simCard('f', locked: true),
          ]));
      await _next(tester);
      expect(find.byKey(SimilarOutingsSheet.sheetKey), findsNothing);
      expect(r.c.stepId, OutingStepId.size);
    });

    testWidgets('offline: no sheet, no toast, straight to step 4', (tester) async {
      final r = await pumpSimilar(tester, simPlanExact, answer: (c) => throw DioException(requestOptions: RequestOptions(path: c.path), type: DioExceptionType.connectionError));
      await tester.tap(find.byKey(FlowCta.nextKey));
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(find.byKey(SimilarOutingsSheet.sheetKey), findsNothing);
      expect(r.c.stepId, OutingStepId.size);
    });

    testWidgets('server error: no sheet, straight to step 4', (tester) async {
      final r = await pumpSimilar(tester, simPlanExact, answer: (c) => throw refusal(c.path, 404, 'TripNotFound'));
      await _next(tester);
      expect(find.byKey(SimilarOutingsSheet.sheetKey), findsNothing);
      expect(r.c.stepId, OutingStepId.size);
    });

    testWidgets('S4 checking: the Next button shows its spinner; a slow answer is cut at 3 s and the flow goes on', (tester) async {
      final r = await pumpSimilar(tester, simPlanExact, answer: (_) => simPage(mockPlans));
      final gate = Completer<void>();
      r.server.gate = gate;
      await tester.tap(find.byKey(FlowCta.nextKey));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.widget<GradientPillButton>(find.byKey(FlowCta.nextKey)).loading, isTrue);
      expect(r.c.stepId, OutingStepId.when);
      await tester.tap(find.byKey(FlowCta.nextKey));
      await tester.pump(const Duration(milliseconds: 100));
      expect(feedCalls(r), hasLength(1), reason: 'a second tap while checking does nothing');
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.byKey(SimilarOutingsSheet.sheetKey), findsNothing);
      expect(r.c.stepId, OutingStepId.size);
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(SimilarOutingsSheet.sheetKey), findsNothing, reason: 'a late answer never opens the sheet');
    });

    testWidgets('Back while checking: the answer does not move the flow', (tester) async {
      final r = await pumpSimilar(tester, simPlanExact, answer: (_) => simPage(mockPlans));
      final gate = Completer<void>();
      r.server.gate = gate;
      await tester.tap(find.byKey(FlowCta.nextKey));
      await tester.pump(const Duration(milliseconds: 100));
      r.c.back();
      await tester.pump();
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(SimilarOutingsSheet.sheetKey), findsNothing);
      expect(r.c.stepId, OutingStepId.name);
    });

    testWidgets('steps other than When never read the feed', (tester) async {
      final r = await pumpSimilar(tester, frame('5'), answer: (_) => simPage(mockPlans));
      await _next(tester);
      expect(feedCalls(r), isEmpty);
    });
  });

  group('E4a events', () {
    testWidgets('Continue on Date and time: "Events already exist", event cards only, same day query', (tester) async {
      final r = await pumpSimilar(tester, simEvent, answer: (_) => simPage([...mockEvents, simCard('plan1')]));
      await _next(tester);
      expect(find.text(SimilarStrings.title(OutingKind.event, 'Nainital')), findsOneWidget);
      expect(find.byKey(SimilarOutingsSheet.cardKey('e1')), findsOneWidget);
      expect(find.byKey(SimilarOutingsSheet.cardKey('plan1')), findsNothing);
      expect(feedCalls(r).single.params, containsPair('from', '2026-12-07'));
      expect(feedCalls(r).single.params, containsPair('to', '2026-12-07'));
      await tester.tapAt(const Offset(180, 60));
      await tester.pumpAndSettle();
      expect(r.c.stepId, OutingStepId.size);
    });

    testWidgets('tap an event card, Back: the same sheet over event step 3', (tester) async {
      final r = await pumpSimilar(tester, simEvent, answer: (_) => simPage(mockEvents));
      await _next(tester);
      await tester.tap(find.byKey(SimilarOutingsSheet.cardKey('e2')));
      await tester.pumpAndSettle();
      expect(find.text('page e2'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byKey(SimilarOutingsSheet.sheetKey), findsOneWidget);
      expect(r.c.stepId, OutingStepId.dateTime);
    });
  });

  group('responsive', () {
    for (final (size, scale) in const [(Size(320, 640), 1.3), (Size(320, 568), 1.3), (Size(392, 800), 1.0), (Size(800, 1280), 1.3)]) {
      testWidgets('sheet fits at ${size.width.toInt()}x${size.height.toInt()} @$scale (no overflow, title on screen)', (tester) async {
        await pumpSimilar(tester, simPlanExact, answer: (_) => simPage(mockPlans), size: size, textScale: scale);
        await _next(tester);
        expect(tester.takeException(), isNull);
        final title = tester.getRect(find.text(SimilarStrings.title(OutingKind.plan, 'Nainital')));
        expect(title.top, greaterThanOrEqualTo(0));
        expect(title.right, lessThanOrEqualTo(size.width));
        final panel = tester.getRect(find.byKey(Sheet3D.panelKey));
        expect(panel.width, lessThanOrEqualTo(560));
        expect(panel.bottom, lessThanOrEqualTo(size.height + 0.5));
      });
    }
  });
}
