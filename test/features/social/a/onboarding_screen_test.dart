import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/controllers/location_controller.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/social/a/onboarding/onboarding_steps.dart';
import 'package:bakhli/features/social/a/social_strings_a.dart';
import 'package:bakhli/models/city_model.dart';
import 'package:bakhli/screens/onboarding_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import '../../../support/onboarding_walk.dart';
import '../../../support/page_keyboard_probe.dart';
import '../shared/social_test_support.dart';

// Traveller wizard (mock O8, O8b-d, O10, O10e, O10k) at the small phone with large text.
class _Loc extends LocationController {
  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  Future<CityModel?> ensureGpsCity() => Future.value(gpsCity.value);
}

final _pages = [GetPage(name: AppRoutes.main, page: () => const Scaffold(body: Text('MAIN')))];

Future<void> _open(WidgetTester t, {Size size = pageProbeSize, double scale = pageProbeTextScale}) async {
  await pumpSocial(t, const OnboardingScreen(), size: size, textScale: scale, pages: _pages);
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await settle(t);
}

Future<void> _spin(WidgetTester t, Key wheel, int items) async {
  final c = t.widget<ListWheelScrollView>(find.byKey(wheel)).controller! as FixedExtentScrollController;
  c.jumpToItem(items);
  await settle(t);
}

