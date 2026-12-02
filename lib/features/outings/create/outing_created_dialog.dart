import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../models/outing_models.dart';
import '../outing_look.dart';
import '../outing_strings.dart';

/// Frames 9 / E9: Invite friends (main) and Open my plan / event (quiet). Pops true for Invite; a dismiss opens the page.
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
      title: OutingStrings.created(kind),
      body: OutingStrings.createdLine(kind),
      tight: true,
      titleSize: 22,
      actions: [
        GradientPillButton(
          key: inviteKey,
          tone: tone,
          label: OutingStrings.inviteFriends,
          height: FlowLook.ctaHeight,
          onTap: () => Navigator.of(context).pop(true),
        ),
        Center(
          child: Tap3D(
            key: openKey,
            onTap: () => Navigator.of(context).pop(false),
            label: OutingStrings.openMy(kind),
            child: Padding(
              padding: DS.sym(h: 12, v: 8),
              child: Text(OutingStrings.openMy(kind), style: Ink3D.text(14, FontWeight.w700, tone.text, letterSpacing: 0)),
            ),
          ),
        ),
      ],
    );
  }
}
