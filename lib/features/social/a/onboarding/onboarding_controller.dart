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

class OnboardingController extends GetxController {
  OnboardingController({SocialMeApi api = const SocialMeApi(), DateTime Function()? clock,
    UserPhotosController? photos,
  })
      : _api = api,
        _clock = clock ?? DateTime.now,
       photos = photos ?? UserPhotosController();

  static const int stepCount = 3;
  static const int photosStep = 2;

  /// Step 3 (bar segment 5): the 2 to 3 photos, uploaded before the profile is saved.
  final UserPhotosController photos;

  final SocialMeApi _api;
  final DateTime Function() _clock;

  final step = 0.obs;
  final _photosSaved = false.obs;
  final gender = RxnString();
  final birthMonth = RxnInt();
  final birthYear = RxnInt();
  final languages = <String>[].obs;
  final about = ''.obs;
  final submitting = false.obs;
  final error = RxnString();
  final homeCity = RxnString();
  final homeState = RxnString();
  final _homePicked = false.obs;
  Worker? _areaWorker;

  List<int> get years => ProfileRules.birthYears(_clock());

  @override
  void onInit() {
    super.onInit();
    if (Get.isRegistered<LocationController>()) {
      final loc = Get.find<LocationController>();
      _applyAreaCity(loc);
      _areaWorker = everAll([loc.autoCity, loc.selectedDistrict], (_) => _applyAreaCity(loc));
    }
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

  bool get languagesOk => SocialLanguages.countOk(languages.length);

  void setLanguages(Iterable<String> picked) {
    languages.assignAll(SocialLanguages.normalize(picked));
  }

  bool get step1Ok => gender.value != null && birthMonth.value != null && birthYear.value != null &&
      !underAge && languagesOk;

  bool get underAge {
    final m = birthMonth.value;
    final y = birthYear.value;
    return m != null && y != null && !ProfileRules.isAdult(m, y, _clock());
  }

  bool get _aboutOk => about.value.trim().length >= ProfileRules.aboutMin && about.value.trim().length <= ProfileRules.aboutMax;

  bool get step2Ok => _aboutOk;

  bool get photosOk => photos.problem == null && !photos.checking.value && (photos.ready || (_photosSaved.value && !photos.changed));

  bool get canNext => switch (step.value) {
    0 => step1Ok,
    1 => step2Ok,
    _ => photosOk,
  };

  String? get missingHint {
    if (canNext) return null;
    if (step.value == 0) {
      if (underAge) return SocialStringsA.adultsOnly;
      return SocialStringsA.step1Missing(name: false, gender: gender.value == null, birth: birthMonth.value == null || birthYear.value == null,
        languages: !languagesOk,
      );
    }
    if (step.value == 1) return SocialStringsA.writeAbout;
    // The refused photo carries its own line.
    return photos.problem != null ? null : PhotosStrings.hint;
  }

  bool next() {
    if (!canNext || step.value >= stepCount - 1) return false;
    step.value++;
    error.value = null;
    if (step.value == photosStep && !photos.loaded.value) photos.load();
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
        'languages': languages.toList(),
    'about': about.value.trim(),
        'homeCityName': ?homeCity.value,
        'homeStateName': ?homeState.value,
      };

  Future<bool> finish() async {
    if (!step1Ok || !step2Ok || !photosOk || submitting.value) return false;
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
        auth.markProfileCompleted(gender: value.gender.isEmpty ? (gender.value ?? '') : value.gender);
        SocialMeController.maybe?.refreshQuiet();
        return true;
      case BuddyRefused(:final type, :final message)
          when type == SocialErrorTypes.photosRequired:
        _photosSaved.value = false;
        step.value = photosStep;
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
