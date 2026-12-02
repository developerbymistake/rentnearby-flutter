import 'package:flutter/material.dart';
import '../design/design.dart';
import '../widgets/legal_page_3d.dart';

// G2: DRAFT text for the owner and a lawyer (COPY_FOR_OWNER.md section 14); never pushed to Website or whatsapp.
class TermsOfServiceScreen extends StatelessWidget {
  const TermsOfServiceScreen({super.key});

  static const String draftLine = 'Draft text, to be checked by a lawyer';

  @override
  Widget build(BuildContext context) {
    return LegalPage3D(
      title: 'Terms of Service',
      updated: 'Last updated: 2 December 2026 · $draftLine',
      art: ListingArt.clipboard,
      intro: 'By using Bakhli you agree to these terms. Please read them once; they are short.',
      caption: '$draftLine.\n© 2026 Bakhli. All rights reserved.',
      sections: [
        _sp('1. About Bakhli', [
          'Platform only – Bakhli helps people plan trips, meet other travellers, and find stays, taxis and jobs at stays. Bakhli is an intermediary. It is not a travel agency, tour operator, hotel, taxi operator or employer, and does not itself provide any trip, stay, ride or job.',
          'Between members – every plan, event, meeting, booking, agreement and payment is made directly and only between the members involved.',
        ]),
        _sp('2. Who can use Bakhli', [
          'Age – you must be 18 or older.',
          'One account – one account per mobile number. Keep your sign-in safe; you are responsible for activity on your account.',
          'Role – an account has one role at a time. A change of role depends on the options in the app and may remove content linked to the earlier role.',
          'True details – the details you give, including your gender and age, must be true.',
        ]),
        _sp('3. Plans, events and meeting people', [
          'Made by members – plans and events are created by members, not by Bakhli. We do not check people, places or plans, and we do not guarantee that a plan or event will happen as described.',
          'Your choice, your risk – deciding to join, meet, travel or share costs with anyone is your own decision and at your own risk. Use your own judgement and follow our Safety Tips.',
          "Owner's choices – the person who creates a plan or event decides who joins, may remove members, and may change or cancel it.",
          'No payments to strangers – never send money, fees or advances to people you meet on Bakhli. Bakhli is not a party to any payment between members.',
        ]),
        _sp('4. Your content and conduct', [
          'Your content – you keep ownership of what you post. You allow Bakhli to show it to other members and inside the app, for free, while it is on Bakhli.',
          "Follow the rules – you agree to follow our Community Guidelines. You must not post false, unlawful, hateful, obscene, threatening or misleading content, harass anyone, sell trips or packages, create fake or multiple accounts, share another person's details without permission, or use the app for any unlawful purpose.",
          "Others' content – do not copy or reuse content of other members without their consent.",
        ]),
        _sp('5. Stays, taxis and jobs', [
          'Posted by members – stays, taxi details and job posts are published by members, who are fully responsible for them and for every licence, registration, permit, insurance and tax they need.',
          'Limited review – any review of details by Bakhli is limited and is not a confirmation, endorsement or guarantee.',
          'Check first – check the stay, host, driver, vehicle, fare, employer and job yourself before you pay or travel.',
        ]),
        _sb('6. Trip information', 'Maps, places, routes, distances, times and fares in the app are suggestions and may be incomplete or out of date. Check conditions yourself before you travel.'),
        _sb('7. Messages and notifications',
            'Bakhli offers chat between members. Messages may remain available to the other member. You agree to receive notifications about your account and activity; you can change them in the app or your phone settings.'),
        _sp('8. Subscriptions', [
          'Through the app store – paid plans are subscriptions bought through the app store. The price, the billing period and any offer are shown before you buy.',
          'Renewal and cancelling – a subscription renews automatically until you cancel it in the app store. Cancelling stops future renewals; paid features stay until the end of the period already paid.',
          'Trials – a trial may be offered to eligible members. If you do not cancel before it ends, the subscription starts at the listed price.',
          "Refunds – Bakhli does not refund a subscription when you cancel, change your role or delete your account, or when content is removed or an account is suspended for breaking these terms. Refunds are handled under the app store's policies.",
          'Payment problems and ending – if a payment fails the app store may retry and then hold the subscription; paid features are unavailable until it is fixed. When a paid plan ends, its paid features end, and items beyond the free limits may become unavailable until you subscribe again or remove them.',
          "Changes – Bakhli may change plans, prices or features. Changes for existing subscribers follow the app store's rules.",
        ]),
        _sb('9. Review, removal and suspension',
            'Bakhli may review, hide or remove any content, and may limit, suspend or close any account that breaks these terms or harms others, at any time, with or without notice. Fees already paid are not refunded in such cases.'),
        _sb('10. Disclaimer and limitation of liability',
            'Bakhli is provided "as is" and "as available". To the fullest extent the law allows, Bakhli, its owner, developers and administrators are not liable for the conduct of any member, for any meeting, trip, plan, event, stay, ride, job or payment between members, for content posted by members or taken from third parties, or for any indirect or consequential loss. Where liability cannot be excluded, it is limited to the amount you paid to Bakhli in the three months before the claim. Nothing here limits a right you have under law that cannot be limited.'),
        _sb('11. Indemnity',
            'You agree to indemnify Bakhli, its owner, developers and administrators against any claim, loss or expense arising from your content, your dealings with other members, any stay, vehicle or job you list, or your breach of these terms or of any law.'),
        _sb('12. Deleting your account', 'You can delete your account in the app at any time. Some information may be kept, as explained in the Privacy Policy.'),
        _sb('13. Governing law', 'These terms are governed by the laws of India. Disputes are subject to the exclusive jurisdiction of the competent courts of [city, to be confirmed], India.'),
        _sb('14. Changes to these terms', 'We may update these terms. The new version will be in the app with an updated date. Using Bakhli after an update means you accept it.'),
        _sb('15. Contact us', 'supportbakhli@gmail.com'),
      ],
    );
  }

  LegalSectionData _sb(String title, String body) => LegalSectionData(title, body: body);

  LegalSectionData _sp(String title, List<String> points) => LegalSectionData(title, bullets: points);
}
