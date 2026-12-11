import 'dart:io';

import 'package:bakhli/config/error_messages.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/location_controller.dart';
import 'package:bakhli/controllers/user_photos_controller.dart';
import 'package:bakhli/features/social/a/edit/home_city_sheet.dart';
import 'package:bakhli/features/social/a/onboarding/onboarding_controller.dart';
import 'package:bakhli/features/social/a/photos/photos_strings.dart';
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

  // The order the controller publishes in: nearest city first, then its district.
  void resolve(String city, String state, {String districtId = 'd1'}) {
    autoCity.value = CityModel(id: 'c-$city', districtId: districtId, name: city);
    selectedDistrict.value = DistrictModel(id: districtId, name: 'Dehradun', stateName: state);
  }
}

class _Photos {
  _Photos({this.sendError, int stored = 0}) {
    if (stored > 0) sent.add([for (var i = 0; i < stored; i++) {'id': 'p$i'}]);
  }
  Object? sendError;
  var fetches = 0;
  final sent = <List<Map<String, String>>>[];
  late final controller = UserPhotosController(
    fetch: () async {
      fetches++;
      return [
        for (var i = 0; i < (sent.isEmpty ? 0 : sent.last.length); i++)
          PhotoItem(id: 'p$i', url: 'https://x/$i.jpg'),
      ];
    },
    send: (plan, files, onProgress) async {
      if (sendError != null) throw sendError!;
      sent.add(plan);
      return {
        'data': {'id': 'me', 'phoneNumber': '9897012345', 'createdAt': '2026-11-22T10:00:00Z', 'gender': 'Male'},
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
      (File('${_dir!.path}/f${_fileSeq++}.jpg')..writeAsBytesSync([_fileSeq, 2, 3])).path,
  ];
}

// The stored photos are loaded when the controller starts; wait for that answer.
Future<OnboardingController> _make({_Photos? photos}) async {
  final c = Get.put(OnboardingController(photos: (photos ?? _Photos()).controller));
  await Future<void>.delayed(Duration.zero);
  return c;
}

void main() {
  setUpAll(initSocialTestStorage);
  setUp(() {
    Get.reset();
    putSeeker();
  });
  tearDown(Get.reset);

  test('1 photo keeps Upload off with the hint, 2 turn it on', () async {
    final p = _Photos();
    final c = await _make(photos: p);
    expect(c.photosOk, isFalse);
    expect(c.missingHint, PhotosStrings.hint);
    p.controller.add(_files(1));
    expect(c.photosOk, isFalse);
    p.controller.add(_files(1));
    expect(c.photosOk, isTrue);
    expect(c.missingHint, isNull);
  });

  test('gender is never asked or sent here, even when the stored user has none', () async {
    final server = installServer();
    server.on('PUT', '/social/me/onboarding', myProfileJson());
    Get.reset();
    putSeeker(profileCompleted: false, gender: null);
    final c = await _make(photos: _Photos(stored: 2));
    expect(c.ready, isTrue);
    expect(c.missingHint, isNull);
    expect(await c.finish(), isTrue);
    expect((server.calls('PUT', '/social/me/onboarding').single.data as Map).containsKey('gender'), isFalse);
  });

  test('photos stored earlier are loaded at start; finish saves only the profile, no photo is sent', () async {
    final server = installServer();
    server.on('PUT', '/social/me/onboarding', myProfileJson());
    final p = _Photos(stored: 2);
    final c = await _make(photos: p);
    expect(p.controller.loaded.value, isTrue);
    expect(c.photosOk, isTrue);
    expect(await c.finish(), isTrue);
    expect(p.sent, hasLength(1), reason: 'only the seeded entry: nothing was uploaded again');
    expect(server.calls('PUT', '/social/me/onboarding'), hasLength(1));
  });

  test('finish with 1 photo does nothing and saves no profile', () async {
    final server = installServer();
    final p = _Photos();
    final c = await _make(photos: p);
    p.controller.add(_files(1));
    expect(await c.finish(), isFalse);
    expect(p.sent, isEmpty);
    expect(server.calls('PUT', '/social/me/onboarding'), isEmpty);
  });

  test('a failed photo upload saves no profile and keeps the red state; Try again uploads then saves', () async {
    final server = installServer();
    server.on('PUT', '/social/me/onboarding', myProfileJson());
    final p = _Photos(sendError: const AppError(kind: ErrorKind.offline, status: 0));
    final c = await _make(photos: p);
    p.controller.add(_files(2));
    expect(await c.finish(), isFalse);
    expect(p.controller.failed.value, isTrue);
    expect(server.calls('PUT', '/social/me/onboarding'), isEmpty);
    p.sendError = null;
    expect(await c.finish(), isTrue);
    expect(p.sent, hasLength(1));
    expect(server.calls('PUT', '/social/me/onboarding'), hasLength(1));
  });

  test('profile refused after the photos were saved: the photos are not sent again, Upload stays on, a retry succeeds', () async {
    final server = installServer();
    server.refuse('PUT', '/social/me/onboarding', status: 500, type: 'Boom', message: 'x');
    final p = _Photos();
    final c = await _make(photos: p);
    p.controller.add(_files(2));
    expect(await c.finish(), isFalse);
    expect(await c.finish(), isFalse);
    expect(p.sent, hasLength(1));
    expect(c.photosOk, isTrue);
    expect(c.error.value, isNotNull);
    server.on('PUT', '/social/me/onboarding', myProfileJson());
    expect(await c.finish(), isTrue);
    expect(p.sent, hasLength(1));
  });

  test('PhotosRequired from the server reloads the photos and keeps its line', () async {
    final server = installServer();
    server.refuse('PUT', '/social/me/onboarding', status: 400, type: 'PhotosRequired', message: 'Add at least 2 photos.');
    // Stored photos: nothing is uploaded, so the only new read is the reload after the refusal.
    final p = _Photos(stored: 2);
    final c = await _make(photos: p);
    final before = p.fetches;
    expect(await c.finish(), isFalse);
    expect(p.fetches, before + 1);
    expect(c.error.value, 'Add at least 2 photos.');
  });

  test('the body is the home city only; a skipped city sends an empty body', () async {
    final c = await _make();
    c.pickHomeCity(const PickedHome(city: 'Dehradun', state: 'Uttarakhand'));
    expect(c.profileBody(), {'homeCityName': 'Dehradun', 'homeStateName': 'Uttarakhand'});
    c.skipHomeCity();
    expect(c.profileBody(), isEmpty);
  });

  test('Skip on the home city sends no city and a late answer does not refill it', () async {
    final loc = Get.put<LocationController>(_Loc()) as _Loc;
    loc.resolve('Haldwani', 'Uttarakhand');
    final c = await _make();
    expect(c.homeCity.value, 'Haldwani');
    c.skipHomeCity();
    expect(c.homeCity.value, isNull);
    loc.resolve('Almora', 'Uttarakhand');
    expect(c.homeCity.value, isNull);
    expect(c.profileBody().containsKey('homeCityName'), isFalse);
  });

  test('finish calls PUT /social/me/onboarding once without gender, birth, languages, about or name, and marks the profile done', () async {
    final server = installServer();
    server.on('PUT', '/social/me/onboarding', myProfileJson());
    final p = _Photos();
    final c = await _make(photos: p);
    p.controller.add(_files(2));
    expect(await c.finish(), isTrue);
    final body = server.calls('PUT', '/social/me/onboarding').single.data as Map;
    for (final k in ['gender', 'birthMonth', 'birthYear', 'languages', 'about', 'name', 'interests', 'skills']) {
      expect(body.containsKey(k), isFalse, reason: k);
    }
    expect(server.calls('POST', '/auth/phone/complete-onboarding'), isEmpty);
    expect(Get.find<AuthController>().user.value!.profileCompleted, isTrue);
  });

  test('languages (Edit profile): 1 to 5 from the 13 catalog values, in catalog order, unknown and extra ones dropped', () {
    expect(SocialLanguages.all, hasLength(13));
    expect(SocialLanguages.countOk(0), isFalse);
    expect(SocialLanguages.normalize(['Tamil', 'Hindi', 'Klingon']), ['Hindi', 'Tamil']);
    expect(SocialLanguages.normalize(SocialLanguages.all), hasLength(SocialLanguages.max));
  });

  test('optional lists: empty is fine, a filled list keeps its range', () {
    expect(ProfileRules.listOk(0, ProfileRules.interestsMin, ProfileRules.interestsMax), isTrue);
    expect(ProfileRules.listOk(1, ProfileRules.interestsMin, ProfileRules.interestsMax), isFalse);
    expect(ProfileRules.listOk(2, ProfileRules.interestsMin, ProfileRules.interestsMax), isTrue);
    expect(ProfileRules.listOk(4, ProfileRules.interestsMin, ProfileRules.interestsMax), isFalse);
  });

  group('home city from the nearest listed city', () {
    test('filled at once with its state, the address lookup is never asked', () async {
      final loc = Get.put<LocationController>(_Loc()) as _Loc;
      loc.resolve('Haldwani', 'Uttarakhand');
      final c = await _make();
      expect(c.homeCity.value, 'Haldwani');
      expect(c.homeState.value, 'Uttarakhand');
      expect(loc.asked, 0);
    });

    test('a late location answer fills the field while the user has not picked', () async {
      final loc = Get.put<LocationController>(_Loc()) as _Loc;
      final c = await _make();
      expect(c.profileBody().containsKey('homeCityName'), isFalse);
      loc.resolve('Haldwani', 'Uttarakhand');
      expect(c.homeCity.value, 'Haldwani');
      expect(c.homeState.value, 'Uttarakhand');
    });

    test('a city of another district never takes the old state', () async {
      final loc = Get.put<LocationController>(_Loc()) as _Loc;
      final c = await _make();
      loc.resolve('Haldwani', 'Uttarakhand');
      loc.resolve('Jaipur', 'Rajasthan', districtId: 'd2');
      expect(c.homeCity.value, 'Jaipur');
      expect(c.homeState.value, 'Rajasthan');
      loc.autoCity.value = CityModel(id: 'n', districtId: 'd3', name: 'Mandi');
      expect(c.homeCity.value, 'Jaipur');
    });

    test('a user pick is never overwritten by a late answer', () async {
      final loc = Get.put<LocationController>(_Loc()) as _Loc;
      final c = await _make();
      c.pickHomeCity(const PickedHome(city: 'Dehradun', state: 'Uttarakhand'));
      loc.resolve('Haldwani', 'Uttarakhand');
      expect(c.profileBody()['homeCityName'], 'Dehradun');
      expect(c.profileBody()['homeStateName'], 'Uttarakhand');
    });

    test('a pick without a state sends no state key', () async {
      final c = await _make();
      c.pickHomeCity(const PickedHome(city: 'Dehradun', state: ''));
      expect(c.profileBody()['homeCityName'], 'Dehradun');
      expect(c.profileBody().containsKey('homeStateName'), isFalse);
    });
  });
}
