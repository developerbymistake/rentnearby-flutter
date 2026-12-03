import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../../widgets/empty_section_line.dart';
import '../../people/widgets/person_portrait_card.dart';
import '../models/explore_models.dart';
import 'explore_strings.dart';

/// E-B1 Recommended Travellers: title only (no chevron), portrait cards 0.389 of the width, gap 13.
class RecommendedRail extends StatelessWidget {
  const RecommendedRail({super.key, required this.people});

  final List<PersonCard> people;

  static const double widthRatio = 0.389;

  static Key cardKey(String userId) => ValueKey('explore_person_$userId');

  @override
  Widget build(BuildContext context) {
    if (people.isEmpty) {
      return const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [TitleRow3D(title: ExploreStrings.recommendedTitle), EmptySectionLine(ExploreStrings.travellersEmpty)],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const TitleRow3D(title: ExploreStrings.recommendedTitle),
        LayoutBuilder(builder: (context, box) {
          final w = box.maxWidth * widthRatio;
          final gap = DS.gh(13);
          final side = DS.s(18);
          final pad = EdgeInsets.only(left: side, top: DS.s(2), right: math.max(0, side - gap), bottom: DS.s(8));
          return SizedBox(
            height: PersonPortraitCard.heightOf(context, w) + pad.vertical,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              clipBehavior: Clip.none,
              padding: pad,
              itemExtent: w + gap,
              itemCount: people.length,
              itemBuilder: (_, i) => Align(
                alignment: Alignment.topLeft,
                child: PersonPortraitCard(key: cardKey(people[i].userId), person: people[i], width: w),
              ),
            ),
          );
        }),
      ],
    );
  }
}
