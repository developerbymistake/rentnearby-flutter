import 'dart:io';

import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/location_controller.dart';
import 'package:bakhli/controllers/user_photos_controller.dart';
import 'package:bakhli/features/social/a/edit/home_city_sheet.dart';
import 'package:bakhli/features/social/a/onboarding/onboarding_controller.dart';
import 'package:bakhli/features/social/a/photos/photos_strings.dart';
import 'package:bakhli/features/social/a/social_strings_a.dart';
import 'package:bakhli/models/city_model.dart';
import 'package:bakhli/config/error_messages.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../shared/social_test_support.dart';

class _Loc extends LocationController {
  int asked = 0;

  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  Future<CityModel?> ensureGpsCity() {
    asked++;
    return Future.value(gpsCity.value);
  }

  // The order the controller publishes in: nearest city first, then its district.
  void resolve(String city, String state, {String districtId = 'd1'}) {
    autoCity.value = CityModel(id: 'c-$city', districtId: districtId, name: city);
    selectedDistrict.value = DistrictModel(id: districtId, name: 'Dehradun', stateName: state);
  }
}

class _Photos {
  _Photos({this.sendError});
  Object? sendError;
  final sent = <List<Map<String, String>>>[];
  late final controller = UserPhotosController(
    fetch: () async => [
      for (var i = 0; i < (sent.isEmpty ? 0 : sent.last.length); i++)
        PhotoItem(id: 'p$i', url: 'https://x/$i.jpg'),
    ],
    send: (plan, files, onProgress) async {
      if (sendError != null) throw sendError!;
      sent.add(plan);
      return {
        'data': {
          'id': 'me',
          'phoneNumber': '9897012345',
          'createdAt': '2026-11-22T10:00:00Z',
        },
      };
    },
  );
}

Directory? _dir;

var _fileSeq = 0;

List<String> _files(int n) {
  _dir ??= Directory.systemTemp.createTempSync('ob_photos');
  return [
    for (var i = 0; i < n; i++)
      (File(
        '${_dir!.path}/f${_fileSeq++}.jpg',
      )..writeAsBytesSync([_fileSeq, 2, 3])).path,
  ];
}

OnboardingController _make({UserPhotosController? photos}) {
  final c = OnboardingController(clock: () => DateTime(2026, 11, 26),
    photos: photos,
  );
  Get.put(c);
  return c;
}

void _fillYou(OnboardingController c) {
  c.gender.value = 'Male';
  c.birthMonth.value = 8;
  c.birthYear.value = 1998;
  c.setLanguages(['Hindi', 'English']);
}

