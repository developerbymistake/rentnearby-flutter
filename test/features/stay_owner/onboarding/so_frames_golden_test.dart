import 'package:bakhli/features/owner_core/data/owner_cache.dart';
import 'package:bakhli/features/owner_core/plan/plan_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/owner_fakes.dart';
import '../core/stay_onboarding_v2_kit.dart';
import '../core/stay_setup_fixtures.dart';

// One golden per Stay Owner onboarding frame of F:/Dhasu/Mode/onboarding_flow_mock.html, named after the frame ids,
// at the mock phone width. Rendered with --update-goldens --dart-define=UI_SCALE=approved, then compared with the mock.
const _size = Size(392, 780);

Future<void> _shot(WidgetTester t, String frame) async {
  await obSettle(t);
  await expectLater(find.byType(GetMaterialApp), matchesGoldenFile('goldens/$frame.png'));
}

Future<void> _toRegistration(WidgetTester t) async {
  await obFillAbout(t);
  await obTapCta(t);
}

Future<void> _toMap(WidgetTester t) async {
  await _toRegistration(t);
  await obFillRegistration(t);
  await obTapCta(t);
}

void main() {
  setUpAll(() => initTestStorage('so_frames_golden_test'));
  setUp(OwnerCache.clearAll);
  tearDown(() {
    PlanGate.debugPlan = null;
    obTearDown();
    resetOwnerTestState();
  });

  testWidgets('SO2a', (t) async {
    obSetup(null);
    await obOpen(t, size: _size, textScale: 1);
    await _shot(t, 'SO2a');
    await obClose(t);
  });

  testWidgets('SO2m', (t) async {
    obSetup(null);
    await obOpen(t, size: _size, textScale: 1);
    await t.tap(find.byIcon(Icons.more_vert_rounded));
    await _shot(t, 'SO2m');
    await obClose(t);
  });

  testWidgets('SO2b', (t) async {
    obSetup(null);
    await obOpen(t, size: _size, textScale: 1);
    await _toRegistration(t);
    await obFillRegistration(t);
    await _shot(t, 'SO2b');
    await obClose(t);
  });

  testWidgets('SO2bd', (t) async {
    obSetup(null);
    await obOpen(t, size: _size, textScale: 1);
    await _toRegistration(t);
    await t.tap(find.text('Select type'));
    await _shot(t, 'SO2bd');
    await obClose(t);
  });

  testWidgets('SO2bo', (t) async {
    obSetup(null);
    await obOpen(t, size: _size, textScale: 1);
    await _toRegistration(t);
    await obTapText(t, 'Select type');
    await obTapText(t, 'Other');
    await _shot(t, 'SO2bo');
    await obClose(t);
  });

  testWidgets('SO2be', (t) async {
    obSetup(null);
    await obOpen(t, size: _size, textScale: 1);
    await _toRegistration(t);
    await obTapText(t, 'Select type');
    await obTapText(t, 'Udyam (MSME)');
    await t.enterText(find.byType(TextField).first, 'UDYAM-UK-5-12');
    await _shot(t, 'SO2be');
    await obClose(t);
  });

  testWidgets('SO2bge', (t) async {
    obSetup(null);
    await obOpen(t, size: _size, textScale: 1);
    await _toRegistration(t);
    await obFillRegistration(t);
    await t.enterText(find.byType(TextField).last, '05ABCDE1234F1Z7');
    await _shot(t, 'SO2bge');
    await obClose(t);
  });

  testWidgets('SO3', (t) async {
    obSetup(null);
    await obOpen(t, size: _size, textScale: 1);
    await _toMap(t);
    await _shot(t, 'SO3');
    await obClose(t);
  });

  testWidgets('SO3g', (t) async {
    obSetup(null, gps: false);
    await obOpen(t, size: _size, textScale: 1);
    await _toMap(t);
    await _shot(t, 'SO3g');
    await obClose(t);
  });

  testWidgets('SO3c', (t) async {
    final s = obSetup(null);
    s.loc.closed = true;
    await obOpen(t, size: _size, textScale: 1);
    await _toMap(t);
    await _shot(t, 'SO3c');
    await obClose(t);
  });

  testWidgets('SO3d', (t) async {
    obSetup(null);
    await obOpen(t, size: _size, textScale: 1);
    await _toMap(t);
    await obTapCta(t);
    await _shot(t, 'SO3d');
    await obClose(t);
  });

  testWidgets('SO3de', (t) async {
    obSetup(null);
    await obOpen(t, size: _size, textScale: 1);
    await _toMap(t);
    await obTapCta(t);
    await t.enterText(find.byType(TextField).last, '');
    await _shot(t, 'SO3de');
    await obClose(t);
  });

  testWidgets('SO4', (t) async {
    obSetup(null);
    await obOpen(t, size: _size, textScale: 1);
    await _toMap(t);
    await obTapCta(t);
    await obTapCta(t);
    await _shot(t, 'SO4');
    await obClose(t);
  });

  testWidgets('SO5a', (t) async {
    obSetup(stayModel(draftJson(step1: true)));
    await obOpen(t, size: _size, textScale: 1);
    await _shot(t, 'SO5a');
    await obClose(t);
  });

  testWidgets('SO5', (t) async {
    obSetup(stayModel(draftJson(step1: true)));
    await obOpen(t, size: _size, textScale: 1);
    await obTapCta(t);
    await _shot(t, 'SO5');
    await obClose(t);
  });

  testWidgets('SO5b', (t) async {
    obSetup(stayModel(draftJson(step1: true, roomCount: 1)));
    await obOpen(t, size: _size, textScale: 1);
    await t.tap(find.byIcon(Icons.chevron_left_rounded));
    await _shot(t, 'SO5b');
    await obClose(t);
  });

  testWidgets('SO5c', (t) async {
    obSetup(stayModel(draftJson(step1: true, roomCount: 2)));
    await obOpen(t, size: _size, textScale: 1);
    await t.tap(find.byIcon(Icons.chevron_left_rounded));
    await _shot(t, 'SO5c');
    await obClose(t);
  });

  testWidgets('SO6', (t) async {
    obSetup(stayModel(draftJson(step1: true, rooms: true)));
    await obOpen(t, size: _size, textScale: 1);
    await _shot(t, 'SO6');
    await obClose(t);
  });
}
