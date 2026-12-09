// G3 Community Guidelines, G5 Help and Support, G6 About.
abstract final class PagesStrings {
  static const String guidelinesTitle = 'Community Guidelines';
  static const String guidelinesIntro = 'We want every plan and event to feel friendly and respectful. These simple rules apply to everyone.';
  static const List<({String title, String line, bool danger})> guidelines = [
    (title: 'Be respectful', line: 'Treat everyone kindly. No harassment, hate, threats or unwanted advances.', danger: false),
    (title: 'Be truthful', line: 'Use your real name, photo, age and gender, and describe your plan or event honestly.', danger: false),
    (title: 'Plans and events must be real', line: 'Only post plans you really intend to do. Cancel in time if things change.', danger: false),
    (title: 'No payments between members', line: 'Do not ask for or send money, fees, deposits or advances to people you meet here. Share costs in person.', danger: true),
    (title: 'No selling trips', line: 'Bakhli is for people planning together, not for agents, packages or promotions.', danger: true),
    (title: 'Keep private details private', line: 'Do not post phone numbers, addresses, links or other contact details in public text. Do not share passport, bank or one-time password details.', danger: false),
    (title: "Respect the plan's rules", line: 'Some plans are for women only or men only. Do not try to join a plan that is not for you, and respect the owner\'s choices.', danger: false),
    (title: 'Friend requests are for real connections', line: 'Do not spam requests or messages.', danger: false),
    (title: 'Take care when you meet', line: 'Follow our Safety Tips when you meet someone for the first time.', danger: false),
    (title: 'Report problems', line: 'Use Report on a plan, an event, a chat or a person, and Block anyone you do not want to hear from. We may review reports. Content that breaks these rules may be removed, and accounts may be limited or suspended.', danger: false),
  ];

  static const String helpTitle = 'Help & Support';
  static const String helpHead = 'Need help?';
  static const String helpLine = 'Write to us. We reply as soon as we can.';
  static const String contactSupport = 'Contact support';
  static const String sendFeedback = 'Send feedback';
  static const List<({String group, List<({String q, String a})> items})> faq = [
    (group: 'ACCOUNT', items: [
      (q: 'How do I change my phone number?', a: 'Go to Profile, Settings, Account and tap Change.'),
      (q: 'Who can see my profile?', a: 'You choose in Settings, Profile visibility: Everyone, or Friends only.'),
      (q: 'How do I delete my account?', a: 'Go to Profile, Settings and tap Delete account. Your photo check information may be deleted too, as allowed by law. This cannot be undone.'),
      (q: 'What is the blue tick?', a: 'A blue tick shows that Bakhli approved a photo check. It is not a statement about the person. Please use your own care when you chat, meet or travel with anyone.'),
      (q: 'Who can see my photos?', a: 'Your profile photos are shown to other users. Photo check information is not shown to other users.'),
    ]),
    (group: 'PLANS AND EVENTS', items: [
      (q: 'How do I join a plan?', a: 'Open a public plan and tap Request to join. The owner accepts or declines. If a friend made the plan for friends, you can join with one tap.'),
      (q: 'How many plans can I create?', a: 'Free accounts can have a few active plans and events at a time; Bakhli Plus raises the limits. Your numbers are in Settings, Plans & Billing.'),
      (q: 'Can I change a plan later?', a: 'Yes. Open your plan, tap the menu and Edit plan. The city, who can join and the plan type cannot be changed.'),
      (q: 'Why can I not join a plan?', a: 'It may be full, for women only or men only, or the owner may have many requests waiting. The page tells you why.'),
      (q: 'Why is my plan locked?', a: 'When Plus ends, plans above the free limit are locked. Subscribe again or delete a plan to unlock it.'),
    ]),
    (group: 'FRIENDS', items: [
      (q: 'How do I add a friend?', a: 'Open their profile and tap Add friend. When they accept, you are friends.'),
      (q: 'Can I take back a request?', a: 'Yes. Go to Profile, Sent requests and tap Withdraw.'),
      (q: 'Why can I not send more requests?', a: 'There is a daily limit. The app shows when you can send the next one.'),
    ]),
    (group: 'SUBSCRIPTION', items: [
      (q: 'What does Bakhli Plus give me?', a: 'More plans and events, women-only plans and events, more friend requests, Travel mode for events, Profile views and the Plus badge. See Settings, Plans & Billing.'),
      (q: 'How do I cancel?', a: 'Cancel anytime in Google Play, Subscriptions. Plus stays until the end of the month you paid for.'),
      (q: 'I paid but do not have Plus.', a: 'Open Plans & Billing and tap Restore purchases. If it still does not work, contact support.'),
    ]),
    (group: 'SAFETY', items: [
      (q: 'How do I report or block someone?', a: 'Use the menu on their profile, the plan page or the chat.'),
      (q: 'Someone asked me for money.', a: 'Do not pay. Report them. Bakhli does not ask members to pay each other.'),
    ]),
  ];

  static const String aboutTitle = 'About';
  static const String appName = 'Bakhli';
  static String version(String v, String? build) => build == null || build.isEmpty ? 'Version $v' : 'Version $v ($build)';
  static const String tagline = 'Plan trips and meet people to travel with.';
  static const String privacy = 'Privacy Policy';
  static const String terms = 'Terms of Service';
  static const String rate = 'Rate the app';
  static const String footer = 'Made in India\n© 2026 Bakhli';
}
