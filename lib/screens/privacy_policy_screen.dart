import 'package:flutter/material.dart';
import '../design/design.dart';
import '../widgets/legal_page_3d.dart';

// G1 / G1b: DRAFT text for the owner and a lawyer (COPY_FOR_OWNER.md section 14); never pushed to Website or whatsapp.
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  static const String draftLine = 'Draft text, to be checked by a lawyer';

  @override
  Widget build(BuildContext context) {
    return LegalPage3D(
      title: 'Privacy Policy',
      updated: 'Last updated: 2 December 2026 · $draftLine',
      art: ListingArt.key,
      intro: 'Your privacy matters to us. This policy explains in simple words what Bakhli collects, why we use it, who can see it and the choices you have.',
      caption: '$draftLine.\n© 2026 Bakhli. All rights reserved.',
      sections: [
        _sp('1. What we collect', [
          'Account – your mobile number, your name and the role you choose in the app.',
          'Profile – what you choose to add, such as a photo, gender, birth date, home city, a short description and your interests.',
          'Activity in the app – what you create, join, ask to join or share, such as trips, plans, events, posts, listings and requests, and the people you connect with.',
          'Messages and reports – messages you send or receive in the app, and reports you make.',
          'Location – your device location while you use the app, to find your city and show things near you. You can turn it off in your phone settings.',
          'Owner and driver details – if you offer a stay, a taxi or a job, the details you give about yourself, the stay, the vehicle or the job, including identity, licence, registration and tax details where asked.',
          'Subscription – your plan, its status and purchase records. Card and bank details are handled by the app store, not by us.',
          'Device and usage – device and notification identifiers, app version and how you use the app, to keep it working and safe.',
          'Website visits – standard technical information that our website and its service providers may receive.',
        ]),
        _sp('2. How we use it', [
          'Run the app – create your account, sign you in, and show you trips, plans, events, people, stays and taxis.',
          'Connect people – let you find, contact and plan with other members, in line with your settings.',
          'Keep people safe – review reports, check owner and driver details, and prevent misuse or fraud.',
          'Tell you things – send notifications about your account, requests, plans, messages and subscription. You can change them in Settings.',
          'Improve the app – understand what works and fix problems.',
          'Follow the law – meet our legal duties.',
        ]),
        _sp('3. Who can see it', [
          'Other members – see your profile and what you choose to share, such as plans and events you make visible to them, in line with your settings.',
          'People you plan with – members of a plan or event you join can see your profile and your messages in its group.',
          "Profile visits – when you open another member's profile, we may keep a record of the visit for a limited time. That member may see that their profile was viewed and, depending on their account, who viewed it.",
          'Contact details – your phone number is shown to others only where you choose to show it, or where you send an enquiry or a booking request.',
          'Service providers – trusted companies that help us with hosting, sign-in messages, notifications, maps and places, image storage and subscription billing, under their own terms.',
          'When the law requires it – a court or a government authority, or to protect the rights and safety of members and Bakhli.',
          'We do not sell your personal data.',
        ]),
        _sp('4. Your choices and rights', [
          'Settings – you control who can see your profile, who can message you, your contact visibility, blocked people and notifications.',
          'Your rights – as provided under the Digital Personal Data Protection Act, 2023 and other applicable law, you may ask to access, correct or erase your personal data, withdraw consent, and raise a grievance. Use the options in the app or write to the Grievance Officer below. You may also approach the Data Protection Board of India where the law allows.',
          'Consent – by using Bakhli you consent to this policy. You can withdraw it by deleting your account; some features will then no longer be available.',
        ]),
        _sp('5. How long we keep it', [
          'While your account is active – we keep your data as long as needed to run the service.',
          'Older activity – some content, such as old messages and notifications, is removed automatically after a period of time.',
          'After you delete your account – we delete or anonymise your data within [number of days, to be confirmed], except what we must keep for legal, accounting, safety or fraud-prevention reasons, or to handle disputes. Messages and reports you exchanged with others may remain visible to them.',
        ]),
        _sb('6. Security', 'We take reasonable steps to protect your data. No method of storage or transmission is free of risk. If a personal data breach happens, we will act as the law requires.'),
        _sb('7. Children', 'Bakhli is for people aged 18 and above. We do not knowingly collect data from minors. If you think a minor has an account, write to us.'),
        _sb('8. Changes to this policy', 'We may update this policy. The "Last updated" date will change, and we may tell you in the app about important changes.'),
        _sb('9. Grievance Officer',
            'In accordance with the Information Technology Act, 2000 and the rules made under it:\n\nGrievance Officer: [name, to be confirmed]\nEmail: supportbakhli@gmail.com\n\nWe acknowledge a grievance within 24 hours and aim to resolve it within 15 days.'),
        _sb('10. Contact us', 'Questions about this policy: supportbakhli@gmail.com'),
      ],
    );
  }

  LegalSectionData _sb(String title, String body) => LegalSectionData(title, body: body);

  LegalSectionData _sp(String title, List<String> points) => LegalSectionData(title, bullets: points);
}
