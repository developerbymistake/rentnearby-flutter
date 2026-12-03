import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../../widgets/empty_section_line.dart';
import '../../outings/outing_look.dart';
import '../../plan_limits/item_limit_strings.dart';
import '../../plan_limits/plus_gate.dart';
import '../people_strings.dart';
import '../widgets/locked_person_card.dart';
import '../widgets/person_portrait_card.dart';
import 'people_near_rail.dart';

/// H1b People Near You for a free viewer: up to 3 blurred locked cards (a real person behind each, count only),
/// the people line and ONE Get Plus. A card tap opens the same Plus sheet. At 0: heading and one line.
class LockedPeopleBlock extends StatelessWidget {
  const LockedPeopleBlock({super.key, required this.count});

  final int count;

  static const int maxCards = 3;

  static const Key blockKey = ValueKey('locked_people_block');
  static const Key getPlusKey = ValueKey('locked_people_get_plus');
  static Key cardKey(int i) => ValueKey('locked_people_card_$i');

  static void _openPlus(BuildContext context) => PlusGate.show(context, PlusFeatures.nearMe, line: PeopleStrings.nearLockedLine);

  @override
  Widget build(BuildContext context) {
    if (count <= 0) {
      return Column(
        key: blockKey,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: const [TitleRow3D(title: PeopleStrings.nearTitle), EmptySectionLine(PeopleStrings.noneNear)],
      );
    }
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
            itemBuilder: (context, i) => DecoratedBox(
              decoration: BoxDecoration(borderRadius: DS.circular(22), boxShadow: BrightCard.of('near_$i').shadow),
              child: LockedPersonCard(key: cardKey(i), seed: 'near_$i', width: w, height: h, radius: 22, lockSize: 52, onTap: () => _openPlus(context)),
            ),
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
            onTap: () => _openPlus(context),
          ),
        ),
      ],
    );
  }
}
