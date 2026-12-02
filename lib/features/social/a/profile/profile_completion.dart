/// Profile completion of the ring (P1, P3) from the real fields. Name, gender and birth date are always set after
/// onboarding (the base); every other field adds its weight once it is filled.
enum ProfileField { photo, about, interests, skills, places, homeCity }

abstract final class ProfileCompletion {
  static const int base = 20;

  static const Map<ProfileField, int> weight = {
    ProfileField.photo: 20,
    ProfileField.about: 15,
    ProfileField.interests: 10,
    ProfileField.skills: 10,
    ProfileField.places: 15,
    ProfileField.homeCity: 10,
  };

  static Set<ProfileField> filled({
    required bool hasPhoto,
    required String about,
    required int interests,
    required int skills,
    required int places,
    required String? homeCity,
  }) =>
      {
        if (hasPhoto) ProfileField.photo,
        if (about.trim().isNotEmpty) ProfileField.about,
        if (interests > 0) ProfileField.interests,
        if (skills > 0) ProfileField.skills,
        if (places > 0) ProfileField.places,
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
