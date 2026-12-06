import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../config/app_frame.dart';
import '../../../design/design.dart';
import '../../../widgets/empty_section_line.dart';
import '../../explore/models/explore_models.dart';
import '../../explore/widgets/rail_chevron.dart';
import '../people_strings.dart';
import '../widgets/person_portrait_card.dart';

/// Shared measures of the People Near You rails (mock `.rail3`: padding 6 18 16 for the card shadow, gap 13; card 0.389 of the width).
abstract final class PeopleRail {
  static const double cardShare = 0.389;

  static double get side => DS.gh(18);
  static double get gap => DS.gh(13);
  static double get top => DS.gv(6);
  static double get bottom => DS.gv(16);

  static double cardWidthOf(double maxWidth) => math.min(maxWidth, AppFrame.tabletMaxWidth) * cardShare;

  /// Fixed-extent horizontal list of [count] cards (peek of the next one).
  static Widget list({Key? key, required double cardWidth, required double cardHeight, required int count, required IndexedWidgetBuilder itemBuilder}) =>
      SizedBox(
        height: cardHeight + top + bottom,
        child: ListView.builder(
          key: key,
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          padding: EdgeInsets.fromLTRB(side, top, math.max(0, side - gap), bottom),
          itemExtent: cardWidth + gap,
          itemCount: count,
          itemBuilder: (c, i) => Align(alignment: Alignment.centerLeft, child: itemBuilder(c, i)),
        ),
      );
}

/// H1 People Near You (Plus): title + round chevron (G1) and a rail of portrait cards. Data comes from the Happening screen.
class PeopleNearRail extends StatelessWidget {
  const PeopleNearRail({super.key, required this.people, required this.onMore});

  final List<PersonCard> people;
  final VoidCallback onMore;

  static const Key railKey = ValueKey('people_near_rail');
  static Key cardKey(String userId) => ValueKey('people_near_rail_$userId');

  @override
  Widget build(BuildContext context) {
    final empty = people.isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        TitleRow3D(title: PeopleStrings.nearTitle, trailing: empty ? null : RailChevron(title: PeopleStrings.nearTitle, onTap: onMore)),
        if (empty) const EmptySectionLine(PeopleStrings.noneNear) else LayoutBuilder(builder: (context, box) {
          final w = PeopleRail.cardWidthOf(box.maxWidth);
          return PeopleRail.list(
            key: railKey,
            cardWidth: w,
            cardHeight: PersonPortraitCard.heightOf(context, w),
            count: people.length,
            itemBuilder: (_, i) => PersonPortraitCard(key: cardKey(people[i].userId), person: people[i], width: w),
          );
        }),
      ],
    );
  }
}
