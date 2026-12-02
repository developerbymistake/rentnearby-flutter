import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../outings/outing_look.dart';
import '../../plan_limits/item_limit_strings.dart';
import '../../plan_limits/plus_gate.dart';
import '../people_strings.dart';
import '../widgets/locked_person_card.dart';
import '../widgets/person_portrait_card.dart';
import 'people_near_rail.dart';

/// H1b People Near You for a free viewer: up to 3 blurred locked cards (a real person behind each, count only),
/// the people line and ONE Get Plus. Absent at 0. The cards themselves are not tappable.
class LockedPeopleBlock extends StatelessWidget {
  const LockedPeopleBlock({super.key, required this.count});

  final int count;

  static const int maxCards = 3;

  static const Key blockKey = ValueKey('locked_people_block');
  static const Key getPlusKey = ValueKey('locked_people_get_plus');
  static Key cardKey(int i) => ValueKey('locked_people_card_$i');

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();
    final n = count > maxCards ? maxCards : count;
    return Column(
      key: blockKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        TitleRow3D(title: PeopleStrings.nearTitle),
        LayoutBuilder(builder: (context, box) {
          final w = PeopleRail.cardWidthOf(box.maxWidth);
          final h = PersonPortraitCard.heightOf(context, w);
          return PeopleRail.list(
            cardWidth: w,
            cardHeight: h,
            count: n,
            itemBuilder: (_, i) => LockedPersonCard(key: cardKey(i), seed: 'near_$i', width: w, height: h, radius: 20, lockSize: 52),
          );
        }),
        Padding(
          padding: DS.gapInsets(l: 18, t: 8, r: 18),
          child: Text(
            PeopleStrings.nearLockedLine,
            textAlign: TextAlign.center,
            style: Ink3D.text(14, FontWeight.w400, Ink3D.grey, height: 1.5, letterSpacing: 0),
          ),
        ),
        Padding(
          padding: DS.gapInsets(l: 18, t: 10, r: 18),
          child: GradientPillButton(
            key: getPlusKey,
            tone: OutingLook.plan,
            label: ItemLimitStrings.getPlus,
            height: 48,
            onTap: () => PlusGate.show(context, PlusFeatures.nearMe, line: PeopleStrings.nearLockedLine),
          ),
        ),
      ],
    );
  }
}
