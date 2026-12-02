import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../../../buddy/shared/buddy_look.dart';
import '../../../buddy/shared/widgets/buddy_sheet.dart';
import '../../../buddy/shared/widgets/menu_row.dart';
import '../../../outings/models/outing_models.dart';
import 'chat_strings_outing.dart';

abstract final class WhoCanSendSheet {
  static const Key everyoneKey = ValueKey('who_can_send_everyone');
  static const Key onlyMeKey = ValueKey('who_can_send_only_me');

  /// Resolves true for "Only me", false for "Everyone", null when closed.
  static Future<bool?> show(BuildContext context, {required bool onlyOwner, OutingKind kind = OutingKind.plan}) => BuddySheet.show<bool>(
        context,
        art: ListingArt.crown,
        title: ChatStrings.whoCanSend,
        subtitle: ChatStrings.whoCanSendLine(kind),
        tone: ListingTone.indigo,
        builder: (c) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MenuRow(
              key: everyoneKey,
              art: ListingArt.panda,
              title: ChatStrings.everyone,
              subtitle: ChatStrings.everyoneLine(kind),
              trailing: _RadioMark(selected: !onlyOwner, tone: ListingTone.indigo),
              onTap: () => Navigator.of(c).pop(false),
            ),
            Divider(height: DS.s(1), thickness: DS.s(1), color: BuddyLook.hairline),
            MenuRow(
              key: onlyMeKey,
              art: ListingArt.crown,
              title: ChatStrings.onlyMe,
              subtitle: ChatStrings.onlyMeLine,
              trailing: _RadioMark(selected: onlyOwner, tone: ListingTone.indigo),
              onTap: () => Navigator.of(c).pop(true),
            ),
          ],
        ),
      );
}

class _RadioMark extends StatelessWidget {
  const _RadioMark({required this.selected, required this.tone});

  final bool selected;
  final ListingTone tone;

  @override
  Widget build(BuildContext context) => Container(
        width: DS.s(28),
        height: DS.s(28),
        decoration: selected
            ? BoxDecoration(shape: BoxShape.circle, gradient: tone.gradient, boxShadow: tone.glow(dy: 3, blur: 6))
            : BoxDecoration(shape: BoxShape.circle, border: Border.all(color: BuddyLook.checkOff, width: DS.s(2))),
        child: selected ? Icon(Icons.check_rounded, size: DS.s(17), color: DesignColors.onPrimary) : null,
      );
}
