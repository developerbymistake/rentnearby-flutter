import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/location_controller.dart';
import 'package:bakhli/features/social/a/edit/place_picker_sheet.dart';
import 'package:bakhli/features/social/a/onboarding/onboarding_controller.dart';
import 'package:bakhli/features/social/a/social_strings_a.dart';
import 'package:bakhli/models/city_model.dart';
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

  void resolve(String city, String state) {
    gpsCityDistrict.value = DistrictModel(id: 'd1', name: 'Dehradun', stateName: state);
    gpsCity.value = CityModel(id: 'c-$city', districtId: 'd1', name: city);
  }
}

OnboardingController _make() {
  final c = OnboardingController(clock: () => DateTime(2026, 11, 26));
  Get.put(c);
  return c;
}

void _fillYou(OnboardingController c) {
  c.gender.value = 'Male';
  c.birthMonth.value = 8;
  c.birthYear.value = 1998;
}

void main() {
  setUpAll(initSocialTestStorage);
  setUp(() {
    Get.reset();
    putSeeker();
  });
  tearDown(Get.reset);

  test('O8: two steps; no default gender; hint names what is missing', () {
    final c = _make();
    expect(OnboardingController.stepCount, 2);
    expect(c.gender.value, isNull);
    expect(c.canNext, isFalse);
    expect(c.missingHint, 'Pick your gender and birth month and year');
    c.gender.value = 'Female';
    expect(c.missingHint, 'Pick your birth month and year');
    c.birthMonth.value = 8;
    expect(c.canNext, isFalse);
    c.birthYear.value = 1998;
    expect(c.canNext, isTrue);
    expect(c.missingHint, isNull);
  });

  test('O10: Next goes to Your profile, which needs only About', () {
    final c = _make();
    expect(c.next(), isFalse);
    _fillYou(c);
    expect(c.next(), isTrue);
    expect(c.isLast, isTrue);
    expect(c.missingHint, SocialStringsA.writeAbout);
    c.about.value = '   ';
    expect(c.canNext, isFalse);
    c.about.value = 'Weekend trekker. Happy to share a cab.';
    expect(c.canNext, isTrue);
    expect(c.next(), isFalse, reason: 'last step');
    expect(c.back(), isTrue);
    expect(c.step.value, 0);
  });

  test('O8d: the app does not check the age (server refuses at Finish)', () {
    final c = _make();
    c.gender.value = 'Male';
    c.birthMonth.value = 12;
    c.birthYear.value = 2008;
    expect(c.canNext, isTrue);
    expect(c.years.first, 2008);
    expect(c.years.last, 1940);
  });

  test('Finish body: no interests, skills or places; home city when known', () {
    final c = _make();
    _fillYou(c);
    c.about.value = 'Hills over beaches. Chai at every stop.';
    c.pickHomeCity(const PickedHome(city: 'Dehradun', state: 'Uttarakhand'));
    expect(c.profileBody(), {
      'gender': 'Male',
      'birthMonth': 8,
      'birthYear': 1998,
      'about': 'Hills over beaches. Chai at every stop.',
      'homeCityName': 'Dehradun',
      'homeStateName': 'Uttarakhand',
    });
  });

  test('Skip on the home city sends no city and a late GPS answer does not refill it', () {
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
    final c = _make();
    _fillYou(c);
    c.about.value = 'Hills over beaches. Chai at every stop.';
    expect(await c.finish(), isTrue);
    final body = server.calls('PUT', '/social/me/onboarding').single.data as Map;
    expect(body['gender'], 'Male');
    expect(body.containsKey('name'), isFalse);
    expect(body.containsKey('interests'), isFalse);
    expect(body.containsKey('skills'), isFalse);
    expect(body.containsKey('places'), isFalse);
    expect(server.calls('POST', '/auth/phone/complete-onboarding'), isEmpty);
    expect(Get.find<AuthController>().user.value!.profileCompleted, isTrue);
  });

  test('O10e: Under18 shows the server message and stays', () async {
    final server = installServer();
    server.refuse('PUT', '/social/me/onboarding', status: 400, type: 'Under18', message: 'Bakhli is for people who are 18 or over.');
    final c = _make();
    _fillYou(c);
    c.about.value = 'Hills over beaches.';
    expect(await c.finish(), isFalse);
    expect(c.error.value, 'Bakhli is for people who are 18 or over.');
  });

  test('optional lists: empty is fine, a filled list keeps its range', () {
    expect(ProfileRules.listOk(0, ProfileRules.interestsMin, ProfileRules.interestsMax), isTrue);
    expect(ProfileRules.listOk(1, ProfileRules.interestsMin, ProfileRules.interestsMax), isFalse);
    expect(ProfileRules.listOk(2, ProfileRules.interestsMin, ProfileRules.interestsMax), isTrue);
    expect(ProfileRules.listOk(4, ProfileRules.interestsMin, ProfileRules.interestsMax), isFalse);
    expect(ProfileRules.listOk(1, ProfileRules.placesMin, ProfileRules.placesMax), isTrue);
  });

  group('home city from the GPS city', () {
    test('no prefill until the GPS city resolves', () {
      final loc = Get.put<LocationController>(_Loc()) as _Loc;
      loc.autoCity.value = CityModel(id: 'area', districtId: 'd1', name: 'Kamalwaganja');
      final c = _make();
      expect(loc.asked, 1);
      expect(c.homeCity.value, isNull);
      expect(c.profileBody().containsKey('homeCityName'), isFalse);
    });

    test('a late GPS answer fills the field while the user has not picked', () {
      final loc = Get.put<LocationController>(_Loc()) as _Loc;
      final c = _make();
      loc.resolve('Haldwani', 'Uttarakhand');
      expect(c.homeCity.value, 'Haldwani');
    });

    test('a user pick is never overwritten by a late GPS answer', () {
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
