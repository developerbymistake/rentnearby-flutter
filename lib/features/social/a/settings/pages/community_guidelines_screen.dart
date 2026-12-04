import 'package:flutter/material.dart';

import '../../../../../design/design.dart';
import '../../../../buddy/shared/widgets/buddy_page.dart';
import '../../profile/profile_look.dart';
import 'page_parts.dart';
import 'pages_strings.dart';

/// G3: the feature rules (not in the Terms), one card per rule; money and selling rules are red.
class CommunityGuidelinesScreen extends StatelessWidget {
  const CommunityGuidelinesScreen({super.key});

  static const List<String> _arts = [
    ProfileLook.friendsArt,
    ListingArt.clipboard,
    ListingArt.luggage,
    ListingArt.moneyBag,
    ListingArt.airplane,
    ListingArt.locked,
    ListingArt.shield,
    ListingArt.speechBalloon,
    ListingArt.roundPushpin,
    ListingArt.warning,
  ];

  @override
  Widget build(BuildContext context) {
    return BuddyPage(
      title: PagesStrings.guidelinesTitle,
      header: const PlainHeader(title: PagesStrings.guidelinesTitle),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PageIntro(PagesStrings.guidelinesIntro),
          for (var i = 0; i < PagesStrings.guidelines.length; i++)
            RuleCard(
              art: _arts[i % _arts.length],
              title: PagesStrings.guidelines[i].title,
              line: PagesStrings.guidelines[i].line,
              danger: PagesStrings.guidelines[i].danger,
            ),
          Gap.v(16),
        ],
      ),
    );
  }
}
