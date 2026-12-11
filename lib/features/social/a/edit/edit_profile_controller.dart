import 'package:get/get.dart';

import '../../../../config/error_messages.dart';
import '../../../../controllers/auth_controller.dart';
import '../../../buddy/shared/buddy_json.dart';
import '../../../buddy/shared/buddy_result.dart';
import '../../shared/data/social_me_api.dart';
import '../../shared/social_error_types.dart';
import '../../shared/social_me_controller.dart';
import '../../shared/social_models.dart';
import '../../shared/social_strings.dart';
import '../onboarding/onboarding_controller.dart';

class EditProfileController extends GetxController {
  EditProfileController({SocialMeApi api = const SocialMeApi()}) : _api = api;

  final SocialMeApi _api;

  final original = Rxn<MyProfile>();
  final name = ''.obs;
  final about = ''.obs;
  final interests = <String>[].obs;
  final skills = <String>[].obs;
  final languages = <String>[].obs;
  final homeCity = RxnString();
  final homeState = RxnString();
  final nameLockedUntil = Rxn<DateTime>();
  final saving = false.obs;
  final loading = false.obs;
  final loadFailed = false.obs;

  // A pick no longer in the catalog stays as a tile so an older profile can still remove it.
  static List<String> _withPicked(List<String> options, List<String> picked) => [...options, ...picked.where((p) => !options.contains(p))];

  List<String> get interestOptions {
    final c = SocialMeController.maybe?.catalog.interests ?? const <String>[];
    return _withPicked(c.isEmpty ? SocialCatalogDefaults.interests : c, interests);
  }

  List<String> get skillOptions {
    final c = SocialMeController.maybe?.catalog.skills ?? const <String>[];
    return _withPicked(c.isEmpty ? SocialCatalogDefaults.skills : c, skills);
  }

  List<String> get aboutExamples {
    final c = SocialMeController.maybe?.catalog.aboutExamples ?? const <String>[];
    return c.isEmpty ? SocialCatalogDefaults.aboutExamples : c;
  }

  @override
  void onInit() {
    super.onInit();
    final p = SocialMeController.maybe?.profile;
    if (p != null) {
      seed(p);
    } else {
      reload();
    }
  }

  Future<void> reload() async {
    loading.value = true;
    loadFailed.value = false;
    final r = await _api.me();
    loading.value = false;
    final p = r.valueOrNull?.profile;
    if (p == null) {
      loadFailed.value = true;
      return;
    }
    seed(p);
  }

  // original last: the screen's text sync listens to it and must see the seeded values.
  void seed(MyProfile p) {
    name.value = p.name;
    about.value = p.about;
    interests.assignAll(p.interests);
    skills.assignAll(p.skills);
    languages.assignAll(p.languages);
    homeCity.value = p.homeCity;
    homeState.value = p.homeState;
    nameLockedUntil.value = p.nameLockedAt(DateTime.now()) ? p.nameChangeAllowedAt : null;
    original.value = p;
  }

  bool get nameLocked => nameLockedUntil.value != null;

  void _lockName(DateTime? until) {
    final p = original.value;
    if (p == null) return;
    seed(p.withNameChangeAllowedAt(until ?? DateTime.now().toUtc().add(const Duration(days: ProfileRules.nameChangeDays))));
  }

  static bool _sameList(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  Map<String, dynamic> changedBody() {
    final p = original.value;
    if (p == null) return const {};
    return {
      if (!nameLocked && name.value.trim() != p.name) 'name': name.value.trim(),
      if (about.value.trim() != p.about) 'about': about.value.trim(),
      if (!_sameList(interests, p.interests)) 'interests': interests.toList(),
      if (!_sameList(skills, p.skills)) 'skills': skills.toList(),
      if (!_sameList([...languages]..sort(), [...p.languages]..sort()))
        'languages': languages.toList(),
      if ((homeCity.value ?? '') != (p.homeCity ?? '') || (homeState.value ?? '') != (p.homeState ?? '')) ...{
        'homeCityName': homeCity.value,
        'homeStateName': homeState.value,
      },
    };
  }

  int get changeCount {
    final b = changedBody();
    return b.length - (b.containsKey('homeStateName') ? 1 : 0);
  }

  // A saved shorter line stays valid until it is edited.
  bool get aboutValid {
    final text = about.value.trim();
    // Optional at sign up: empty stays saveable until an About has been written.
    if (text.isEmpty) return original.value?.about.trim().isEmpty ?? false;
    return text == (original.value?.about.trim()) || text.length >= ProfileRules.aboutMin;
  }

  bool get valid =>
      name.value.trim().isNotEmpty &&
      name.value.trim().length <= ProfileRules.nameMax &&
      aboutValid &&
      ProfileRules.listOk(interests.length, ProfileRules.interestsMin, ProfileRules.interestsMax) &&
      ProfileRules.listOk(skills.length, ProfileRules.skillsMin, ProfileRules.skillsMax) &&
      languagesValid;

  // A profile may have no language yet: it can still save its other edits until the user touches Languages.
  bool get languagesValid =>
      SocialLanguages.countOk(languages.length) ||
      (languages.isEmpty && (original.value?.languages.isEmpty ?? false));

  bool get canSave => !saving.value && changeCount > 0 && valid;

  void toggleInterest(String v) {
    if (interests.remove(v)) return;
    if (interests.length < ProfileRules.interestsMax) interests.add(v);
  }

  void setLanguages(Iterable<String> picked) {
    languages.assignAll(SocialLanguages.normalize(picked));
  }

  void toggleSkill(String v) {
    if (skills.remove(v)) return;
    if (skills.length < ProfileRules.skillsMax) skills.add(v);
  }

  void addAboutLine(String line) {
    final cur = about.value.trim();
    final next = cur.isEmpty ? line : '$cur $line';
    about.value = next.length > ProfileRules.aboutMax ? next.substring(0, ProfileRules.aboutMax) : next;
  }

  void _restore(Map<String, dynamic> edits) {
    if (edits['about'] is String) about.value = edits['about'] as String;
    if (edits['interests'] is List) interests.assignAll((edits['interests'] as List).cast<String>());
    if (edits['skills'] is List) skills.assignAll((edits['skills'] as List).cast<String>());
    if (edits['languages'] is List)
      languages.assignAll((edits['languages'] as List).cast<String>());
    if (edits.containsKey('homeCityName')) {
      homeCity.value = edits['homeCityName'] as String?;
      homeState.value = edits['homeStateName'] as String?;
    }
  }

  Future<String?> save() async {
    if (!canSave) return null;
    saving.value = true;
    try {
      final r = await _api.updateProfile(changedBody());
      switch (r) {
        case BuddyOk(:final value):
          seed(value);
          SocialMeController.maybe?.applyProfile(value);
          if (Get.isRegistered<AuthController>()) Get.find<AuthController>().refreshProfile();
          return null;
        case BuddyRefused(:final type, :final data, :final waitSeconds) when type == SocialErrorTypes.nameChangeTooSoon:
          final edits = changedBody()..remove('name');
          _lockName(BuddyJson.time(data['nextAllowedAt'] ?? data['nameChangeAllowedAt']));
          _restore(edits);
          return ErrorMessages.limitLine(waitSeconds);
        case BuddyRefused():
          return ErrorMessages.messageFor(r, action: ErrorAction.editProfile, fallback: SocialStrings.failed) ?? '';
        case BuddyOffline():
          return SocialStrings.offline;
        case BuddyFailed():
          return SocialStrings.failed;
      }
    } finally {
      saving.value = false;
    }
  }
}
