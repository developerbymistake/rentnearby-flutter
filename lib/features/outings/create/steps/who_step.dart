import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../config/app_routes.dart';
import '../../../../design/design.dart';
import '../../../../utils/app_toast.dart';
import '../../../plan_limits/item_limit_actions.dart';
import '../../../plan_limits/item_limit_strings.dart';
import '../../../trip/widgets/hub/hub_art.dart';
import '../../controllers/outing_create_controller.dart';
import '../../models/outing_models.dart';
import '../../outing_look.dart';
import '../../outing_strings.dart';
import '../create_strings.dart';
import '../who_rule.dart';

/// Frames 6, 6b, 6c (and E6, L9): Anyone / Men / Women with the gender rule, the Plus tag and the planState line.
class WhoStep extends StatelessWidget {
  const WhoStep({super.key, required this.c, this.actions = const DefaultItemLimitActions()});

  final OutingCreateController c;
  final ItemLimitActions actions;

  static Key cardKey(JoinGender g) => ValueKey('who_${g.wire}');
  static const Key noteKey = ValueKey('who_note');

  static const double lockedArtAlpha = 0.55;
  static const double missingArtAlpha = 0.5;

  void _tap(JoinGender g) {
    switch (c.pickWho(g)) {
      case WhoTap.menCannotWomen:
        AppToast.error(OutingStrings.menCannotWomen(c.kind));
      case WhoTap.womenCannotMen:
        AppToast.error(OutingStrings.womenCannotMen(c.kind));
      case WhoTap.selected || WhoTap.needsPlus || WhoTap.needsGender:
        break;
    }
  }

  Widget _note(WhoView v, ListingTone tone) {
    final k = c.kind;
    final note = v.note == WhoNote.info && c.plusPrompt.value && v.canUpgrade ? WhoNote.womenIsPlus : v.note;
    return switch (note) {
      WhoNote.info => InfoNote(key: noteKey, text: OutingStrings.whoInfo(k), tone: tone),
      WhoNote.womenIsPlus => InfoNote(
          key: noteKey,
          text: OutingStrings.womenIsPlus(k),
          tone: tone,
          linkLabel: OutingStrings.seePlus,
          onLink: () => Get.toNamed<void>(AppRoutes.plansBilling),
        ),
      WhoNote.onHold => InfoNote(
          key: noteKey,
          text: OutingStrings.womenOnHold,
          tone: tone,
          linkLabel: OutingStrings.fixPayment,
          onLink: () => Get.toNamed<void>(AppRoutes.plansBilling),
        ),
      WhoNote.paused => InfoNote(
          key: noteKey,
          text: CreateStrings.womenPaused,
          tone: tone,
          linkLabel: ItemLimitStrings.resume,
          onLink: () => actions.openManagePlay(),
        ),
      WhoNote.pending => InfoNote(key: noteKey, text: OutingStrings.womenPending, tone: tone),
      WhoNote.genderMissing => InfoNote(
          key: noteKey,
          text: OutingStrings.genderMissing,
          tone: tone,
          linkLabel: OutingStrings.editProfile,
          onLink: () => Get.toNamed<void>(AppRoutes.editProfile),
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final tone = OutingLook.tone(c.kind);
    return FlowBody(
      children: [
        Obx(() {
          final v = c.who;
          final g = c.draft.value.joinGender;
          final dim = v.missing ? missingArtAlpha : lockedArtAlpha;
          Widget card(JoinGender value, String title, String sub, String art, {bool locked = false, String? tag}) => Semantics(
                inMutuallyExclusiveGroup: true,
                checked: g == value && !locked,
                child: ChoiceRadioCard(
                  key: cardKey(value),
                  tone: tone,
                  title: title,
                  sub: sub,
                  art: art,
                  artAlpha: locked ? dim : 1,
                  selected: g == value,
                  locked: locked,
                  tag: tag,
                  onTap: () => _tap(value),
                ),
              );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              card(JoinGender.anyone, OutingStrings.anyone, OutingStrings.anyoneSubOf(c.kind), HubArt.buddies),
              card(JoinGender.men, OutingStrings.men, OutingStrings.menSubOf(c.kind), HubArt.manRaising, locked: v.menLocked),
              card(JoinGender.women, OutingStrings.women, OutingStrings.womenSubOf(c.kind), HubArt.womanRaising,
                  locked: v.womenLocked, tag: v.womenTag ? 'PLUS' : null),
              _note(v, tone),
            ],
          );
        }),
      ],
    );
  }
}
