import 'package:bakhli/controllers/location_controller.dart';
import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/social/a/edit/edit_profile_screen.dart';
import 'package:bakhli/features/social/a/edit/edit_profile_sheets.dart';
import 'package:bakhli/features/social/a/onboarding/onboarding_controller.dart';
import 'package:bakhli/features/social/a/onboarding/onboarding_languages.dart';
import 'package:bakhli/features/social/a/photos/photos_strings.dart';
import 'package:bakhli/features/social/a/profile/profile_strings.dart';
import 'package:bakhli/features/social/a/social_strings_a.dart';
import 'package:bakhli/features/social/shared/social_formats.dart';
import 'package:bakhli/features/social/shared/social_me_controller.dart';
import 'package:bakhli/models/city_model.dart';
import 'package:bakhli/widgets/location_switch_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import '../../../support/five_sizes.dart';
import '../../../support/keyboard_probe.dart';
import '../shared/social_test_support.dart';

class _Loc extends LocationController {
  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  Future<List<CityModel>> loadCitiesForDistrict(String districtId, {bool forceRefresh = false}) => Future.value([
        for (final n in ['Bhimtal', 'Haldwani']) CityModel(id: n, districtId: districtId, name: n, latitude: 29.3, longitude: 79.5),
      ]);

  @override
  Future<List<DistrictModel>> loadAllDistricts({bool forceRefresh = false}) => Future.value([DistrictModel(id: 'nt', name: 'Nainital', stateName: 'Uttarakhand')]);
}

GradientPillButton _save(WidgetTester t) => t.widget<GradientPillButton>(find.byKey(EditProfileScreen.saveKey));

