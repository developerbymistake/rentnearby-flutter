// Copy of Settings P8-P11 and the pages G3, G5, G6 (COPY_FOR_OWNER.md sections 8 and 14). Legal text is a DRAFT.
import '../../../buddy/shared/buddy_format.dart';

abstract final class SettingsStrings {
  static const String title = 'Settings';

  static const String plusName = 'Bakhli Plus';
  static String plusFreeLine(int? plans, int? events, [int? rides]) => plans == null || events == null
      ? 'More plans, events and rides, women-only plans'
      : rides == null || rides <= 0
          ? '$plans plans, $events events, women-only plans'
          : '$plans plans, $events events, $rides rides, women-only plans';
  static const String plusActive = 'Active';
  static const String getPlus = 'Get Plus';
  static const String manage = 'Manage';

  static const String perksLabel = 'PLUS PERKS';
  static const String travelMode = 'Travel mode';
  static const String travelModeLine = 'See events in any district';
  static const String plusBadge = 'Plus badge';
  static const String plusBadgeLine = 'Show a crown on my profile';
  static const String plusTag = 'Plus';

  static const String accountLabel = 'ACCOUNT';
  static const String phone = 'Phone';
  static const String change = 'Change';
  static const String contactVisible = 'Contact visible to public';

  static const String privacyLabel = 'PRIVACY';
  static const String profileVisibility = 'Profile visibility';
  static const String whoCanMessage = 'Who can message me';
  static const String blockedPeople = 'Blocked people';
  static String blocked(int n) => '$n blocked';
  static const String blockedNone = 'None';
  static const String safetyTips = 'Safety tips';

  static const String everyone = 'Everyone';
  static const String friendsOnly = 'Friends only';
  static const String everyoneProfileLine = 'Anyone on Bakhli can see your full profile.';
  static const String friendsProfileLine = 'Others see only your photo, name and age.';
  static const String everyoneMessageLine = 'New people land in Requests first';
  static const String save = 'Save';
  static const String saved = 'Saved';

  static const String notificationsLabel = 'NOTIFICATIONS';
  static const String notifications = 'Notifications';
  static const String notificationsLine = 'Messages, requests, plans';

  static const String supportLabel = 'SUPPORT';
  static const String contactSupport = 'Contact support';
  static const String sendFeedback = 'Send feedback';
  static const String sendFeedbackLine = 'Tell us what to improve';
  static const String rateApp = 'Rate app';
  static const String shareApp = 'Share app';

  static const String aboutLabel = 'ABOUT';
  static const String privacyPolicy = 'Privacy Policy';
  static const String terms = 'Terms of Service';
  static const String about = 'About';
  static String version(String v) => 'Version $v';
  static const String logout = 'Logout';
  static const String deleteAccount = 'Delete account';

  static const String notifyTitle = 'Notifications';
  static const String notifyMessages = 'Messages';
  static const String notifyFriends = 'Friend requests';
  static const String notifyFriendsLine = 'New requests and accepts';
  static const String notifyPlans = 'Plan and event updates';
  static const String notifyPlansLine = 'Requests, accepted, changed';
  static const String notifyNear = 'Plans and events near me';
  static const String notifyNearLine = 'New ones near you';
  static const String notifyViews = 'Profile views';
  static const String notifyViewsLine = 'Once a day, how many viewed you';
  static const String notifyFooter = 'You always get messages from people you are in a plan or event with.';

  static const String feedbackTitle = 'Send feedback';
  static const String feedbackHead = 'We hear you';
  static const String feedbackSub = 'Tell us what to improve';
  static const String feedbackHint = 'Write your feedback here…';
  static String feedbackLeft(int n) => '$n left';
  static const String submit = 'Submit';
  static const String feedbackSent = 'Thanks. We read every message.';
  static const String feedbackFailed = 'Could not send. Try again.';
  static String feedbackTooSoon(DateTime? next) =>
      'You can send feedback once a week. Try again ${next == null ? 'later' : 'on ${BuddyFormat.dayMonth(next.toLocal())}'}.';
  static const String feedbackSymbols = 'Remove emoji and special symbols.';
  static String feedbackTooShort(int min) => 'Write at least $min characters.';
}
