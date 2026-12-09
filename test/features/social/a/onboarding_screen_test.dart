import 'dart:io';

import 'package:bakhli/config/user_photos_strings.dart';
import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/config/error_messages.dart';
import 'package:bakhli/controllers/location_controller.dart';
import 'package:bakhli/controllers/user_photos_controller.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/social/a/onboarding/onboarding_controller.dart';
import 'package:bakhli/features/social/a/onboarding/onboarding_languages.dart';
import 'package:bakhli/features/social/a/onboarding/onboarding_steps.dart';
import 'package:bakhli/features/social/a/photos/photos_strings.dart';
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

Future<void> _open(WidgetTester t, {Size size = pageProbeSize, double scale = pageProbeTextScale,
  UserPhotosController? photos,
}) async {
  await pumpSocial(t,
    OnboardingScreen(photos: photos), size: size, textScale: scale, pages: _pages);
}

final _sentPlans = <List<Map<String, String>>>[];
Object? _sendError;
Directory? _tmp;

UserPhotosController _photos() {
  _sentPlans.clear();
  _sendError = null;
  return UserPhotosController(
    fetch: () async => [
      for (
        var i = 0;
        i < (_sentPlans.isEmpty ? 0 : _sentPlans.last.length);
        i++
      )
        PhotoItem(id: 'p$i', url: 'https://x/$i.jpg'),
    ],
    send: (plan, files, onProgress) async {
      if (_sendError != null) throw _sendError!;
      _sentPlans.add(plan);
      return {
        'data': {
          'id': 'me',
          'phoneNumber': '9897012345',
          'createdAt': '2026-11-22T10:00:00Z',
          'role': 'SEEKER',
          'roleConfirmed': true,
          'profileCompleted': false,
        },
      };
    },
  );
}

var _fileSeq = 0;

