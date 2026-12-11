import 'dart:io';

import 'package:bakhli/config/user_photos_strings.dart';
import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/config/error_messages.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/location_controller.dart';
import 'package:bakhli/models/user_model.dart';
import 'package:bakhli/controllers/user_photos_controller.dart';
import 'package:bakhli/design/design.dart';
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
import '../shared/social_test_support.dart';

// Traveller photos page (Mode/traveller_onboarding_final_mock.html): Home city above the rules, then the photos.
class _Loc extends LocationController {
  @override
  // ignore: must_call_super
  void onInit() {}

}

final _pages = [GetPage(name: AppRoutes.main, page: () => const Scaffold(body: Text('MAIN')))];

Future<void> _open(WidgetTester t, {Size size = const Size(320, 568), double scale = 1.3,
  UserPhotosController? photos,
}) async {
  await pumpSocial(t,
    OnboardingScreen(photos: photos), size: size, textScale: scale, pages: _pages);
}

final _sentPlans = <List<Map<String, String>>>[];
var _stored = 0;
Object? _sendError;
Directory? _tmp;

UserPhotosController _photos() {
  _sentPlans.clear();
  _sendError = null;
  return UserPhotosController(
    fetch: () async => [
      for (
        var i = 0;
        i < (_sentPlans.isEmpty ? _stored : _sentPlans.last.length);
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
          'gender': 'Male',
        },
      };
    },
  );
}

// The next profile read says the server already holds the profile.
class _LostAnswerAuth extends FakeAuth {
  @override
  Future<void> refreshProfile() async {
    user.value = UserModel.fromJson({...user.value!.toJson(), 'profileCompleted': true});
  }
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

OnbProgressBar _bar(WidgetTester t) => t.widget<OnbProgressBar>(find.byType(OnbProgressBar));
OnbPrimaryButton _cta(WidgetTester t) => t.widget<OnbPrimaryButton>(OnboardingWalk.finish);

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  setUp(() {
    Get.reset();
    _stored = 0;
    putSeeker(profileCompleted: false);
    putFakeLocation();
  });
  tearDown(Get.reset);

  testWidgets('one page: bar 3 of 3, Home city above the 3 rules, none of the removed fields, Upload off with the hint', (t) async {
    installServer();
    await _open(t, photos: _photos());
    expect(find.text(PhotosStrings.onboardTitle), findsOneWidget);
    expect((_bar(t).count, _bar(t).index), (3, 2));
    expect(PhotosStrings.rules, ['Clear real photo. Face fully visible', 'No fake, stock or AI photos', "No group or others' photos"]);
    for (final r in PhotosStrings.rules) {
      expect(find.text(r), findsOneWidget);
    }
    expect(t.getTopLeft(find.byKey(ObHomeCity.homeKey)).dy, lessThan(t.getTopLeft(find.text(PhotosStrings.rules.first)).dy));
    for (final gone in [SocialStringsA.gender, SocialStringsA.languages, 'Birth month and year', 'About you and your travel style']) {
      expect(find.textContaining(gone), findsNothing, reason: gone);
    }
    expect(find.byType(TextField), findsNothing);
    expect(find.byKey(OnbHeader.backKey), findsNothing, reason: 'login gate: no back');
    expect(find.byKey(OnbHeader.menuKey), findsOneWidget);
    expect(find.text(PhotosStrings.hint), findsOneWidget);
    expect(_cta(t).enabled, isFalse);
    expect(t.takeException(), isNull);
    await drain(t);
  });

  testWidgets('Upload is off below 2 photos, on at 2; the photos go up, then the profile is saved and main opens', (t) async {
    final server = installServer();
    server.on('PUT', '/social/me/onboarding', myProfileJson());
    final photos = _photos();
    await _open(t, photos: photos);
    expect(find.text(PhotosStrings.uploadButton), findsOneWidget);
    photos.add(_files(1));
    await settle(t);
    expect(_cta(t).enabled, isFalse);
    photos.add(_files(1));
    await settle(t);
    expect(_cta(t).enabled, isTrue);
    await _tap(t, OnboardingWalk.finish);
    expect(_sentPlans, hasLength(1));
    expect(server.calls('PUT', '/social/me/onboarding').single.data, isEmpty);
    expect(find.text('MAIN'), findsOneWidget);
    await drain(t);
  });

