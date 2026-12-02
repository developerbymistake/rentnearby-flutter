import 'package:flutter/material.dart';
import '../design/design.dart';
import '../widgets/legal_page_3d.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return LegalPage3D(
      title: 'Privacy Policy',
      updated: 'Last updated: December 2, 2026',
      art: ListingArt.key,
      intro: 'This Privacy Policy explains what information Bakhli collects, how it is used, and the choices available to you.',
      caption: '© 2026 Bakhli. All rights reserved.',
      sections: [
        _sb('About This Policy',
            'In this Policy, "Bakhli", "we" and "us" mean the Bakhli app and website. "You" means any person who uses Bakhli.'),
        _sp('Information We Collect', [
          'Account details: your mobile number, your name and the role you choose in the app.',
          'Profile and content: photos, descriptions, posts, plans, listings and anything else you add to Bakhli.',
          "Location: your device's location, where you allow it, and locations you add to your content. You can switch location access off in your device settings, though some features may then not work.",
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
          'To manage your plan and subscription.',
          'To review content and details, handle reports and prevent misuse or fraud.',
          'To comply with the law.',
        ]),
        _sb('What Is Publicly Visible',
            'Your profile and the content you add may be visible to other users, depending on your settings and the feature used. When you contact another user or share something, the people involved can see what you share. You decide what you add and share, and you are responsible for it.'),
        _sb('Who We Share Information With',
            'Information is shared with other users as needed to provide the service, as described above.\nBakhli uses third-party service providers to run the service. Their handling of information is subject to their own terms and privacy policies, and Bakhli is not responsible for their acts.\nInformation may be disclosed where required by law or by any authority, or to protect the rights and safety of users and Bakhli.'),
        _sb('Consent',
            'By using Bakhli, you consent to the collection and use of information as described in this Policy. You can withdraw your consent by deleting your account, after which the service will no longer be available to you.'),
        _sb('Data Retention and Right to Erasure',
            'Information is kept for as long as it is needed to provide the service, or as the law requires. You can delete your account from within the app.\nWhen you delete your account, your request is handled in line with this Policy and applicable law. Some information may be retained where needed for legal, safety, fraud-prevention or dispute reasons. Content you shared with other users may remain available to them.'),
        _sb('Your Rights',
            'Under applicable law, you may ask to access, correct or erase your personal data, withdraw consent, and raise a grievance. To do so, use the options in the app or write to the Grievance Officer below.'),
        _sb('Security',
            'Reasonable measures are taken to protect information. However, no method of storage or transmission is completely secure, and Bakhli cannot guarantee the security of any information.'),
        _sb('Children\'s Privacy',
            'Bakhli is intended only for people aged 18 and above. Information is not knowingly collected from minors. If you believe a minor has created an account, please write to us at supportbakhli@gmail.com.'),
        _sb('Third-Party Services',
            'Some features rely on third-party services. Your use of them is subject to the terms and privacy policies of those providers.\nPayment details for subscriptions are handled by the app store you use to subscribe, not by Bakhli.'),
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
