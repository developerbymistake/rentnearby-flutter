import 'package:flutter/material.dart';
import '../design/design.dart';
import '../widgets/legal_page_3d.dart';

class TermsOfServiceScreen extends StatelessWidget {
  const TermsOfServiceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return LegalPage3D(
      title: 'Terms of Service',
      updated: 'Last updated: December 2, 2026',
      art: ListingArt.clipboard,
      intro: 'By using Bakhli, you agree to these Terms of Service. If you do not agree, please do not use Bakhli.',
      caption: '© 2026 Bakhli. All rights reserved.',
      sections: [
        _sb('About Bakhli',
            'In these Terms, "Bakhli", "we" and "us" mean the Bakhli app and website. "You" means any person who uses Bakhli.\nBakhli is a digital platform that helps users plan trips and connect with each other directly.\nBakhli is only an intermediary. Bakhli is not an agent, employer, hotel, travel agency, tour operator, event organiser or taxi operator, and does not itself provide any stay, ride, job, trip, event or other service. Bakhli is not a party to anything between users. All arrangements, including enquiries, offers, bookings, plans, meetups, agreements and payments, take place directly and only between the users concerned.'),
        _sb('Eligibility',
            'Bakhli is only for people who are 18 years of age or older. By creating an account, you confirm that you meet this requirement.'),
        _sb('Your Account and Role',
            'Each mobile number may be linked to one Bakhli account. You are solely responsible for the security of your account and for all activity on it. Bakhli is not responsible for any loss arising from unauthorised access to your account.\nYou choose one role in the app. Any change of role is subject to the options available in the app and may remove the content linked to your earlier role.\nThe information and content you provide are given by you voluntarily, and you are solely responsible for them, including for having the right to provide them.'),
        _sp('Listing and Posting Rules', [
          'All details must be accurate, complete and truthful.',
          'Photos must be genuine images of what is shown.',
          'You must have the right to post everything you post, and each listing must be real and posted only once.',
          'Members who offer a stay, a ride, a job or any other service must hold every licence, registration, permit, insurance and permission the law requires, and must give true and correct details.',
          'Job posts must be genuine and lawful and must not ask candidates for money of any kind.',
        ]),
        _sp('Prohibited Conduct', [
          'Submitting false, inaccurate or misleading information.',
          'Creating multiple accounts, impersonating anyone or misrepresenting your identity.',
          "Sharing another person's personal details without their permission.",
          'Copying, scraping or extracting content from Bakhli, or using bots or automated tools.',
          'Manipulating ratings, activity or any feature of Bakhli.',
          'Interfering with the security or working of Bakhli.',
          'Using the contact details of other users for anything other than the purpose for which they were shared.',
          'Spam, harassment, threats, or conduct that is harmful or disrespectful toward other users.',
          "Posting content that is unlawful, obscene, hateful, defamatory, threatening or that invades the privacy of another person.",
          'Using Bakhli for any unlawful purpose, or for any purpose other than its intended use.',
          'Bakhli may investigate and take any action it considers appropriate against a violation.',
        ]),
        _sb('User Information and Listings',
            'All content on Bakhli, including profiles, listings, posts, plans and events, is published by users themselves. Its accuracy, legality and availability are the sole responsibility of the user who posted it.\nOther users are independent persons and are not employees, agents or representatives of Bakhli. Bakhli does not carry out background checks or verify the identity of users, or the truth of any profile, listing or detail, beyond basic account requirements. Any review that Bakhli may carry out is limited and is not a confirmation that any person, document, licence, vehicle, stay or offer is genuine, lawful, valid or current. Nothing on Bakhli is an endorsement, confirmation, rating or guarantee of any person, place, vehicle or offer.'),
        _sb('Plans, Events and Meetups',
            'Plans, events, meetups and trips on Bakhli are created and run by users. Bakhli does not organise, supervise, check or control them, and does not guarantee that they will happen, who will attend, or how anyone will behave. Joining, hosting or attending any plan, event or meetup is entirely your own decision and at your own risk.'),
        _sb('Personal Safety and Assumption of Risk',
            'Travel, meeting people and taking part in activities carry risks, including injury, illness, death, loss, theft and disputes. You alone are responsible for judging the safety and suitability of any person, plan, place, stay, ride or activity, for taking precautions, and for following local laws and advisories. You voluntarily accept all such risks.\nBakhli has no obligation to monitor or mediate between users, except where the law requires.'),
        _sb('Trip and Map Information',
            'Trip plans, maps, places, routes, distances, times, fares and other information on Bakhli are suggestions only. They may come from third-party sources and may be incomplete, inaccurate or out of date. Check road, weather and local conditions yourself before you travel. You use them at your own discretion and risk.'),
        _sb('No Advice',
            'Content on Bakhli is for general information only and is not professional, legal, medical, safety or travel advice. Use your own judgment.'),
        _sb('Enquiries, Bookings and Payments',
            'Enquiries, offers, replies and bookings are communications between users. Any arrangement is made only between the users concerned.\nAny payment between users, including any advance, is made directly between them, outside Bakhli. Bakhli is not a party to such payments and is not responsible for any payment, refund, cancellation, no-show or dispute between users.'),
        _sb('Responsibility of Members Who Offer a Service',
            'If you offer a stay, a ride, a job or any other service, all responsibility for your details, documents, licences, permits, insurance and taxes, for the stay, vehicle or service itself, for the safety of the people who use it, for any payment you ask for or receive, and for compliance with every applicable law, lies fully and only with you.\nBakhli may reject, hide or remove your content, and may suspend your account, if any of your details appear missing, false or no longer valid. Fees already paid are not refunded in such cases.'),
        _sb('Check Before You Pay or Travel',
            'Check every person, stay, vehicle, job, plan and price yourself before you pay anything, meet anyone or travel. Do not make advance payments unless you are sure.\nAny decision to visit, meet, travel, pay, take a job, join a plan or enter into any arrangement is made entirely at your own discretion and risk.'),
        LegalSectionData('Plans and Subscriptions', body: 'Users may choose a paid plan with the features shown in the app.', bullets: [
          'Paid plans are subscriptions bought through the app store. The price, the billing period and any offer are shown before you buy.',
          'A subscription renews automatically until you cancel it in the subscription settings of the app store. Cancelling stops future renewals, and your plan stays active until the end of the period already paid for.',
          'A trial may be offered to eligible users, as shown at the time of purchase. If you do not cancel before the trial ends, the subscription starts at the listed price.',
          'All payments are made to and processed by the app store under its own terms.',
          "Bakhli does not give refunds, including when you cancel, change your role, delete your account, or when content is removed or an account is suspended. Refund requests are handled under the app store's policies, and Bakhli is not responsible for decisions made by the app store.",
          'When a paid plan ends or a payment fails, paid features are no longer available.',
          'Bakhli may change plans, prices, features or offers at any time.',
        ]),
        _sb('App Store',
            'The app store through which you get Bakhli is not a party to these Terms and is not responsible for Bakhli or its content.'),
        _sb('Contact Visibility',
            'Depending on your settings and the feature used, your name, contact details and content may be shown to other users, and are shared with the users you contact. Where the app allows it, you can control this in your settings.'),
        _sb('Chat and Notifications',
            'Messages you send may remain available to the other user. You agree to receive notifications about your account and activity, and you can turn them off in your phone settings.'),
        _sb('Your Content',
            'Ownership of your content remains with you. By adding any content to Bakhli, you grant Bakhli a worldwide, non-exclusive, royalty-free right to host, store, use, copy, adapt, display and share that content to run, improve and promote Bakhli. You alone are responsible for your content and for making sure it does not break any law or anyone\'s rights.'),
        _sb('Intellectual Property',
            'The Bakhli name, design and software belong to Bakhli. Users must not copy or use content posted by other users without their consent.'),
        _sb('Review, Rejection and Removal',
            'Bakhli may review, reject, hide or remove any content at its sole discretion, at any time, without notice and without liability. Fees already paid are not refunded in such cases.'),
        _sb('Account Suspension',
            'Bakhli may restrict, suspend or terminate any account at any time, with or without notice or reason, and without liability. Termination may result in the loss of your account and your content.'),
        _sb('Service Changes',
            'Bakhli may change, suspend or stop any part of the service at any time, and is not liable for doing so. Bakhli makes no promise about the availability of any feature or content.'),
        _sb('Scope of Responsibility',
            "Bakhli's role is limited to providing information and enabling communication between users. Any arrangement that follows, including enquiries, bookings, agreements, payments, stays, rides, jobs, journeys, plans, events, meetings and other dealings, takes place solely between the parties involved. Bakhli bears no responsibility for the outcome of any such arrangement, nor for any loss, injury, delay, inconvenience or dispute that may arise from it."),
        _sb('Disclaimer and Limitation of Liability',
            'Bakhli is provided on an "as is" and "as available" basis, without any warranty of any kind, express or implied, including any warranty of fitness for a particular purpose, accuracy, availability or non-infringement. Bakhli makes no warranty about any user, content, stay, ride, job, plan, event, price or information.\nTo the maximum extent permitted by law, Bakhli is not liable for any direct, indirect, incidental, special or consequential loss or damage of any kind, including injury, death, theft, loss of property, money, data or profits, delays, cancellations, wrong or missing information, service interruptions, events beyond control, or the acts of any user or third party, however it arises.\nWhere the law does not allow liability to be excluded, it is limited to the lowest amount the law allows. Nothing in these Terms limits any right that cannot be limited under applicable law.'),
        _sb('Indemnity',
            'You agree to indemnify and hold harmless Bakhli from every claim, loss, fine, penalty or expense arising from your use of Bakhli, your content, your dealings with other users, anything you offer or arrange, or your breach of these Terms or of any law.'),
        _sb('Compliance with Law',
            'You are solely responsible for complying with every law that applies to you and to what you do on or through Bakhli.'),
        _sb('Account Deletion',
            'You can stop using Bakhli and delete your account from within the app. Some information may be kept after deletion, as explained in the Privacy Policy.'),
        _sb('Governing Law and Jurisdiction',
            'These Terms are governed by the laws of India. Any dispute arising out of these Terms or the use of Bakhli shall be subject to the exclusive jurisdiction of the competent courts of India.'),
        _sb('Severability and Entire Agreement',
            'If any part of these Terms is found invalid, the rest remains in full force. These Terms and the Privacy Policy are the entire agreement between you and Bakhli about the use of Bakhli.'),
        _sb('Changes to These Terms',
            'These Terms may be updated from time to time, with an updated date. Continued use of Bakhli after an update means you accept the revised Terms.'),
        _sb('Contact Us', 'For any questions about these Terms, please write to us:\nEmail: supportbakhli@gmail.com'),
      ],
    );
  }

  LegalSectionData _sb(String title, String body) => LegalSectionData(title, body: body);

  LegalSectionData _sp(String title, List<String> points) => LegalSectionData(title, bullets: points);
}
