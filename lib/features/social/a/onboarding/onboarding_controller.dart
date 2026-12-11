import 'package:get/get.dart';

import '../../../../controllers/auth_controller.dart';
import '../../../../controllers/location_controller.dart';
import '../../../../controllers/user_photos_controller.dart';
import '../../../buddy/shared/buddy_result.dart';
import '../../shared/data/social_me_api.dart';
import '../../shared/social_error_types.dart';
import '../../shared/social_me_controller.dart';
import '../../shared/social_strings.dart';
import '../edit/home_city_sheet.dart';
import '../photos/photos_strings.dart';

abstract final class SocialCatalogDefaults {
  static const List<String> interests = ['Mountains', 'Treks', 'Adventure', 'Food', 'Culture', 'Spiritual', 'Road trips', 'Camping'];
  static const List<String> skills = ['Photographer', 'Driver', 'Cook', 'Tour guide', 'Content creator', 'First aid'];
  static const List<String> aboutExamples = [
    'Hills over beaches. Chai at every stop.',
    'Weekend trekker. Happy to share a cab.',
    'Slow travel, local food, early mornings.',
  ];
}

abstract final class SocialLanguages {
  static const List<String> all = [
    'Hindi',
    'English',
    'Punjabi',
    'Gujarati',
    'Marathi',
    'Bengali',
    'Tamil',
    'Telugu',
    'Kannada',
    'Malayalam',
    'Odia',
    'Assamese',
    'Nepali',
  ];
  static const int min = 1;
  static const int max = 5;

  static bool countOk(int n) => n >= min && n <= max;

  static List<String> normalize(Iterable<String> picked) {
    final chosen = picked.toSet();
    return [
      for (final l in all)
        if (chosen.contains(l)) l,
    ].take(max).toList();
  }
}

abstract final class ProfileRules {
  static const int nameMax = 100;
  static const int aboutMin = 20;
  static const int aboutMax = 150;
  static const int interestsMin = 2;
  static const int interestsMax = 3;
  static const int skillsMin = 2;
  static const int skillsMax = 3;
  static const int oldestYear = 1940;
  static const int adultYears = 18;
  static const int nameChangeDays = 14;

  static List<int> birthYears(DateTime now) => [for (var y = now.year - adultYears; y >= oldestYear; y--) y];

  static bool isAdult(int month, int year, DateTime now) => (now.year * 12 + now.month) - (year * 12 + month) >= adultYears * 12;

  /// Interests and skills are optional: empty is fine, a filled list keeps its min..max.
  static bool listOk(int n, int min, int max) => n == 0 || (n >= min && n <= max);
}

/// Traveller sign-up after the role: the 2 to 3 photos, uploaded before the profile is saved, plus the home city.
class OnboardingController extends GetxController {
  OnboardingController({SocialMeApi api = const SocialMeApi(), UserPhotosController? photos})
      : _api = api,
        photos = photos ?? UserPhotosController();

  final UserPhotosController photos;

  final SocialMeApi _api;

  final _photosSaved = false.obs;
  final submitting = false.obs;
  final error = RxnString();
  final homeCity = RxnString();
  final homeState = RxnString();
  final _homePicked = false.obs;
  Worker? _areaWorker;

  @override
  void onInit() {
    super.onInit();
    if (Get.isRegistered<LocationController>()) {
      final loc = Get.find<LocationController>();
      _applyAreaCity(loc);
      _areaWorker = everAll([loc.autoCity, loc.selectedDistrict], (_) => _applyAreaCity(loc));
    }
    // A reopened app: photos uploaded earlier are already on the server.
    if (!photos.loaded.value) photos.load();
  }

  @override
  void onClose() {
    _areaWorker?.dispose();
    super.onClose();
  }

  // Nearest listed city, never the address lookup: it is already loaded with the district.
  void _applyAreaCity(LocationController loc) {
    if (_homePicked.value) return;
    final area = loc.autoCity.value;
    final district = loc.selectedDistrict.value;
    if (area == null || district == null || area.districtId != district.id) return;
    final city = area.name.trim();
    if (city.isEmpty) return;
    final state = district.stateName?.trim();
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

  bool get photosOk => photos.problem == null && !photos.checking.value && (photos.ready || (_photosSaved.value && !photos.changed));

  bool get ready => photosOk;

  // The refused photo carries its own line.
  String? get missingHint {
    return photosOk || photos.problem != null ? null : PhotosStrings.hint;
  }

  /// Gender and birth are on the account, only the home city is left to send.
  Map<String, dynamic> profileBody() => {
        'homeCityName': ?homeCity.value,
        'homeStateName': ?homeState.value,
      };

  Future<bool> finish() async {
    if (!ready || submitting.value) return false;
    submitting.value = true;
    error.value = null;
    try {
      if (!_photosSaved.value || photos.changed) {
        if (!await photos.save()) return false;
        _photosSaved.value = true;
      }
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
        auth.markProfileCompleted(gender: value.gender.isEmpty ? (auth.user.value?.gender ?? '') : value.gender);
        SocialMeController.maybe?.refreshQuiet();
        return true;
      case BuddyRefused(:final type, :final message)
          when type == SocialErrorTypes.photosRequired:
        _photosSaved.value = false;
        await photos.load();
        error.value = message ?? SocialStrings.failed;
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
