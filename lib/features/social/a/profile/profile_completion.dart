import '../../../../controllers/user_photos_controller.dart';

/// Profile completion of the ring (P1, P3) from the real fields. Name, gender and birth date are always set after
/// onboarding (the base); every other field adds its weight once it is filled.
enum ProfileField { photo, about, interests, skills, homeCity }

abstract final class ProfileCompletion {
  static const int base = 20;

  /// The photo weight counts from [UserPhotosController.min] photos; unknown counts as none.
  static bool hasPhotos(int? count) => (count ?? 0) >= UserPhotosController.min;

  static const Map<ProfileField, int> weight = {
    ProfileField.photo: 25,
    ProfileField.about: 25,
    ProfileField.interests: 10,
    ProfileField.skills: 10,
    ProfileField.homeCity: 10,
  };

  static Set<ProfileField> filled({
    required bool hasPhoto,
    required String about,
    required int interests,
    required int skills,
    required String? homeCity,
  }) =>
      {
        if (hasPhoto) ProfileField.photo,
        if (about.trim().isNotEmpty) ProfileField.about,
        if (interests > 0) ProfileField.interests,
        if (skills > 0) ProfileField.skills,
        if ((homeCity ?? '').trim().isNotEmpty) ProfileField.homeCity,
      };

  static int percent(Set<ProfileField> done) {
    var p = base;
    for (final f in done) {
      p += weight[f] ?? 0;
    }
    return p.clamp(0, 100);
  }
}
