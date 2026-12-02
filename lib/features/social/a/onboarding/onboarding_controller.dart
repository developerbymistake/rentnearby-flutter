import 'package:get/get.dart';

import '../../../../controllers/auth_controller.dart';
import '../../../../controllers/location_controller.dart';
import '../../../../models/city_model.dart';
import '../../../buddy/shared/buddy_result.dart';
import '../../shared/data/social_me_api.dart';
import '../../shared/social_error_types.dart';
import '../../shared/social_me_controller.dart';
import '../../shared/social_strings.dart';
import '../edit/place_picker_sheet.dart';
import '../social_strings_a.dart';

abstract final class SocialCatalogDefaults {
  static const List<String> interests = ['Mountains', 'Treks', 'Adventure', 'Food', 'Culture', 'Spiritual', 'Road trips', 'Camping'];
  static const List<String> skills = ['Photographer', 'Driver', 'Cook', 'Tour guide', 'Content creator', 'First aid'];
  static const List<String> aboutExamples = [
    'Hills over beaches. Chai at every stop.',
    'Weekend trekker. Happy to share a cab.',
    'Slow travel, local food, early mornings.',
  ];
}

abstract final class ProfileRules {
  static const int nameMax = 100;
  static const int aboutMax = 150;
  static const int interestsMin = 2;
  static const int interestsMax = 3;
  static const int skillsMin = 2;
  static const int skillsMax = 3;
  static const int placesMin = 1;
  static const int placesMax = 3;
  static const int oldestYear = 1940;
  static const int adultYears = 18;
  static const int nameChangeDays = 14;

  static List<int> birthYears(DateTime now) => [for (var y = now.year - adultYears; y >= oldestYear; y--) y];

  static bool isAdult(int month, int year, DateTime now) => (now.year * 12 + now.month) - (year * 12 + month) >= adultYears * 12;

  /// Interests, skills and places are optional: empty is fine, a filled list keeps its min..max.
  static bool listOk(int n, int min, int max) => n == 0 || (n >= min && n <= max);
}

class OnboardingController extends GetxController {
  OnboardingController({SocialMeApi api = const SocialMeApi(), DateTime Function()? clock})
      : _api = api,
        _clock = clock ?? DateTime.now;

  static const int stepCount = 2;

  final SocialMeApi _api;
  final DateTime Function() _clock;

  final step = 0.obs;
  final gender = RxnString();
  final birthMonth = RxnInt();
  final birthYear = RxnInt();
  final about = ''.obs;
  final submitting = false.obs;
  final error = RxnString();
  final homeCity = RxnString();
  final homeState = RxnString();
  final _homePicked = false.obs;
  Worker? _gpsWorker;

  List<int> get years => ProfileRules.birthYears(_clock());

  @override
  void onInit() {
    super.onInit();
    if (Get.isRegistered<LocationController>()) {
      final loc = Get.find<LocationController>();
      _applyGpsCity(loc);
      _gpsWorker = ever<CityModel?>(loc.gpsCity, (_) => _applyGpsCity(loc));
      loc.ensureGpsCity().ignore();
    }
  }

  @override
  void onClose() {
    _gpsWorker?.dispose();
    super.onClose();
  }

  void _applyGpsCity(LocationController loc) {
    if (_homePicked.value) return;
    final city = loc.gpsCity.value?.name.trim();
    if (city == null || city.isEmpty) return;
    final state = loc.gpsCityDistrict.value?.stateName?.trim();
    homeCity.value = city;
    homeState.value = state == null || state.isEmpty ? null : state;
  }

  void pickHomeCity(PickedHome h) {
    _homePicked.value = true;
    final city = h.city.trim();
    final state = h.state.trim();
    homeCity.value = city.isEmpty ? null : city;
    homeState.value = state.isEmpty ? null : state;
  }

  void skipHomeCity() {
    _homePicked.value = true;
    homeCity.value = null;
    homeState.value = null;
  }

  bool get step1Ok => gender.value != null && birthMonth.value != null && birthYear.value != null;

  bool get _aboutOk => about.value.trim().isNotEmpty && about.value.trim().length <= ProfileRules.aboutMax;

  bool get step2Ok => _aboutOk;

  bool get canNext => step.value == 0 ? step1Ok : step2Ok;

  String? get missingHint {
    if (canNext) return null;
    if (step.value == 0) {
      return SocialStringsA.step1Missing(name: false, gender: gender.value == null, birth: birthMonth.value == null || birthYear.value == null);
    }
    return SocialStringsA.writeAbout;
  }

  bool next() {
    if (!canNext || step.value >= stepCount - 1) return false;
    step.value++;
    error.value = null;
    return true;
  }

  bool get isLast => step.value == stepCount - 1;

  bool back() {
    if (step.value == 0) return false;
    step.value--;
    return true;
  }

  Map<String, dynamic> profileBody() => {
        'gender': gender.value,
        'birthMonth': birthMonth.value,
        'birthYear': birthYear.value,
        'about': about.value.trim(),
        'homeCityName': ?homeCity.value,
        'homeStateName': ?homeState.value,
      };

  Future<bool> finish() async {
    if (!step1Ok || !step2Ok || submitting.value) return false;
    submitting.value = true;
    error.value = null;
    try {
      return await _save();
    } finally {
      submitting.value = false;
    }
  }

  Future<bool> _save() async {
    final auth = Get.find<AuthController>();
    final r = await _api.completeOnboarding(profileBody());
    switch (r) {
      case BuddyOk(:final value):
        SocialMeController.maybe?.applyProfile(value);
        auth.markProfileCompleted(gender: value.gender.isEmpty ? (gender.value ?? '') : value.gender);
        SocialMeController.maybe?.refreshQuiet();
        return true;
      case BuddyRefused(:final type, :final message):
        // A retry after a lost answer: the profile was already saved.
        if (type == SocialErrorTypes.identityLocked) {
          await auth.refreshProfile();
          if (auth.user.value?.profileCompleted ?? false) return true;
        }
        error.value = message ?? SocialStrings.failed;
      case BuddyOffline():
        error.value = SocialStrings.offline;
      case BuddyFailed():
        error.value = SocialStrings.failed;
    }
    return false;
  }
}