Finder _percent(int p) => find.descendant(of: find.byKey(EditProfileScreen.ringKey), matching: find.text(ProfileStrings.completeLabel(p)));

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  setUp(() {
    Get.reset();
    putSeeker();
  });
  tearDown(Get.reset);

  Map<String, dynamic> validProfile({String about = 'Hills over beaches. Chai at every stop.', List<String> skills = const ['Photographer', 'Driver'], String? home = 'Dehradun'}) => {
        ...myProfileJson(),
        'about': about,
        'skills': skills,
        'homeCity': home,
        'interests': ['Mountains', 'Treks', 'Food'],
      };

  Future<SocialFakeServer> open(WidgetTester t, {Map<String, dynamic>? profile, Size size = const Size(392, 2000), double scale = 1.0}) async {
    final server = installServer();
    server.on('GET', '/social/me', socialMeJson(profile: profile ?? validProfile()));
    Get.put(SocialMeController(), permanent: true);
    await pumpSocial(t, const EditProfileScreen(), size: size, textScale: scale);
    return server;
  }

  testWidgets('P3: blue top, then Name, Gender (locked), Home city, About, Interests, Skills; Save off', (t) async {
    await open(t);
    expect(find.byKey(EditProfileScreen.coverKey), findsOneWidget);
    expect(find.byKey(EditProfileScreen.changePhotoKey), findsOneWidget);
    for (final k in [EditProfileScreen.nameKey, EditProfileScreen.genderKey, EditProfileScreen.homeKey, EditProfileScreen.aboutKey, EditProfileScreen.interestsKey, EditProfileScreen.skillsKey]) {
      expect(find.byKey(k), findsOneWidget);
    }
    expect(find.descendant(of: find.byKey(EditProfileScreen.genderKey), matching: find.byIcon(Icons.lock_rounded)), findsOneWidget);
    expect(find.byKey(EditProfileScreen.ringKey), findsOneWidget);
    expect(find.byKey(EditRow.addKey), findsNothing);
    expect(find.text('Mountains'), findsOneWidget);
    expect(find.text(ProfileStrings.suggested), findsOneWidget);
    expect(_save(t).enabled, isFalse);
    await drain(t);
  });

  testWidgets('P3: missing fields show the dashed add row and their +% pill', (t) async {
    await open(t, profile: validProfile(about: '', skills: const [], home: null));
    expect(find.descendant(of: find.byKey(EditProfileScreen.homeKey), matching: find.text(ProfileStrings.plusPct(10))), findsOneWidget);
    expect(find.descendant(of: find.byKey(EditProfileScreen.aboutKey), matching: find.text(ProfileStrings.plusPct(25))), findsOneWidget);
    expect(find.descendant(of: find.byKey(EditProfileScreen.skillsKey), matching: find.text(ProfileStrings.plusPct(10))), findsOneWidget);
    expect(find.descendant(of: find.byKey(EditProfileScreen.interestsKey), matching: find.byKey(EditRow.addKey)), findsNothing);
    expect(find.text(ProfileStrings.addHomeCity), findsOneWidget);
    expect(find.text('+ ${ProfileStrings.aboutHint}'), findsOneWidget);
    expect(find.text('+ ${ProfileStrings.addSkills}'), findsOneWidget);
    expect(find.byKey(EditRow.addKey), findsNWidgets(2));
    expect(find.text(ProfileStrings.homeCityNote), findsOneWidget);
    await drain(t);
  });

  testWidgets('About sheet: typing enables Save; Save sends only the changed field; the completion bar grows', (t) async {
    final server = await open(t, profile: validProfile(about: ''));
    expect(_percent(50), findsOneWidget);
    await t.tap(find.byKey(EditProfileScreen.aboutKey));
    await settle(t);
    expect(find.byKey(EditProfileSheets.aboutSheetKey), findsOneWidget);
    await t.enterText(find.byKey(EditProfileSheets.aboutFieldKey), 'Weekend trekker and cook.');
    await t.tap(find.byKey(EditProfileSheets.doneKey));
    await settle(t);
    expect(_percent(75), findsOneWidget);
    expect(_save(t).enabled, isTrue);
    server.on('PUT', '/social/me/profile', {...validProfile(), 'about': 'Weekend trekker and cook.'});
    await t.tap(find.byKey(EditProfileScreen.saveKey));
    await settle(t);
    expect(server.calls('PUT', '/social/me/profile').single.data, {'about': 'Weekend trekker and cook.'});
    expect(find.text(ProfileStrings.saved), findsOneWidget);
    await drain(t);
  });

  testWidgets('APP-16: Languages row shows chips and a note; a new pick saves as one change; none blocks Save',
    (t) async {
      final server = await open(t);
      expect(find.byKey(EditProfileScreen.languagesKey), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(EditProfileScreen.languagesKey),
          matching: find.text('Hindi'),
        ),
        findsOneWidget,
      );
      expect(find.text(SocialStringsA.languagesShown), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(EditProfileScreen.languagesKey),
          matching: find.text(ProfileStrings.plusPct(10)),
        ),
        findsNothing,
        reason: 'no completion weight',
      );
      await t.tap(find.byKey(EditProfileScreen.languagesKey));
      await settle(t);
      await t.tap(find.byKey(LanguagesSheet.chipKey('Tamil')));
      await settle(t);
      await t.tap(find.byKey(LanguagesSheet.doneKey));
      await settle(t);
      expect(_save(t).enabled, isTrue);
      server.on('PUT', '/social/me/profile', {
        ...validProfile(),
        'languages': ['Hindi', 'English', 'Tamil'],
      });
      await t.tap(find.byKey(EditProfileScreen.saveKey));
      await settle(t);
      expect(server.calls('PUT', '/social/me/profile').single.data, {
        'languages': ['Hindi', 'English', 'Tamil'],
      });
      await drain(t);
    },
  );

  testWidgets(
    'APP-16: a profile with no language shows the dashed add row and can still save its other edits',
    (t) async {
      await open(t, profile: {...validProfile(), 'languages': <String>[]});
      expect(
        find.descendant(
          of: find.byKey(EditProfileScreen.languagesKey),
          matching: find.byKey(EditRow.addKey),
        ),
        findsOneWidget,
      );
      expect(find.text('+ ${SocialStringsA.languagesPrompt}'), findsOneWidget);
      await t.tap(find.byKey(EditProfileScreen.aboutKey));
      await settle(t);
      await t.enterText(
        find.byKey(EditProfileSheets.aboutFieldKey),
        'Weekend trekker and cook.',
      );
      await t.tap(find.byKey(EditProfileSheets.doneKey));
      await settle(t);
      expect(
        _save(t).enabled,
        isTrue,
        reason:
            'an older profile saves other edits; the server only checks a languages field that is sent',
      );
      await t.tap(find.byKey(EditProfileScreen.languagesKey));
      await settle(t);
      await t.tap(find.byKey(LanguagesSheet.chipKey('Odia')));
      await settle(t);
      await t.tap(find.byKey(LanguagesSheet.doneKey));
      await settle(t);
      expect(_save(t).enabled, isTrue);
      await drain(t);
    },
  );

  testWidgets('a new profile without About and languages can save another edit; neither is starred or asks to pick', (t) async {
    await open(t, profile: {...validProfile(about: ''), 'languages': <String>[]});
    for (final k in [EditProfileScreen.aboutKey, EditProfileScreen.languagesKey]) {
      expect(find.descendant(of: find.byKey(k), matching: find.textContaining('*', findRichText: true)), findsNothing);
    }
    expect(find.text(SocialStringsA.languagesNeeded), findsNothing);
    await t.tap(find.byKey(EditProfileScreen.interestsKey));
    await settle(t);
    await t.tap(find.text('Food').last);
    await settle(t);
    await t.tap(find.byKey(EditProfileSheets.doneKey));
    await settle(t);
    expect(_save(t).enabled, isTrue);
    await drain(t);
  });

  testWidgets('Languages sheet: 13 chips, the sixth is ignored, closing without Done changes nothing', (t) async {
    await open(t, profile: {...validProfile(), 'languages': <String>[]});
    await t.tap(find.byKey(EditProfileScreen.languagesKey));
    await settle(t);
    for (final l in SocialLanguages.all) {
      expect(find.byKey(LanguagesSheet.chipKey(l)), findsOneWidget);
    }
    for (final l in ['Tamil', 'Hindi', 'English', 'Odia', 'Nepali', 'Punjabi']) {
      await t.tap(find.byKey(LanguagesSheet.chipKey(l)));
      await settle(t);
    }
    expect(find.text(SocialStringsA.languagesPick(5, 5)), findsOneWidget);
    await t.binding.handlePopRoute();
    await settle(t);
    expect(_save(t).enabled, isFalse);
    await drain(t);
  });

  testWidgets('Languages sheet: Done closes it, shows the chips and saves them in catalog order', (t) async {
    const ordered = ['Hindi', 'English', 'Punjabi', 'Tamil', 'Nepali'];
    final server = await open(t, profile: {...validProfile(), 'languages': <String>[]});
    await t.tap(find.byKey(EditProfileScreen.languagesKey));
    await settle(t);
    for (final l in ['Tamil', 'Hindi', 'English', 'Punjabi', 'Nepali']) {
      await t.tap(find.byKey(LanguagesSheet.chipKey(l)));
      await settle(t);
    }
    await t.tap(find.byKey(LanguagesSheet.doneKey));
    await settle(t);
    expect(find.byType(LanguagesSheet), findsNothing);
    for (final l in ordered) {
      expect(find.descendant(of: find.byKey(EditProfileScreen.languagesKey), matching: find.text(l)), findsOneWidget);
    }
    server.on('PUT', '/social/me/profile', {...validProfile(), 'languages': ordered});
    await t.tap(find.byKey(EditProfileScreen.saveKey));
    await settle(t);
    expect(server.calls('PUT', '/social/me/profile').single.data, {'languages': ordered});
    await drain(t);
  });

  testWidgets('About under 20 characters says so and cannot be saved', (t) async {
    await open(t, profile: validProfile(about: ''));
    await t.tap(find.byKey(EditProfileScreen.aboutKey));
    await settle(t);
    await t.enterText(find.byKey(EditProfileSheets.aboutFieldKey), 'Too short');
    await t.pump();
    expect(find.textContaining(SocialStringsA.aboutMin), findsOneWidget);
    await t.tap(find.byKey(EditProfileSheets.doneKey));
    await settle(t);
    expect(_save(t).enabled, isFalse);
    await drain(t);
  });

  testWidgets(
    'Home city row opens the city sheet; a pick sets city + state as one change', (t) async {
    final loc = Get.put<LocationController>(_Loc());
    loc.selectedDistrict.value = DistrictModel(id: 'nt', name: 'Nainital', stateName: 'Uttarakhand');
    final server = await open(t);
    await t.tap(find.byKey(EditProfileScreen.homeKey));
    await settle(t);
    expect(find.byType(LocationSwitchSheet), findsOneWidget);
    await t.tap(find.text('Haldwani'));
    await settle(t);
    expect(find.text('Haldwani, Uttarakhand'), findsOneWidget);
    server.on('PUT', '/social/me/profile', {...validProfile(), 'homeCity': 'Haldwani'});
    await t.tap(find.byKey(EditProfileScreen.saveKey));
    await settle(t);
    expect(server.calls('PUT', '/social/me/profile').single.data, {'homeCityName': 'Haldwani', 'homeStateName': 'Uttarakhand'});
    await drain(t);
  });

  testWidgets('Interests sheet: dropping under 2 keeps Save off (the existing rule)', (t) async {
    await open(t);
    await t.tap(find.byKey(EditProfileScreen.interestsKey));
    await settle(t);
    await t.tap(find.byKey(const ValueKey('edit_interest_Mountains')));
    await t.tap(find.byKey(const ValueKey('edit_interest_Treks')));
    await t.tap(find.byKey(EditProfileSheets.doneKey));
    await settle(t);
    expect(_save(t).enabled, isFalse);
    await drain(t);
  });

  testWidgets('a locked name shows the next date instead of opening the sheet', (t) async {
    final until = DateTime.now().toUtc().add(const Duration(days: 5));
    await open(t, profile: {...validProfile(), 'nameChangeAllowedAt': until.toIso8601String()});
    await t.tap(find.byKey(EditProfileScreen.nameKey));
    await settle(t);
    expect(find.byKey(EditProfileSheets.nameSheetKey), findsNothing);
    expect(find.text(SocialStringsA.nameAgainOn(SocialFormats.dayMonth(until))), findsOneWidget);
    await drain(t);
  });

  testWidgets('Photos row shows the count; circle, Change photo and the row open Your photos; no Remove link', (t) async {
    final server = installServer();
    server.on('GET', '/social/me', socialMeJson(profile: validProfile()));
    server.on('GET', '/users/me/photos', [
        {'id': 'a', 'position': 1, 'url': 'https://x/a.jpg'},
        {'id': 'b', 'position': 2, 'url': 'https://x/b.jpg'},
      ]);
    Get.put(SocialMeController(), permanent: true);
    await pumpSocial(t, const EditProfileScreen(), size: const Size(392, 2000),
        pages: [
          GetPage(
            name: AppRoutes.yourPhotos,
            page: () => const Scaffold(body: Text('photos page')),
          ),
        ],
      );
      expect(
        find.descendant(
          of: find.byKey(EditProfileScreen.photosKey),
          matching: find.text(PhotosStrings.rowValue(2)),
        ),
        findsOneWidget,
      );
      expect(find.text('Remove'), findsNothing);
      for (final tap in [
        find.byKey(EditProfileScreen.changePhotoKey),
        find.byKey(EditProfileScreen.photosKey),
      ]) {
        await t.tap(tap);
    await settle(t);
    expect(find.text('photos page'), findsOneWidget);
        Get.back();
        await settle(t);
    expect(find.text('photos page'), findsNothing);
      }
      await drain(t);
    await t.pump(const Duration(seconds: 10));
  });

  for (final (name, row, sheet, field) in [
    ('Name', EditProfileScreen.nameKey, EditProfileSheets.nameSheetKey, EditProfileSheets.nameFieldKey),
    ('About', EditProfileScreen.aboutKey, EditProfileSheets.aboutSheetKey, EditProfileSheets.aboutFieldKey),
  ]) {
    for (final size in const [Size(360, 640), Size(411, 891)]) {
      testWidgets('keyboard probe: $name sheet keeps one height, Done rides above the keyboard (${sizeLabel(size)})', (t) async {
        final server = installServer();
        server.on('GET', '/social/me', socialMeJson(profile: validProfile()));
        Get.put(SocialMeController(), permanent: true);
        await pumpAtSize(t, const EditProfileScreen(), size);
        await settle(t);
        // Mid screen: at the very top the row would sit under the status bar band of the scrolled page.
        await Scrollable.ensureVisible(t.element(find.byKey(row)), alignment: 0.5);
        await settle(t);
        await t.tap(find.byKey(row));
        await settle(t);
        // The sheet opens above the whole page (root navigator), so the page has no header over it; it only must not move.
        final cover = t.getRect(find.byKey(EditProfileScreen.coverKey));
        await probeKeyboard(t, cta: find.byKey(EditProfileSheets.doneKey), field: find.byKey(field), sheet: find.byKey(sheet));
        expect(t.getRect(find.byKey(EditProfileScreen.coverKey)), cover);
        await drain(t);
      });
    }
  }

  for (final size in sevenSizes) {
    for (final scale in textScales) {
      testWidgets('P3 fits at ${sizeLabel(size)} @$scale', (t) async {
        final server = installServer();
        server.on('GET', '/social/me', socialMeJson(profile: validProfile(about: '', skills: const [], home: null)));
        Get.put(SocialMeController(), permanent: true);
        await pumpAtSize(t, const EditProfileScreen(), size, textScale: scale);
        await settle(t);
        expect(t.takeException(), isNull);
        await drain(t);
      });
    }
  }
}