  testWidgets('a failed upload shows Try again and the red line, no profile saved; Try again succeeds', (t) async {
    final server = installServer();
    server.on('PUT', '/social/me/onboarding', myProfileJson());
    final photos = _photos();
    await _open(t, photos: photos);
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

  testWidgets('a failed profile save keeps the photos; the retry sends no photo again', (t) async {
    final server = installServer();
    server.refuse('PUT', '/social/me/onboarding', status: 500, type: 'Boom', message: 'Not saved');
    final photos = _photos();
    await _open(t, photos: photos);
    photos.add(_files(2));
    await settle(t);
    await _tap(t, OnboardingWalk.finish);
    expect(find.text(PhotosStrings.onboardTitle), findsOneWidget);
    expect(photos.count, 2);
    expect(_cta(t).enabled, isTrue);
    server.on('PUT', '/social/me/onboarding', myProfileJson());
    await t.pump(const Duration(seconds: 5));
    await _tap(t, OnboardingWalk.finish);
    expect(_sentPlans, hasLength(1));
    expect(find.text('MAIN'), findsOneWidget);
    await drain(t);
  });

  testWidgets('reopened after the upload (or after a failed save): the stored photos show and one tap saves the profile only', (t) async {
    final server = installServer();
    server.on('PUT', '/social/me/onboarding', myProfileJson());
    final photos = _photos();
    _stored = 2;
    await _open(t, photos: photos);
    expect(photos.count, 2);
    expect(_cta(t).enabled, isTrue);
    await _tap(t, OnboardingWalk.finish);
    expect(_sentPlans, isEmpty);
    expect(server.calls('PUT', '/social/me/onboarding'), hasLength(1));
    expect(find.text('MAIN'), findsOneWidget);
    await drain(t);
  });

  testWidgets('reopened after the server saved the profile but the answer was lost: the page leaves on its own', (t) async {
    final server = installServer();
    Get.delete<AuthController>(force: true);
    final auth = Get.put<AuthController>(_LostAnswerAuth()) as _LostAnswerAuth;
    auth.roleKey.value = 'SEEKER';
    auth.user.value = UserModel(id: 'me', phoneNumber: '9897012345', createdAt: DateTime(2026), roleConfirmed: true, profileCompleted: false);
    await _open(t, photos: _photos());
    await settle(t);
    expect(find.text('MAIN'), findsOneWidget);
    expect(server.calls('PUT', '/social/me/onboarding'), isEmpty);
    await drain(t);
  });

  testWidgets('home city from GPS shows Skip; Skip clears it and the field shows the hint', (t) async {
    installServer();
    Get.delete<LocationController>(force: true);
    final loc = Get.put<LocationController>(_Loc());
    loc.selectedDistrict.value = DistrictModel(id: 'd1', name: 'Nainital', stateName: 'Uttarakhand');
    loc.autoCity.value = CityModel(id: 'c1', districtId: 'd1', name: 'Haldwani');
    await _open(t, photos: _photos());
    expect(find.text('Haldwani'), findsOneWidget);
    expect(find.text('Uttarakhand'), findsOneWidget);
    await _tap(t, find.byKey(ObHomeCity.homeSkipKey));
    expect(find.text('Haldwani'), findsNothing);
    expect(find.text(SocialStringsA.addHomeCity), findsOneWidget);
    expect(find.byKey(ObHomeCity.homeSkipKey), findsNothing);
    await drain(t);
  });

  testWidgets('PhotosRequired from the server is shown and the user stays', (t) async {
    final server = installServer();
    server.refuse('PUT', '/social/me/onboarding', status: 400, type: 'PhotosRequired', message: 'Add at least 2 photos.');
    final photos = _photos();
    await _open(t, photos: photos);
    photos.add(_files(2));
    await settle(t);
    await _tap(t, OnboardingWalk.finish);
    expect(find.text('Add at least 2 photos.'), findsOneWidget);
    expect(find.text(PhotosStrings.onboardTitle), findsOneWidget);
    await drain(t);
  });

  for (final size in const [Size(320, 568), Size(360, 640), Size(600, 960)]) {
    testWidgets('no overflow at ${size.width.toInt()}x${size.height.toInt()} text 1.3', (t) async {
      installServer();
      await _open(t, size: size, photos: _photos());
      expect(t.takeException(), isNull);
      await drain(t);
    });
  }
}