void main() {
  setUpAll(initSocialTestStorage);
  setUp(() {
    Get.reset();
    putSeeker();
  });
  tearDown(Get.reset);

  test('O8: three steps; no default gender; hint names what is missing', () {
    final c = _make();
    expect(OnboardingController.stepCount, 3);
    expect(c.gender.value, isNull);
    expect(c.canNext, isFalse);
    expect(c.missingHint, 'Add your gender, your birth month and year, and a language');
    c.gender.value = 'Female';
    expect(c.missingHint, 'Add your birth month and year, and a language');
    c.birthMonth.value = 8;
    expect(c.canNext, isFalse);
    c.birthYear.value = 1998;
    expect(c.canNext, isFalse, reason: 'a language is required');
    expect(c.missingHint, 'Add a language');
    c.setLanguages(['Tamil']);
    expect(c.canNext, isTrue);
    expect(c.missingHint, isNull);
  });

  test('O10: Next goes to Your profile, which needs only About', () {
    final c = _make();
    expect(c.next(), isFalse);
    _fillYou(c);
    expect(c.next(), isTrue);
    expect(c.isLast, isFalse);
    expect(c.missingHint, SocialStringsA.writeAbout);
    c.about.value = '   ';
    expect(c.canNext, isFalse);
    c.about.value = 'Weekend trekker. Happy to share a cab.';
    expect(c.canNext, isTrue);
    expect(c.next(), isTrue);
    expect(c.isLast, isTrue);
    expect(c.next(), isFalse, reason: 'last step');
    expect(c.back(), isTrue);
    expect(c.back(), isTrue);
    expect(c.step.value, 0);
  });

  test(
    'photos step: 1 photo keeps Next off with the hint, 2 turn it on, no skip',
    () {
      final p = _Photos();
      final c = _make(photos: p.controller);
      _fillYou(c);
      c.about.value = 'Weekend trekker. Happy to share a cab.';
      c.next();
      c.next();
      expect(c.step.value, OnboardingController.photosStep);
      expect(c.canNext, isFalse);
      expect(c.missingHint, PhotosStrings.hint);
      p.controller.add(_files(1));
      expect(c.canNext, isFalse);
      p.controller.add(_files(1));
      expect(c.canNext, isTrue);
      expect(c.missingHint, isNull);
    },
  );

  test(
    'entering the photos step loads stored photos, 2 stored turn Next on',
    () async {
      final p = _Photos()
        ..sent.add([
          {'a': '1'},
          {'a': '2'},
        ]);
      final c = _make(photos: p.controller);
      _fillYou(c);
      c.about.value = 'Weekend trekker. Happy to share a cab.';
      c.next();
      c.next();
      await Future<void>.delayed(Duration.zero);
      expect(p.controller.loaded.value, isTrue);
      expect(c.canNext, isTrue);
    },
  );

  test('finish with 1 photo does nothing and saves no profile', () async {
    final server = installServer();
    final p = _Photos();
    final c = _make(photos: p.controller);
    _fillYou(c);
    c.about.value = 'Hills over beaches. Chai at every stop.';
    p.controller.add(_files(1));
    expect(await c.finish(), isFalse);
    expect(p.sent, isEmpty);
    expect(server.calls('PUT', '/social/me/onboarding'), isEmpty);
  });

  test(
    'a failed photo upload saves no profile and keeps the red state; Try again uploads then saves',
    () async {
      final server = installServer();
      server.on('PUT', '/social/me/onboarding', myProfileJson());
      final p = _Photos(
        sendError: const AppError(kind: ErrorKind.offline, status: 0),
      );
      final c = _make(photos: p.controller);
      _fillYou(c);
      c.about.value = 'Hills over beaches. Chai at every stop.';
      p.controller.add(_files(2));
      expect(await c.finish(), isFalse);
      expect(p.controller.failed.value, isTrue);
      expect(server.calls('PUT', '/social/me/onboarding'), isEmpty);
      p.sendError = null;
      expect(await c.finish(), isTrue);
      expect(p.sent, hasLength(1));
      expect(server.calls('PUT', '/social/me/onboarding'), hasLength(1));
    },
  );

  test(
    'profile refused after the photos were saved: the photos are not sent again, Next stays on',
    () async {
      final server = installServer();
      server.refuse(
        'PUT',
        '/social/me/onboarding',
        status: 500,
        type: 'Boom',
        message: 'x',
      );
      final p = _Photos();
      final c = _make(photos: p.controller);
      _fillYou(c);
      c.about.value = 'Hills over beaches. Chai at every stop.';
      p.controller.add(_files(2));
      expect(await c.finish(), isFalse);
      expect(await c.finish(), isFalse);
      expect(p.sent, hasLength(1));
      expect(c.canNext, isTrue);
    },
  );

  test('PhotosRequired from the server reopens the photos step', () async {
    final server = installServer();
    server.refuse(
      'PUT',
      '/social/me/onboarding',
      status: 400,
      type: 'PhotosRequired',
      message: 'Add at least 2 photos.',
    );
    final p = _Photos();
    final c = _make(photos: p.controller);
    _fillYou(c);
    c.about.value = 'Hills over beaches. Chai at every stop.';
    p.controller.add(_files(2));
    expect(await c.finish(), isFalse);
    expect(c.step.value, OnboardingController.photosStep);
    expect(c.error.value, 'Add at least 2 photos.');
  });

  test('O8d: under 18 stops at step 1 with its own line', () {
    final c = _make();
    c.gender.value = 'Male';
    c.birthMonth.value = 12;
    c.birthYear.value = 2008;
    c.setLanguages(['Hindi']);
    expect(c.canNext, isFalse);
    expect(c.missingHint, SocialStringsA.adultsOnly);
    c.birthYear.value = 2007;
    expect(c.canNext, isTrue);
    expect(c.years.first, 2008);
    expect(c.years.last, 1940);
  });

  test('Finish body: no interests or skills; home city when known', () {
    final c = _make();
    _fillYou(c);
    c.about.value = 'Hills over beaches. Chai at every stop.';
    c.pickHomeCity(const PickedHome(city: 'Dehradun', state: 'Uttarakhand'));
    expect(c.profileBody(), {
      'gender': 'Male',
      'birthMonth': 8,
      'birthYear': 1998,
      'languages': ['Hindi', 'English'],
      'about': 'Hills over beaches. Chai at every stop.',
      'homeCityName': 'Dehradun',
      'homeStateName': 'Uttarakhand',
    });
  });

  test('Skip on the home city sends no city and a late answer does not refill it', () {
    final loc = Get.put<LocationController>(_Loc()) as _Loc;
    loc.resolve('Haldwani', 'Uttarakhand');
    final c = _make();
    expect(c.homeCity.value, 'Haldwani');
    c.skipHomeCity();
    expect(c.homeCity.value, isNull);
    loc.resolve('Almora', 'Uttarakhand');
    expect(c.homeCity.value, isNull);
    expect(c.profileBody().containsKey('homeCityName'), isFalse);
  });

  test('finish calls PUT /social/me/onboarding once, never sends the name, marks the profile done', () async {
    final server = installServer();
    server.on('PUT', '/social/me/onboarding', myProfileJson());
    final p = _Photos();
      final c = _make(photos: p.controller);
    _fillYou(c);
    c.about.value = 'Hills over beaches. Chai at every stop.';
      p.controller.add(_files(2));
    expect(await c.finish(), isTrue);
    final body = server.calls('PUT', '/social/me/onboarding').single.data as Map;
    expect(body['gender'], 'Male');
    expect(body.containsKey('name'), isFalse);
    expect(body.containsKey('interests'), isFalse);
    expect(body.containsKey('skills'), isFalse);
    expect(server.calls('POST', '/auth/phone/complete-onboarding'), isEmpty);
    expect(Get.find<AuthController>().user.value!.profileCompleted, isTrue);
  });

  test('O10e: Under18 shows the server message and stays', () async {
    final server = installServer();
    server.refuse('PUT', '/social/me/onboarding', status: 400, type: 'Under18', message: 'Bakhli is for people who are 18 or over.');
    final p = _Photos();
    final c = _make(photos: p.controller);
    _fillYou(c);
    c.about.value = 'Hills over beaches, always.';
    p.controller.add(_files(2));
    expect(await c.finish(), isFalse);
    expect(c.error.value, 'Bakhli is for people who are 18 or over.');
  });

  test(
    'languages: 1 to 5 from the 13 catalog values, in catalog order, unknown and extra ones dropped',
    () {
      final c = _make();
      expect(SocialLanguages.all, hasLength(13));
      expect(c.languagesOk, isFalse);
      c.setLanguages(['Tamil', 'Hindi', 'Klingon']);
      expect(c.languages.toList(), ['Hindi', 'Tamil']);
      c.setLanguages(SocialLanguages.all);
      expect(c.languages, hasLength(SocialLanguages.max));
      expect(c.languagesOk, isTrue);
      c.setLanguages(const []);
      expect(c.languagesOk, isFalse);
  });

  test('optional lists: empty is fine, a filled list keeps its range', () {
    expect(ProfileRules.listOk(0, ProfileRules.interestsMin, ProfileRules.interestsMax), isTrue);
    expect(ProfileRules.listOk(1, ProfileRules.interestsMin, ProfileRules.interestsMax), isFalse);
    expect(ProfileRules.listOk(2, ProfileRules.interestsMin, ProfileRules.interestsMax), isTrue);
    expect(ProfileRules.listOk(4, ProfileRules.interestsMin, ProfileRules.interestsMax), isFalse);
  });

  group('home city from the nearest listed city', () {
    test('filled at once with its state, the address lookup is never asked', () {
      final loc = Get.put<LocationController>(_Loc()) as _Loc;
      loc.resolve('Haldwani', 'Uttarakhand');
      final c = _make();
      expect(c.homeCity.value, 'Haldwani');
      expect(c.homeState.value, 'Uttarakhand');
      expect(loc.asked, 0);
    });

    test('a late location answer fills the field while the user has not picked', () {
      final loc = Get.put<LocationController>(_Loc()) as _Loc;
      final c = _make();
      expect(c.profileBody().containsKey('homeCityName'), isFalse);
      loc.resolve('Haldwani', 'Uttarakhand');
      expect(c.homeCity.value, 'Haldwani');
      expect(c.homeState.value, 'Uttarakhand');
    });

    test('a city of another district never takes the old state', () {
      final loc = Get.put<LocationController>(_Loc()) as _Loc;
      final c = _make();
      loc.resolve('Haldwani', 'Uttarakhand');
      loc.resolve('Jaipur', 'Rajasthan', districtId: 'd2');
      expect(c.homeCity.value, 'Jaipur');
      expect(c.homeState.value, 'Rajasthan');
      loc.autoCity.value = CityModel(id: 'n', districtId: 'd3', name: 'Mandi');
      expect(c.homeCity.value, 'Jaipur');
    });

    test('a user pick is never overwritten by a late answer', () {
      final loc = Get.put<LocationController>(_Loc()) as _Loc;
      final c = _make();
      c.pickHomeCity(const PickedHome(city: 'Dehradun', state: 'Uttarakhand'));
      loc.resolve('Haldwani', 'Uttarakhand');
      expect(c.profileBody()['homeCityName'], 'Dehradun');
      expect(c.profileBody()['homeStateName'], 'Uttarakhand');
    });

    test('a pick without a state sends no state key', () {
      final c = _make();
      c.pickHomeCity(const PickedHome(city: 'Dehradun', state: ''));
      expect(c.profileBody()['homeCityName'], 'Dehradun');
      expect(c.profileBody().containsKey('homeStateName'), isFalse);
    });
  });
}
