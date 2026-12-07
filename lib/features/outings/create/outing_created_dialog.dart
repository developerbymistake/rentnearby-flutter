import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../models/outing_models.dart';
import '../outing_look.dart';
import '../outing_strings.dart';

/// Frames 9 / E9 / ride 9 (plan suitcase): Invite friends (main) and Open my plan / event (quiet). Pops true for Invite; a dismiss opens the page.
class OutingCreatedDialog extends StatelessWidget {
  const OutingCreatedDialog({super.key, required this.kind});

  final OutingKind kind;

  static const Key inviteKey = ValueKey('created_invite');
  static const Key openKey = ValueKey('created_open');

  static String artOf(OutingKind k) => k == OutingKind.event ? ListingArt.ferrisWheel : ListingArt.luggage;

  static Future<bool?> show(BuildContext context, OutingKind kind) =>
      Dialog3D.show<bool>(context, builder: (_) => OutingCreatedDialog(kind: kind));

  @override
  Widget build(BuildContext context) {
    final tone = OutingLook.tone(kind);
    return Dialog3D(
      tone: tone,
      art: artOf(kind),
      artInside: true,
      artSize: 132,
      title: OutingStrings.created(kind),
      body: OutingStrings.createdLine(kind),
      titleSize: 22,
      actions: [
        GradientPillButton(
          key: inviteKey,
          tone: tone,
          label: OutingStrings.inviteFriends,
          height: 56,
          onTap: () => Navigator.of(context).pop(true),
        ),
        SheetLinkButton(
          key: openKey,
          tone: tone,
          label: OutingStrings.openMy(kind),
          onTap: () => Navigator.of(context).pop(false),
        ),
      ],
    );
  }
}
