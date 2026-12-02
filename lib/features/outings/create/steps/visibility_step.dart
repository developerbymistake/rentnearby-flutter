import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../design/design.dart';
import '../../../trip/widgets/hub/hub_art.dart';
import '../../controllers/outing_create_controller.dart';
import '../../models/outing_models.dart';
import '../../outing_look.dart';
import '../../outing_strings.dart';

/// Frames 7 / E7 (RC-4): three cards Public / Friends / Private writing `visibility`; Continue needs a choice.
class VisibilityStep extends StatelessWidget {
  const VisibilityStep({super.key, required this.c});

  final OutingCreateController c;

  static Key cardKey(OutingVisibility v) => ValueKey('visibility_${v.wire}');

  @override
  Widget build(BuildContext context) {
    final k = c.kind;
    final tone = OutingLook.tone(k);
    return FlowBody(
      children: [
        Obx(() {
          final picked = c.draft.value.visibility;
          Widget card(OutingVisibility v, String title, String sub, String art) => Semantics(
                inMutuallyExclusiveGroup: true,
                checked: picked == v,
                child: ChoiceRadioCard(
                  key: cardKey(v),
                  tone: tone,
                  title: title,
                  sub: sub,
                  art: art,
                  selected: picked == v,
                  onTap: () => c.setVisibility(v),
                ),
              );
          return Semantics(
            container: true,
            label: OutingStrings.visibilityTitle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                card(OutingVisibility.public, OutingStrings.publicTitle(k), OutingStrings.publicSub(k), ListingArt.airplane),
                card(OutingVisibility.friends, OutingStrings.friendsTitle, OutingStrings.friendsSub, HubArt.buddies),
                card(OutingVisibility.private, OutingStrings.privateTitle(k), OutingStrings.privateSub, ListingArt.locked),
              ],
            ),
          );
        }),
        InfoNote(text: OutingStrings.visibilityInfo, tone: tone),
      ],
    );
  }
}
