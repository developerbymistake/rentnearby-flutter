// Copy of PV1 / PV2 / PVe (COPY_FOR_OWNER.md section 8 and 10).
abstract final class ProfileViewsStrings {
  static const String title = 'Profile Views';
  static const String line = 'People who opened your profile';
  static const String window = 'in the last 30 days';
  static String viewedYou(int n) => n == 1 ? '1 person viewed you' : '$n people viewed you';
  static const String unlock = 'Unlock';
  static const String plus = 'Plus';
  static String pillLabel(int n) => n == 1 ? '1 profile view' : '$n profile views';
  static const String lockedCard = 'Someone viewed your profile';
  static const String noViews = 'No one has viewed your profile yet.';
}
