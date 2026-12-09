import 'package:flutter/material.dart';
import '../widgets/legal_page_3d.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return LegalPage3D(
      title: 'Privacy Policy',
      updated: 'Last updated: December 10, 2026',
      intro: 'This Privacy Policy explains what information Bakhli collects, how it is used, and the choices available to you.',
      caption: '© 2026 Bakhli. All rights reserved.',
      sections: [
        _sb('About This Policy',
            'In this Policy, "Bakhli", "we" and "us" mean the Bakhli app and website. "You" means any person who uses Bakhli.'),
        _sp('Information We Collect', [
          'Account details: your mobile number, your name and the role you choose in the app.',
          'Profile and content: photos, descriptions, posts, plans, listings and anything else you add to Bakhli.',
          'Profile photos and languages: the 2 to 3 profile photos and the languages you add to your profile.',
          "Location: your device's location, where you allow it, and locations you add to your content. You can switch location access off in your device settings, though some features may then not work.",
          'Photo check information: if you choose to take a photo check, the information you provide for it through your camera and location, and the result of the check.',
          'Messages and activity: messages, enquiries, requests, replies and other activity between you and other users, including any details that users choose to share with each other.',
          'Details given by members who offer a service: information and documents they provide about themselves and what they offer.',
          'Purchase information: your plan, subscription status and related purchase records.',
          'Device and usage information: standard technical and diagnostic information about your device and how the app or website is used.',
          'Reports: details you submit when you report a user, content or a problem.',
        ]),
        _sp('How We Use Your Information', [
          'To create and maintain your account and to sign you in.',
          'To provide, run and improve the service.',
          'To show your profile and content to other users, in line with your settings.',
          'To enable communication between users.',
          'To send notifications about your account and activity.',
          'To offer the optional photo check and to show a blue tick on your profile.',
          'To send you official messages from Bakhli.',
          'To manage your plan and subscription.',
          'To review content and details, handle reports and prevent misuse or fraud.',
          'To comply with the law.',
        ]),
        _sb('Profile Photos and Photo Check',
            'You add 2 to 3 profile photos. They are shown on your profile to other users. You can change them in the app.\nYou can choose to take a photo check to get a blue tick. For this we use your camera, your location and your profile photos. A blue tick shows that Bakhli approved a photo check. It is not a statement about any person.\nIf a photo check is not approved, we may delete the pictures taken for it. If it is approved, we may keep the result and a photo from it while your account is active. Our authorised team may view this information to review and protect the service. It is not shown to other users.\nThe photo check is optional. By starting it, you agree to the use of your camera, location and profile photos for it, as described in this Policy.'),
        _sb('Official Messages',
            'Bakhli may send you official messages, such as welcome notes and updates, in the Chats tab.'),
        _sb('What Is Publicly Visible',
            'Your profile and the content you add may be visible to other users, depending on your settings and the feature used. Your profile photos, the languages you add and a blue tick, if you have one, are visible to other users. When you contact another user or share something, the people involved can see what you share. You decide what you add and share, and you are responsible for it.'),
        _sb('Who We Share Information With',
            'Information is shared with other users as needed to provide the service, as described above.\nBakhli uses third-party service providers to run the service. Their handling of information is subject to their own terms and privacy policies, and Bakhli is not responsible for their acts.\nPhoto check information may be viewed by our authorised team and handled by service providers that help us run the service. It is not shown to other users.\nInformation may be disclosed where required by law or by any authority, or to protect the rights and safety of users and Bakhli.'),
        _sb('Consent',
            'By using Bakhli, you consent to the collection and use of information as described in this Policy. When you start a photo check, you also agree to the use of the information it needs, as described in this Policy. You can withdraw your consent by deleting your account, after which the service will no longer be available to you.'),
        _sb('Data Retention and Right to Erasure',
            'Information is kept for as long as it is needed to provide the service, or as the law requires. You can delete your account from within the app.\nWhen you delete your account, we may delete your information, including your photo check information, as allowed by law, except where the law requires us to keep it. Some other information may be retained where needed for legal, fraud-prevention or dispute reasons. Content you shared with other users may remain available to them.'),
        _sb('Your Rights',
            'Under applicable law, you may ask to access, correct or erase your personal data, withdraw consent, and raise a grievance, as allowed by law. To do so, use the options in the app or write to the Grievance Officer below.'),
        _sb('Security',
            'We may take reasonable measures to protect information. However, no method of storage or transmission is free of risk, and Bakhli does not promise the protection of any information.'),
        _sb('Children\'s Privacy',
            'Bakhli is intended for people aged 18 and above. Information is not knowingly collected from minors. If you believe a minor has created an account, please write to us at supportbakhli@gmail.com.'),
        _sb('Third-Party Services',
            'Some features rely on third-party services. Your use of them is subject to the terms and privacy policies of those providers.\nPayment details for subscriptions are handled by Google Play, not by Bakhli.'),
        _sb('Changes to This Policy',
            'This Privacy Policy may be updated from time to time. The "Last updated" date at the top shows the latest version. Continued use of Bakhli after an update means you accept the updated Policy.'),
        _sb('Grievance Officer',
            'In accordance with the Information Technology Act and the rules made under it, the contact details of the Grievance Officer are given below:\nGrievance Officer\nEmail: supportbakhli@gmail.com\nGrievances are handled as required by applicable law.'),
        _sb('Contact Us', 'For any questions about this Privacy Policy, please write to us:\nEmail: supportbakhli@gmail.com'),
      ],
    );
  }

  LegalSectionData _sb(String title, String body) => LegalSectionData(title, body: body);

  LegalSectionData _sp(String title, List<String> points) => LegalSectionData(title, bullets: points);
}