List<String> _files(int n) {
  _tmp ??= Directory.systemTemp.createTempSync('ob_screen_photos');
  return [
    for (var i = 0; i < n; i++)
      (File(
        '${_tmp!.path}/s${_fileSeq++}.jpg',
      )..writeAsBytesSync([_fileSeq, 2, 3])).path,
  ];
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

  testWidgets('O8: Your basics, thin bar segment 3 of 5, no step text, no default gender, grey Next with the hint', (t) async {
    installServer();
    await _open(t);
    expect(find.text(SocialStringsA.obBasicsTitle), findsOneWidget);
    expect(find.text(SocialStringsA.obYouSub), findsOneWidget);
    expect(_bar(t).count, ObLook.travellerSegments);
    expect(_bar(t).index, ObLook.segYou);
    expect(find.textContaining('Step '), findsNothing);
    expect(find.text(SocialStringsA.languagesNeeded), findsOneWidget);
    expect(find.byKey(OnbHeader.backKey), findsNothing, reason: 'login gate: no back on step 1');
    expect(find.byKey(OnbHeader.menuKey), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsNothing, reason: 'no gender picked');
    expect(find.text('Add your gender, your birth month and year, and a language'), findsOneWidget);
    expect(find.text('Only to check your age. It is never shown.'),
        findsOneWidget,
      );
      expect(
        SocialStringsA.birthHelp,
        'Only to check your age. It is never shown.',
      );
    expect(find.byKey(const ValueKey('ob_name')), findsNothing, reason: 'name is asked once on Fill basic details',
      );
    final cta = t.widget<OnbPrimaryButton>(find.byKey(OnbBottom.buttonKey));
    expect(cta.enabled, isFalse);
    expect(t.takeException(), isNull);
      await drain(t);
    },
  );

  testWidgets(
    'Languages: one field opens a sheet of 13, 5 at most, Done shows chips under the field with the count',
    (t) async {
      installServer();
      await _open(t);
      await _tap(t, find.byKey(OnboardingStepYou.languagesKey));
      expect(find.byType(LanguagesSheet), findsOneWidget);
      expect(find.text(SocialStringsA.languagesPick(0, 5)), findsOneWidget);
      for (final l in SocialLanguages.all) {
        expect(find.byKey(LanguagesSheet.chipKey(l)), findsOneWidget);
      }
      for (final l in [
        'Tamil',
        'Hindi',
        'English',
        'Odia',
        'Nepali',
        'Punjabi',
      ]) {
        await _tap(t, find.byKey(LanguagesSheet.chipKey(l)));
      }
      expect(
        find.text(SocialStringsA.languagesPick(5, 5)),
        findsOneWidget,
        reason: 'the sixth tap is ignored',
      );
      await _tap(t, find.byKey(LanguagesSheet.chipKey('Odia')));
      await _tap(t, find.byKey(LanguagesSheet.chipKey('Punjabi')));
      await _tap(t, find.byKey(LanguagesSheet.doneKey));
      expect(find.byType(LanguagesSheet), findsNothing);
      final c = OnboardingWalk.controllerOf(t);
      expect(c.languages.toList(), [
        'Hindi',
        'English',
        'Punjabi',
        'Tamil',
        'Nepali',
      ]);
      expect(find.text(SocialStringsA.languagesCount(5, 5)), findsOneWidget);
      expect(find.text(SocialStringsA.languagesNeeded), findsNothing);
      expect(
        find.text(SocialStringsA.languagesPrompt),
        findsOneWidget,
        reason: 'the field keeps its prompt',
      );
      expect(t.takeException(), isNull);
      await drain(t);
    },
  );

  testWidgets(
    'Languages sheet closed without Done changes nothing; Next stays off until one is chosen',
    (t) async {
      installServer();
      await _open(t);
      final c = OnboardingWalk.controllerOf(t);
      c.gender.value = SocialStringsA.male;
      c.birthMonth.value = 1;
      c.birthYear.value = DateTime.now().year - 18;
      await settle(t);
      expect(
        t.widget<OnbPrimaryButton>(find.byKey(OnbBottom.buttonKey)).enabled,
        isFalse,
      );
      await _tap(t, find.byKey(OnboardingStepYou.languagesKey));
      await _tap(t, find.byKey(LanguagesSheet.chipKey('Hindi')));
      await t.binding.handlePopRoute();
      await settle(t);
      expect(c.languages, isEmpty);
      await _tap(t, find.byKey(OnboardingStepYou.languagesKey));
      await _tap(t, find.byKey(LanguagesSheet.chipKey('Hindi')));
      await _tap(t, find.byKey(LanguagesSheet.doneKey));
      expect(
        t.widget<OnbPrimaryButton>(find.byKey(OnbBottom.buttonKey)).enabled,
        isTrue,
      );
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
      c.setLanguages(['Hindi']);
      await settle(t);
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

  testWidgets('O10: Your profile is segment 4 of 5 with back + menu; Next waits for About and opens Add your photos', (t) async {
    final server = installServer();
    await _open(t);
    await OnboardingWalk.toFinish(t);
    expect(find.text(SocialStringsA.obProfileTitle), findsOneWidget);
    expect(find.text(SocialStringsA.obProfileSub), findsOneWidget);
    expect(_bar(t).index, ObLook.segProfile);
    expect(find.byKey(OnbHeader.backKey), findsOneWidget);
    expect(find.byKey(OnbHeader.menuKey), findsOneWidget);
    expect(find.text(SocialStringsA.finish), findsNothing);
      expect(find.text(SocialStringsA.next), findsOneWidget);
    expect(find.text(SocialStringsA.howOthersSee), findsNothing, reason: 'taste pass: preview removed');
    expect(find.textContaining('Places'), findsNothing);
    expect(find.textContaining('Interests'), findsNothing);
    expect(find.text('38/150'), findsOneWidget);
    await _tap(t, OnboardingWalk.finish);
      expect(find.text(PhotosStrings.onboardTitle), findsOneWidget);
      expect(_bar(t).index, ObLook.segPhotos);
      expect(
        server.calls('PUT', '/social/me/onboarding'),
        isEmpty,
        reason: 'the profile is saved only after the photos',
      );
      await drain(t);
    },
  );

  testWidgets(
    'Add your photos: Upload photos is off below 2 photos, on at 2, then the profile is saved and main opens',
    (t) async {
      final server = installServer();
      server.on('PUT', '/social/me/onboarding', myProfileJson());
      final photos = _photos();
      await _open(t, photos: photos);
      await OnboardingWalk.toFinish(t);
      await _tap(t, OnboardingWalk.finish);
      expect(find.text(PhotosStrings.uploadButton), findsOneWidget);
      expect(find.byKey(OnbBottom.hintKey), findsOneWidget);
      expect(
        t.widget<OnbPrimaryButton>(OnboardingWalk.finish).enabled,
        isFalse,
      );
      photos.add(_files(1));
      await settle(t);
      expect(
        t.widget<OnbPrimaryButton>(OnboardingWalk.finish).enabled,
        isFalse,
      );
      photos.add(_files(1));
      await settle(t);
      expect(t.widget<OnbPrimaryButton>(OnboardingWalk.finish).enabled, isTrue);
      await _tap(t, OnboardingWalk.finish);
      expect(_sentPlans, hasLength(1));
      final body = server.calls('PUT', '/social/me/onboarding').single.data as Map;
    expect(body.keys.toSet().intersection({'interests', 'skills', 'name'}), isEmpty,
      );
      expect(find.text('MAIN'), findsOneWidget);
      await drain(t);
    },
  );

  testWidgets(
    'Add your photos: a failed upload shows Try again and the red line, no profile saved; Try again succeeds',
    (t) async {
      final server = installServer();
      server.on('PUT', '/social/me/onboarding', myProfileJson());
      final photos = _photos();
      await _open(t, photos: photos);
      await OnboardingWalk.toFinish(t);
      await _tap(t, OnboardingWalk.finish);
      photos.add(_files(2));
      await settle(t);
      _sendError = const AppError(kind: ErrorKind.offline);
      await _tap(t, OnboardingWalk.finish);
      expect(find.text(PhotosStrings.tryAgain), findsOneWidget);
      expect(find.text(UserPhotosStrings.uploadFailed), findsOneWidget);
      expect(server.calls('PUT', '/social/me/onboarding'), isEmpty);
      _sendError = null;
      await _tap(t, OnboardingWalk.finish);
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
    final photos = _photos();
    await _open(t, photos: photos);
    await OnboardingWalk.toFinish(t);
    await _tap(t, OnboardingWalk.finish);
    photos.add(_files(2));
    await settle(t);
    await _tap(t, OnboardingWalk.finish);
    expect(find.text('Bakhli is for people who are 18 or over.'), findsOneWidget);
    expect(find.text(PhotosStrings.onboardTitle), findsOneWidget);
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
    testWidgets('no overflow on all three steps at ${size.width.toInt()}x${size.height.toInt()} text 1.3', (t) async {
      installServer();
      await _open(t, size: size);
      expect(t.takeException(), isNull);
      await OnboardingWalk.toFinish(t);
      expect(t.takeException(), isNull);
      await _tap(t, OnboardingWalk.finish);
        expect(find.text(PhotosStrings.onboardTitle), findsOneWidget);
        expect(t.takeException(), isNull);
        await drain(t);
    });
  }
}
