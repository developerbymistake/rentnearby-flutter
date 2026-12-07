import 'dart:ui' show SemanticsFlag;

import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/events/event_city_step.dart';
import 'package:bakhli/features/outings/create/create_strings.dart';
import 'package:bakhli/features/outings/create/outing_created_dialog.dart';
import 'package:bakhli/features/outings/create/steps/city_step.dart';
import 'package:bakhli/features/outings/create/steps/name_step.dart';
import 'package:bakhli/features/outings/create/steps/visibility_step.dart';
import 'package:bakhli/features/outings/create/steps/when_step.dart';
import 'package:bakhli/features/outings/create/steps/who_step.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/plan_limits/item_limit_actions.dart';
import 'package:bakhli/features/plan_limits/item_limit_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/five_sizes.dart';
import '../../../support/keyboard_probe.dart';
import '../../../support/real_phone.dart';
import '../data/fake_outing_transport.dart';
import 'create_frames.dart';
import 'create_test_kit.dart';

void main() {
  setUp(() {
    Get.reset();
    seedCatalog();
  });
  tearDown(Get.reset);

  group('every frame fits from 320x568 to 800x1280 at text 1.0 and 1.3 (ST1)', () {
    for (final f in createFrames) {
      testSevenSizes('frame ${f.id}', () => f.screen(), check: (tester, size, scale) async {
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.byType(CreateFlowScaffold), findsOneWidget);
        if (f.id == 'E2') {
          expect(find.byKey(FlowCta.nextKey), findsNothing, reason: 'a city tap goes next, no Next button');
          expect(find.byKey(frameFields['E2']!), findsOneWidget);
          return;
        }
        expect(find.byKey(FlowCta.nextKey), findsOneWidget);
        final cta = tester.getRect(find.byKey(FlowCta.nextKey));
        expect(cta.bottom, lessThanOrEqualTo(size.height), reason: 'the CTA is on screen');
      });
    }

    void onScreen(WidgetTester tester, Finder f, Size size) {
      expect(f, findsOneWidget);
      final r = tester.getRect(f);
      expect(r.top, greaterThanOrEqualTo(0));
      expect(r.bottom, lessThanOrEqualTo(size.height), reason: 'fully on screen');
      expect(r.right, lessThanOrEqualTo(size.width), reason: 'not cut on the right');
    }

    testSevenSizes('frame 3b (range calendar page)',
        () => WhenStep.calendarPage(start: DateTime(2026, 12, 6), end: DateTime(2026, 12, 8), now: DateTime(2026, 12, 2)), check: (tester, size, scale) async {
      await tester.pump(const Duration(milliseconds: 50));
      onScreen(tester, find.byKey(RangeCalendarPage.saveKey), size);
      expect(find.byKey(RangeCalendarPage.noteKey), findsNothing);
      expect(find.byType(TemplateCalendarGrid), findsOneWidget);
    });

    testSevenSizes('frame R3 (range too long, red note)',
        () => WhenStep.calendarPage(start: DateTime(2026, 12, 6), end: DateTime(2026, 12, 14), now: DateTime(2026, 12, 2)), check: (tester, size, scale) async {
      await tester.pump(const Duration(milliseconds: 50));
      onScreen(tester, find.byKey(RangeCalendarPage.saveKey), size);
      onScreen(tester, find.byKey(RangeCalendarPage.noteKey), size);
    });

    testSevenSizes('frame R1 (months sheet)', () => frame('4').screen(), check: (tester, size, scale) async {
      await tester.pump(const Duration(milliseconds: 50));
      // On the smallest size the row starts below the fold of the scrollable body.
      await tester.ensureVisible(find.byKey(WhenStep.monthsKey));
      await tester.pump();
      await tester.tap(find.byKey(WhenStep.monthsKey));
      await tester.pumpAndSettle();
      onScreen(tester, find.byKey(MonthsSheet.chipKey(4)), size);
      onScreen(tester, find.byKey(MonthsSheet.saveKey), size);
    });

    for (final (id, base, kind) in const [('9', '8', OutingKind.plan), ('E9', 'E8', OutingKind.event)]) {
      testSevenSizes('frame $id (created dialog)', () => frame(base).screen(), check: (tester, size, scale) async {
        await tester.pump(const Duration(milliseconds: 50));
        OutingCreatedDialog.show(tester.element(find.byKey(FlowCta.nextKey)), kind).ignore();
        await tester.pumpAndSettle();
        onScreen(tester, find.byKey(OutingCreatedDialog.inviteKey), size);
        onScreen(tester, find.byKey(OutingCreatedDialog.openKey), size);
        expect(find.text(OutingStrings.created(kind)), findsOneWidget);
      });
    }
  });

  group('keyboard: header, step bar and question stay; the CTA rides the inset; the caret stays above it (KB1)', () {
    for (final id in ['1', '2', '8']) {
      for (final (size, scale) in createProbeSizes) {
        testWidgets('frame $id at ${sizeLabel(size)} @$scale', (tester) async {
          await pumpAtSize(tester, frame(id).screen(), size, textScale: scale);
          await tester.pump(const Duration(milliseconds: 50));
          await probeCreateKeyboard(tester, find.byKey(frameFields[id]!));
        });
      }
    }
  });

  testWidgets('event: PlaceOutsideCity at Create says why, reads the district cities again and offers the new list', (tester) async {
    final f = frame('E8');
    final r = f.rig();
    var reads = 0;
    r.server.when('POST', OutingPaths.districtCities, (_) {
      final list = sample('district_cities.json');
      if (++reads == 1) return envelope(list);
      return envelope({...list, 'items': [for (final c in list['items'] as List) if ((c as Map)['name'] == 'Haldwani') c]});
    });
    r.server.when('POST', OutingPaths.trips, (_) => throw refusal(OutingPaths.trips, 422, 'PlaceOutsideCity'));
    await pumpPhone(tester, f.screen(r), toastHost: true);
    await tester.pump(const Duration(milliseconds: 50));
    expect(reads, 1);
    await tester.tap(find.byKey(FlowCta.nextKey));
    await tester.pumpAndSettle();
    expect(reads, 2);
    expect(find.text(OutingStrings.pickDistrictCity), findsOneWidget);
    expect(find.text(OutingStrings.failed), findsNothing);
    expect(find.byKey(EventCityStep.rowKey(haldwani.cityKey)), findsOneWidget);
    expect(find.byKey(EventCityStep.rowKey(nainital.cityKey)), findsNothing);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
  });

  testWidgets('public plan on hold at Create shows the limit line with the server wait', (tester) async {
    final f = frame('8');
    final r = f.rig();
    r.server.when('POST', OutingPaths.trips, (_) => throw refusal(OutingPaths.trips, 403, 'SocialOnHold', {'retryAfterSeconds': 172800}));
    await pumpPhone(tester, f.screen(r), toastHost: true);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.byKey(FlowCta.nextKey));
    await tester.pumpAndSettle();
    expect(find.text('Limit reached. Try again after 48 hours.'), findsOneWidget);
    expect(find.text(OutingStrings.failed), findsNothing);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
  });

  testWidgets('Name: the tips hide while typing and come back after (rule 4)', (tester) async {
    await pumpAtSize(tester, frame('2').screen(), const Size(360, 800));
    expect(find.byKey(NameStep.tipsKey), findsOneWidget);
    await tester.showKeyboard(find.byKey(NameStep.fieldKey));
    await animateKeyboardInset(tester, to: probeInset);
    expect(find.byKey(NameStep.tipsKey), findsNothing);
    await animateKeyboardInset(tester, from: probeInset, to: 0);
    expect(find.byKey(NameStep.tipsKey), findsOneWidget);
  });

  testWidgets('Name: 20 keystrokes rebuild the step bar 0 times and turn the CTA on from the text only (R-M25)', (tester) async {
    await pumpAtSize(tester, frame('2').screen(), const Size(360, 800));
    final field = find.byKey(NameStep.fieldKey);
    await tester.enterText(field, '');
    await tester.pump();
    expect(tester.widget<GradientPillButton>(find.byKey(FlowCta.nextKey)).enabled, isFalse);
    FlowStepBar.debugBuilds = 0;
    var text = '';
    for (var i = 0; i < 20; i++) {
      text += 'a';
      await tester.enterText(field, text);
      await tester.pump();
    }
    expect(FlowStepBar.debugBuilds, 0);
    expect(tester.widget<GradientPillButton>(find.byKey(FlowCta.nextKey)).enabled, isTrue);
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('semantics: step k of 7, radio states and the slider value', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpAtSize(tester, frame('7').screen(), const Size(360, 800));
    expect(find.bySemanticsLabel('Step 6 of 7'), findsOneWidget);
    final pub = tester.getSemantics(find.byKey(VisibilityStep.cardKey(OutingVisibility.public)));
    expect(pub.hasFlag(SemanticsFlag.isSelected), isTrue);
    for (final v in OutingVisibility.values) {
      expect(find.byKey(VisibilityStep.cardKey(v)), findsOneWidget, reason: 'three choices (RC-4)');
    }
    await pumpAtSize(tester, frame('5').screen(), const Size(360, 800));
    expect(find.bySemanticsLabel('Step 4 of 7'), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is Semantics && w.properties.value == '6 People'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('visibility: Public is preselected; a tap picks another of three', (tester) async {
    final f = CreateFrame('7x', OutingKind.plan, draft: (d) => frame('6').draft!(d).copyWith(step: 5));
    final r = f.rig();
    await pumpAtSize(tester, f.screen(r), const Size(360, 800));
    expect(tester.widget<ChoiceRadioCard>(find.descendant(of: find.byKey(VisibilityStep.cardKey(OutingVisibility.public)), matching: find.byType(ChoiceRadioCard), matchRoot: true)).selected, isTrue);
    expect(tester.widget<GradientPillButton>(find.byKey(FlowCta.nextKey)).enabled, isTrue);
    await tester.tap(find.byKey(VisibilityStep.cardKey(OutingVisibility.friends)));
    await tester.pump();
    expect(tester.widget<ChoiceRadioCard>(find.descendant(of: find.byKey(VisibilityStep.cardKey(OutingVisibility.friends)), matching: find.byType(ChoiceRadioCard), matchRoot: true)).selected, isTrue);
    expect(tester.widget<GradientPillButton>(find.byKey(FlowCta.nextKey)).enabled, isTrue);
  });

  testWidgets('Who 6c: Men and Women locked, the Edit profile line; Anyone still works', (tester) async {
    await pumpAtSize(tester, frame('6c').screen(), const Size(360, 800));
    expect(find.text(OutingStrings.genderMissing), findsOneWidget);
    expect(find.text(OutingStrings.editProfile), findsOneWidget);
    expect(find.byIcon(Icons.lock_rounded), findsNWidgets(2));
    expect(tester.widget<GradientPillButton>(find.byKey(FlowCta.nextKey)).enabled, isTrue);
  });

  testWidgets('Who 6b: Women carries PLUS and the See Plus line for a free woman; Men is locked', (tester) async {
    await pumpAtSize(tester, frame('6b').screen(), const Size(360, 800));
    expect(find.text('PLUS'), findsOneWidget);
    expect(find.text(OutingStrings.womenIsPlus(OutingKind.plan)), findsOneWidget);
    expect(find.text(OutingStrings.seePlus), findsOneWidget);
    expect(find.descendant(of: find.byKey(WhoStep.cardKey(JoinGender.men)), matching: find.byIcon(Icons.lock_rounded)), findsOneWidget);
  });

  testWidgets('Who L9 pending: a purchase waiting for Play shows the pending line, no See Plus; Women stays locked (V-SUB-06)', (tester) async {
    await pumpAtSize(tester, frame('L9-pending').screen(), const Size(360, 800));
    expect(find.text(OutingStrings.womenPending), findsOneWidget);
    expect(find.text(OutingStrings.seePlus), findsNothing);
    expect(find.text(OutingStrings.womenIsPlus(OutingKind.plan)), findsNothing);
    await tester.tap(find.byKey(WhoStep.cardKey(JoinGender.women)));
    await tester.pump();
    expect(find.text(OutingStrings.womenPending), findsOneWidget);
  });

  testWidgets('Who L9 locked look: pending, paused and on hold draw the Women card locked with PLUS kept (V2-SUB-04)', (tester) async {
    void expectWomenLocked(String reason) {
      final women = find.byKey(WhoStep.cardKey(JoinGender.women));
      expect(find.descendant(of: women, matching: find.byIcon(Icons.lock_rounded)), findsOneWidget, reason: reason);
      expect(find.descendant(of: women, matching: find.text('PLUS')), findsOneWidget, reason: reason);
      final art = tester.widget<RowArtTile>(find.descendant(of: women, matching: find.byType(RowArtTile)));
      expect(art.alpha, WhoStep.lockedArtAlpha, reason: reason);
      expect(tester.widget<ChoiceRadioCard>(women).locked, isTrue, reason: reason);
    }

    await pumpAtSize(tester, frame('6b').screen(), const Size(360, 800));
    final free = find.byKey(WhoStep.cardKey(JoinGender.women));
    expect(find.descendant(of: free, matching: find.byIcon(Icons.lock_rounded)), findsNothing, reason: 'a free woman sees the normal card (6b)');

    await pumpAtSize(tester, frame('L9-pending').screen(), const Size(360, 800));
    expectWomenLocked('pending');
    expect(find.text(OutingStrings.womenPending), findsOneWidget);

    final r = frame('L9-paused').rig();
    await pumpAtSize(tester, Scaffold(body: WhoStep(c: r.controller(), actions: _CountingActions())), const Size(360, 800));
    await tester.pump(const Duration(milliseconds: 50));
    expectWomenLocked('paused');
    expect(find.text(CreateStrings.womenPaused), findsOneWidget);
    r.facts.pausedRx.value = false;
    await tester.pump();
    expectWomenLocked('on hold');
    expect(find.text(OutingStrings.womenOnHold), findsOneWidget);
  });

  testWidgets('Who paused: the paused line with Resume opens Google Play; on hold keeps Fix payment (V-SUB-05)', (tester) async {
    final f = frame('L9-paused');
    final r = f.rig();
    final actions = _CountingActions();
    final c = r.controller();
    await pumpAtSize(tester, Scaffold(body: WhoStep(c: c, actions: actions)), const Size(360, 800));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text(CreateStrings.womenPaused), findsOneWidget);
    expect(find.text(OutingStrings.womenOnHold), findsNothing);
    expect(find.text(OutingStrings.fixPayment), findsNothing);
    await tester.tap(find.text(ItemLimitStrings.resume));
    await tester.pump();
    expect(actions.managePlay, 1);
    r.facts.pausedRx.value = false;
    await tester.pump();
    expect(find.text(OutingStrings.womenOnHold), findsOneWidget);
    expect(find.text(OutingStrings.fixPayment), findsOneWidget);
    expect(find.text(CreateStrings.womenPaused), findsNothing);
  });

  testWidgets('When: the toggle switches Roughly / Exact; the months sheet saves (R1)', (tester) async {
    await pumpAtSize(tester, frame('4').screen(), const Size(360, 800));
    expect(find.text(OutingStrings.roughInfo(2)), findsOneWidget);
    await tester.tap(find.byKey(WhenStep.monthsKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(MonthsSheet.chipKey(4)));
    await tester.pump();
    await tester.tap(find.byKey(MonthsSheet.saveKey));
    await tester.pumpAndSettle();
    expect(find.text(OutingStrings.roughInfo(4)), findsOneWidget);
    await tester.tap(find.text(OutingStrings.exactDate));
    await tester.pump();
    expect(find.byKey(WhenStep.datesKey), findsOneWidget);
    expect(find.text(OutingStrings.thisWeekend), findsOneWidget);
  });

  testWidgets('City: Ready cities only, a pick enables Continue; no result shows one calm line (EM1)', (tester) async {
    await pumpAtSize(tester, frame('1').screen(), const Size(360, 800));
    expect(find.text('Chopta'), findsNothing);
    expect(tester.widget<GradientPillButton>(find.byKey(FlowCta.nextKey)).enabled, isFalse);
    await tester.tap(find.byKey(CityStep.rowKey(nainital.cityKey)));
    await tester.pump();
    expect(tester.widget<GradientPillButton>(find.byKey(FlowCta.nextKey)).enabled, isTrue);
    await tester.enterText(find.byKey(CityStep.searchKey), 'zzzz');
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text(OutingStrings.noCityTitle), findsOneWidget);
  });

  group('the three return paths of the shell', () {
    testWidgets('header back walks back a step, then leaves the flow on the first step', (tester) async {
      await pumpAtSize(tester, frame('2').screen(), const Size(360, 800));
      await tester.tap(find.byKey(FlowHeader.backKey));
      await tester.pump();
      expect(find.byKey(CityStep.searchKey), findsOneWidget);
    });

    testWidgets('system back walks back a step (PopScope)', (tester) async {
      await pumpAtSize(tester, frame('5').screen(), const Size(360, 800));
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.byKey(WhenStep.toggleKey), findsOneWidget);
    });

    testWidgets('a pushed page (the range calendar) returns to the same step with the range', (tester) async {
      await pumpAtSize(tester, frame('3').screen(), const Size(360, 800));
      await tester.tap(find.byKey(WhenStep.datesKey));
      await tester.pumpAndSettle();
      expect(find.text(OutingStrings.save), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      expect(find.byKey(WhenStep.datesKey), findsOneWidget);
    });
  });

  testWidgets('submit with the keyboard open: the dialog waits for inset 0 (KB2) and shows Invite friends first', (tester) async {
    final f = frame('8');
    final r = f.rig();
    await pumpAtSize(tester, f.screen(r), const Size(360, 800));
    await tester.showKeyboard(find.byKey(frameFields['8']!));
    await animateKeyboardInset(tester, to: probeInset);
    await tester.tap(find.byKey(FlowCta.nextKey));
    await tester.pump();
    await animateKeyboardInset(tester, from: probeInset, to: 0);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(r.server.calls.where((c) => c.method == 'POST' && c.path == OutingPaths.trips), hasLength(1));
    expect(find.byKey(OutingCreatedDialog.inviteKey), findsOneWidget);
    expect(find.text(OutingStrings.created(OutingKind.plan)), findsOneWidget);
    expect(find.text(OutingStrings.openMy(OutingKind.plan)), findsOneWidget);
    expect(FocusManager.instance.primaryFocus?.context?.widget is EditableText, isFalse, reason: 'unfocused before the dialog');
  });
}

class _CountingActions extends DefaultItemLimitActions {
  int managePlay = 0;

  @override
  Future<void> openManagePlay() async => managePlay++;
}