OnbProgressBar _bar(WidgetTester t) => t.widget<OnbProgressBar>(find.byType(OnbProgressBar));

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  setUp(() {
    Get.reset();
    putSeeker(profileCompleted: false);
  });
  tearDown(Get.reset);

  testWidgets('O8: About you, thin bar segment 3 of 4, no step text, no default gender, grey Next with the hint', (t) async {
    installServer();
    await _open(t);
    expect(find.text(SocialStringsA.aboutYou), findsOneWidget);
    expect(find.text(SocialStringsA.obYouSub), findsOneWidget);
    expect(_bar(t).count, ObLook.travellerSegments);
    expect(_bar(t).index, ObLook.segYou);
    expect(find.textContaining('Step '), findsNothing);
    expect(find.textContaining(' of '), findsNothing);
    expect(find.byKey(OnbHeader.backKey), findsNothing, reason: 'login gate: no back on step 1');
    expect(find.byKey(OnbHeader.menuKey), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsNothing, reason: 'no gender picked');
    expect(find.text('Pick your gender and birth month and year'), findsOneWidget);
    expect(find.text(SocialStringsA.birthHelp), findsOneWidget);
    expect(find.byKey(const ValueKey('ob_name')), findsNothing, reason: 'name is asked once on Fill basic details');
    expect(find.byType(OnboardingPhotoAvatar), findsNothing);
    final cta = t.widget<OnbPrimaryButton>(find.byKey(OnbBottom.buttonKey));
    expect(cta.enabled, isFalse);
    expect(t.takeException(), isNull);
    await drain(t);
  });

  testWidgets('O8b/O8c: one sheet with two wheels, Done fills the one field; O8d: under 18 keeps Next active', (t) async {
    installServer();
    await _open(t);
    await _tap(t, find.byKey(const ValueKey('ob_gender_Female')));
    await _tap(t, find.byKey(OnboardingStepYou.birthKey));
    expect(find.byType(BirthSheet), findsOneWidget);
    expect(find.byType(ListWheelScrollView), findsNWidgets(2));
    await _tap(t, find.text('February'));
    expect(t.widget<ListWheelScrollView>(find.byKey(BirthSheet.monthWheelKey)).controller, isA<FixedExtentScrollController>().having((c) => c.selectedItem, 'tapped row', 1));
    await _spin(t, BirthSheet.monthWheelKey, 11);
    await _tap(t, find.byKey(BirthSheet.doneKey));
    expect(find.byType(BirthSheet), findsNothing);
    expect(find.text('December ${DateTime.now().year - 18}'), findsOneWidget);
    final c = OnboardingWalk.controllerOf(t);
    expect((c.birthMonth.value, c.birthYear.value), (12, DateTime.now().year - 18));
    expect(find.byKey(OnbBottom.hintKey), findsNothing);
    expect(t.widget<OnbPrimaryButton>(find.byKey(OnbBottom.buttonKey)).enabled, isTrue);
    expect(t.takeException(), isNull);
    await drain(t);
  });

  testWidgets('the birth sheet closed without Done changes nothing; it opens again on the saved value', (t) async {
    installServer();
    await _open(t);
    await _tap(t, find.byKey(OnboardingStepYou.birthKey));
    await _spin(t, BirthSheet.monthWheelKey, 4);
    await t.binding.handlePopRoute();
    await settle(t);
    final c = OnboardingWalk.controllerOf(t);
    expect((c.birthMonth.value, c.birthYear.value), (null, null));
    c.birthMonth.value = 3;
    c.birthYear.value = 1995;
    await settle(t);
    await _tap(t, find.byKey(OnboardingStepYou.birthKey));
    await _tap(t, find.byKey(BirthSheet.doneKey));
    expect((c.birthMonth.value, c.birthYear.value), (3, 1995));
    expect(t.takeException(), isNull);
    await drain(t);
  });

  testWidgets('O10: Your profile is segment 4 of 4 with back + menu; Finish waits for About and lands on main', (t) async {
    final server = installServer();
    server.on('PUT', '/social/me/onboarding', myProfileJson());
    await _open(t);
    await OnboardingWalk.toFinish(t);
    expect(find.text(SocialStringsA.obProfileTitle), findsOneWidget);
    expect(find.text(SocialStringsA.obProfileSub), findsOneWidget);
    expect(_bar(t).index, ObLook.segProfile);
    expect(find.byKey(OnbHeader.backKey), findsOneWidget);
    expect(find.byKey(OnbHeader.menuKey), findsOneWidget);
    expect(find.text(SocialStringsA.finish), findsOneWidget);
    expect(find.text(SocialStringsA.howOthersSee), findsNothing, reason: 'taste pass: preview removed');
    expect(find.textContaining('Places'), findsNothing);
    expect(find.textContaining('Interests'), findsNothing);
    expect(find.text('38/150'), findsOneWidget);
    await _tap(t, OnboardingWalk.finish);
    final body = server.calls('PUT', '/social/me/onboarding').single.data as Map;
    expect(body.keys.toSet().intersection({'interests', 'skills', 'name'}), isEmpty);
    expect(find.text('MAIN'), findsOneWidget);
    await drain(t);
  });

  testWidgets('O10: short About shows the 20 character line and the hint; back returns to O8 with the picks kept', (t) async {
    installServer();
    await _open(t);
    await OnboardingWalk.toFinish(t);
    final c = OnboardingWalk.controllerOf(t);
    c.about.value = '';
    await settle(t);
    expect(find.text(SocialStringsA.aboutMin), findsOneWidget);
    expect(find.text(SocialStringsA.writeAbout), findsOneWidget);
    await _tap(t, find.byKey(OnbHeader.backKey));
    expect(find.text(SocialStringsA.obYouSub), findsOneWidget);
    expect(c.gender.value, SocialStringsA.male);
    await drain(t);
  });

  testWidgets('O10: home city from GPS shows Skip; Skip clears it and the pill shows the hint', (t) async {
    installServer();
    final loc = Get.put<LocationController>(_Loc());
    loc.gpsCityDistrict.value = DistrictModel(id: 'd1', name: 'Nainital', stateName: 'Uttarakhand');
    loc.gpsCity.value = CityModel(id: 'c1', districtId: 'd1', name: 'Haldwani');
    await _open(t);
    await OnboardingWalk.toFinish(t);
    expect(find.text('Haldwani'), findsOneWidget);
    expect(find.text('Uttarakhand'), findsOneWidget);
    await _tap(t, find.byKey(OnboardingStepAbout.homeSkipKey));
    expect(find.text('Haldwani'), findsNothing);
    expect(find.text('Uttarakhand'), findsNothing);
    expect(find.text(SocialStringsA.addHomeCity), findsOneWidget);
    expect(find.byKey(OnboardingStepAbout.homeSkipKey), findsNothing);
    await drain(t);
  });

  testWidgets('O10e: the server Under18 refusal is shown and the user stays', (t) async {
    final server = installServer();
    server.refuse('PUT', '/social/me/onboarding', status: 400, type: 'Under18', message: 'Bakhli is for people who are 18 or over.');
    await _open(t);
    await OnboardingWalk.toFinish(t);
    await _tap(t, OnboardingWalk.finish);
    expect(find.text('Bakhli is for people who are 18 or over.'), findsOneWidget);
    expect(find.text(SocialStringsA.obProfileTitle), findsOneWidget);
    await drain(t);
  });

  testWidgets('O10k: About keyboard, every frame: top row and bar fixed, only the CTA rides, caret visible (320x568, 1.3)', (t) async {
    installServer();
    await _open(t);
    await OnboardingWalk.toFinish(t);
    await probePageKeyboardFrames(
      t,
      header: find.byKey(OnbHeader.menuKey),
      stepBar: find.byType(OnbProgressBar),
      cta: find.byKey(OnbBottom.buttonKey),
      field: find.byKey(const ValueKey('ob_about')),
    );
    await drain(t);
  });

  testWidgets('O8: keyboard closed on a pick-only step: the probe still holds the top fixed', (t) async {
    installServer();
    await _open(t);
    await probePageKeyboardFrames(
      t,
      header: find.byKey(OnbHeader.menuKey),
      stepBar: find.byType(OnbProgressBar),
      cta: find.byKey(OnbBottom.buttonKey),
    );
    await drain(t);
  });

  for (final size in const [Size(320, 568), Size(360, 640), Size(600, 960)]) {
    testWidgets('no overflow on both steps at ${size.width.toInt()}x${size.height.toInt()} text 1.3', (t) async {
      installServer();
      await _open(t, size: size);
      expect(t.takeException(), isNull);
      await OnboardingWalk.toFinish(t);
      expect(t.takeException(), isNull);
      await drain(t);
    });
  }
}
