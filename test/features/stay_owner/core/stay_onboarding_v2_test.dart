import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/owner_core/data/owner_cache.dart';
import 'package:bakhli/features/owner_core/plan/plan_gate.dart';
import 'package:bakhli/features/stay/setup/stay_rooms_form.dart';
import 'package:bakhli/features/stay/setup/stay_rules_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/owner_fakes.dart';
import '../../../support/keyboard_probe.dart';
import '../../../support/page_keyboard_probe.dart';
import 'stay_onboarding_v2_kit.dart';
import 'stay_setup_fixtures.dart';

// Stay Owner onboarding, 7 pages (mock SO2a About, SO2b Registration, SO3 Pin, SO3d Address, SO4 Photos, SO5 Rooms,
// SO6 Rules). Small phone 320x568 at text scale 1.3 unless a test says otherwise.
void main() {
  setUpAll(() => initTestStorage('stay_onboarding_v2_test'));
  setUp(OwnerCache.clearAll);
  tearDown(() {
    PlanGate.debugPlan = null;
    obTearDown();
    resetOwnerTestState();
  });

  group('SO2a About your stay', () {
    testWidgets('first page: 7-part bar, menu instead of back, no Facilities, no vehicle access, no host lives here', (t) async {
      obSetup(null);
      await obOpen(t);
      expect(obBar(1), findsOneWidget);
      expect(find.text('About your stay'), findsOneWidget);
      expect(find.byIcon(Icons.more_vert_rounded), findsOneWidget);
      expect(find.byIcon(Icons.chevron_left_rounded), findsNothing);
      expect(find.text('Facilities'), findsNothing);
      expect(find.text('Hot water'), findsNothing);
      expect(find.text('Vehicle Access'), findsNothing);
      expect(find.text('Host Lives Here'), findsNothing);
      expect(find.text('Car to gate'), findsNothing);
      expect(find.text('Description (optional)'), findsOneWidget);
      expect(find.text('Skip'), findsOneWidget);
      expect(find.text('Next: Registration'), findsOneWidget);
      expect(find.byType(FormSectionCard), findsNothing);
      expect(t.takeException(), isNull);
      await obClose(t);
    });

    testWidgets('validation order: name, then type; vehicle access and host are never asked; nothing is saved', (t) async {
      final s = obSetup(null);
      await obOpen(t);
      await obTapCta(t);
      await obToastShown(t, 'Please enter your stay name');
      await t.enterText(find.byType(TextField).first, 'H');
      await obTapCta(t);
      await obToastShown(t, 'Stay name must be 2 to 80 characters');
      await t.enterText(find.byType(TextField).first, 'Himalayan Home');
      await obTapCta(t);
      await obToastShown(t, 'Please select a stay type');
      await obTapText(t, 'Homestay');
      await obTapCta(t);
      expect(obBar(2), findsOneWidget);
      expect(find.text('Registration'), findsOneWidget);
      expect(FakeStayRepo.last!.calls, isEmpty);
      expect(s.ctrl.stay.value, isNull);
      await obClose(t);
    });

    testWidgets('Skip on the empty description moves on like Next', (t) async {
      obSetup(null);
      await obOpen(t);
      await obFillAbout(t);
      await obTapText(t, 'Skip');
      expect(obBar(2), findsOneWidget);
      await obClose(t);
    });

    testWidgets('keyboard per frame on the name (320x568 @1.3): header and bar fixed, CTA rides, caret visible', (t) async {
      obSetup(null);
      await obOpen(t);
      await probePageKeyboardFrames(
        t,
        header: find.byIcon(Icons.more_vert_rounded),
        stepBar: find.byType(OnbProgressBar),
        cta: obCta,
        field: find.byType(TextField).first,
      );
      expect(obBar(1), findsOneWidget);
      await obClose(t);
    });
  });

  group('SO2b Registration', () {
    testWidgets('dropdown, number below, GSTIN optional with Skip on one page; back returns to About', (t) async {
      obSetup(null);
      await obOpen(t);
      await obFillAbout(t);
      await obTapCta(t);
      expect(find.text('Registration type *'), findsOneWidget);
      expect(find.text('GSTIN (optional)'), findsOneWidget);
      expect(find.text('Next: Location'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_left_rounded), findsOneWidget);
      await obTapCta(t);
      expect(find.text('Pick a registration type'), findsOneWidget);
      expect(find.byType(Toast3D), findsNothing);
      await t.tap(find.byIcon(Icons.chevron_left_rounded));
      await obSettle(t);
      expect(obBar(1), findsOneWidget);
      expect(find.text('Himalayan Home'), findsOneWidget);
      await obClose(t);
    });

    testWidgets('Other shows the document name; a wrong GSTIN keeps the page with the inline error', (t) async {
      obSetup(null);
      await obOpen(t);
      await obFillAbout(t);
      await obTapCta(t);
      await obTapText(t, 'Select type');
      await obTapText(t, 'Other');
      expect(find.text('Document name *'), findsOneWidget);
      await obTapText(t, 'Other');
      await obTapText(t, 'Uttarakhand Homestay registration');
      expect(find.text('Document name *'), findsNothing);
      final fields = find.byType(TextField);
      await t.enterText(fields.first, 'UK/HS/2025/0142');
      await t.enterText(fields.last, '05ABCDE1234F1Z7');
      await t.pump();
      await obTapCta(t);
      expect(find.text('Enter a valid GSTIN'), findsWidgets);
      expect(obBar(2), findsOneWidget);
      await obClose(t);
    });

    testWidgets('keyboard per frame on the number (320x568 @1.3)', (t) async {
      obSetup(null);
      await obOpen(t);
      await obFillAbout(t);
      await obTapCta(t);
      await obTapText(t, 'Select type');
      await obTapText(t, 'Uttarakhand Homestay registration');
      await probePageKeyboardFrames(
        t,
        header: find.byIcon(Icons.chevron_left_rounded),
        stepBar: find.byType(OnbProgressBar),
        cta: obCta,
        field: find.byType(TextField).first,
      );
      await obClose(t);
    });
  });

  group('SO3 Pin your stay / SO3d Stay address', () {
    testWidgets('full-screen map with search and confirm card; district resolves; address page is read-only + 500', (t) async {
      final s = obSetup(null);
      await obOpen(t, size: const Size(360, 800), textScale: 1);
      await obFillAbout(t);
      await obTapCta(t);
      await obFillRegistration(t);
      await obTapCta(t);
      expect(obBar(3), findsOneWidget);
      expect(find.text('Pin your stay'), findsOneWidget);
      expect(find.text('Search city'), findsOneWidget);
      expect(find.text('Confirm location'), findsOneWidget);
      expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
      expect(s.loc.resolves, 1);
      expect(find.text('Nainital district'), findsOneWidget);
      expect(obCtaButton(t).enabled, isTrue);
      await obTapCta(t);
      expect(obBar(4), findsOneWidget);
      expect(find.text('Stay address'), findsOneWidget);
      expect(find.text('District *'), findsOneWidget);
      expect(find.text('City / Area (optional)'), findsOneWidget);
      expect(find.text('Mallital, near Naina Devi Temple, Nainital'), findsOneWidget);
      expect(find.text('Next: Photos'), findsOneWidget);
      await t.enterText(find.byType(TextField).last, '');
      await t.pump();
      expect(obCtaButton(t).enabled, isFalse);
      await t.enterText(find.byType(TextField).last, 'Mallital');
      await t.pump();
      expect(obCtaButton(t).enabled, isTrue);
      await t.tap(find.byIcon(Icons.chevron_left_rounded));
      await obSettle(t);
      expect(find.text('Confirm location'), findsOneWidget);
      expect(s.loc.resolves, 1, reason: 'back to the map keeps the pin, no new resolve');
      expect(FakeStayRepo.last!.calls, isEmpty);
      await obClose(t);
    });

    testWidgets('no GPS: the map waits and Confirm location stays off', (t) async {
      obSetup(null, gps: false);
      await obOpen(t, size: const Size(360, 800), textScale: 1);
      await obFillAbout(t);
      await obTapCta(t);
      await obFillRegistration(t);
      await obTapCta(t);
      expect(find.text('Getting your location...'), findsOneWidget);
      expect(find.text('Waiting for your GPS location...'), findsOneWidget);
      expect(obCtaButton(t).enabled, isFalse);
      await obClose(t);
    });

    testWidgets('a closed district shows Not open here yet on the map', (t) async {
      final s = obSetup(null);
      s.loc.closed = true;
      await obOpen(t, size: const Size(360, 800), textScale: 1);
      await obFillAbout(t);
      await obTapCta(t);
      await obFillRegistration(t);
      await obTapCta(t);
      expect(find.text('Not open here yet'), findsOneWidget);
      await obClose(t);
    });

    testWidgets('map page fits 320x568 at text scale 1.3', (t) async {
      obSetup(null);
      await obOpen(t);
      await obFillAbout(t);
      await obTapCta(t);
      await obFillRegistration(t);
      await obTapCta(t);
      expect(find.text('Confirm location'), findsOneWidget);
      expect(t.takeException(), isNull);
      await obClose(t);
    });
  });

  group('multi-line boxes with the keyboard open', () {
    Future<void> boxAboveCta(WidgetTester t, Finder field) async {
      await t.showKeyboard(field);
      final h = screenHeight(t);
      await animateKeyboardInset(t, from: 0, to: (h * pageKeyboardShare).roundToDouble());
      await obSettle(t);
      final box = find.ancestor(of: field, matching: find.byType(OnbInputBox));
      expect(t.getRect(box).bottom, lessThanOrEqualTo(t.getRect(obCta).top));
      await animateKeyboardInset(t, from: (h * pageKeyboardShare).roundToDouble(), to: 0);
      FocusManager.instance.primaryFocus?.unfocus();
      await obSettle(t);
    }

    testWidgets('description and address stay whole above the button (320x568 @1.3)', (t) async {
      obSetup(null);
      await obOpen(t);
      await boxAboveCta(t, find.byType(TextField).last);
      await obFillAbout(t);
      await obTapCta(t);
      await obFillRegistration(t);
      await obTapCta(t);
      await obTapCta(t);
      expect(obBar(4), findsOneWidget);
      await boxAboveCta(t, find.byType(TextField).last);
      await obClose(t);
    });
  });

  group('SO4..SO6 resume pages', () {
    testWidgets('a resumed draft opens on Rooms (page 6) as one plain form, then Rules (page 7)', (t) async {
      obSetup(stayModel(draftJson(step1: true)));
      await obOpen(t);
      expect(obBar(6), findsOneWidget);
      expect(find.text('Add at least 1 room type.'), findsOneWidget);
      expect(find.text('Add room'), findsOneWidget);
      await obTapCta(t);
      expect(find.text('Room Type *'), findsOneWidget);
      expect(find.byType(FormSectionCard), findsNothing);
      expect(find.text('Save'), findsOneWidget);
      await obClose(t);

      obSetup(stayModel(draftJson(step1: true, rooms: true)));
      await obOpen(t);
      expect(obBar(7), findsOneWidget);
      expect(find.text('House rules'), findsOneWidget);
      expect(find.text('Cancellation *'), findsOneWidget);
      expect(find.text('Dashboard opens after submit'), findsOneWidget);
      expect(find.text('Submit'), findsOneWidget);
      expect(find.byType(StayRulesForm), findsOneWidget);
      expect(find.byType(FormSectionCard), findsNothing);
      await obClose(t);
    });

    testWidgets('back from Rooms goes to Photos (page 5) with the meter and no card', (t) async {
      obSetup(stayModel(draftJson(step1: true)));
      await obOpen(t);
      await t.tap(find.byIcon(Icons.chevron_left_rounded));
      await obSettle(t);
      expect(obBar(5), findsOneWidget);
      expect(find.text('Stay photos'), findsOneWidget);
      expect(find.text('Clear day-time photos help guests choose.'), findsOneWidget);
      expect(find.text('Next: Rooms'), findsOneWidget);
      expect(find.byType(FormSectionCard), findsNothing);
      await t.tap(find.byIcon(Icons.chevron_left_rounded));
      await obSettle(t);
      expect(obBar(4), findsOneWidget);
      await obClose(t);
    });

    testWidgets('keyboard per frame on the room price (320x568 @1.3)', (t) async {
      obSetup(stayModel(draftJson(step1: true)));
      await obOpen(t);
      await obTapCta(t);
      expect(find.byType(StayRoomsForm), findsOneWidget);
      await probePageKeyboardFrames(
        t,
        header: find.byIcon(Icons.chevron_left_rounded),
        stepBar: find.byType(OnbProgressBar),
        cta: obCta,
        field: find.byType(TextField).first,
      );
      await obClose(t);
    });
  });
}
