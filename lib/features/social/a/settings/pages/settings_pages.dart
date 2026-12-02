import '../../../../../screens/profile_screen.dart';
import 'about_screen.dart';
import 'community_guidelines_screen.dart';
import 'help_support_screen.dart';
import 'send_feedback_screen.dart';

/// The Settings pages P11, G3, G5, G6 open on the global navigator like Privacy and Terms (no route table entry).
abstract final class SettingsPages {
  static void openFeedback() => ProfileActions.openPage(const SendFeedbackScreen());

  static void openGuidelines() => ProfileActions.openPage(const CommunityGuidelinesScreen());

  static void openHelp() => ProfileActions.openPage(const HelpSupportScreen());

  static void openAbout() => ProfileActions.openPage(const AboutScreen());
}
