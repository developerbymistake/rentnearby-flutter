import 'package:flutter/material.dart';

import '../../../design/extra/art_3d.dart';
import '../../../design/extra/dialog_3d.dart';
import '../../../design/extra/pill_buttons_3d.dart';
import '../../../design/extra/traveller_kit.dart';
import '../../../design/tokens/listing_palette.dart';
import '../strings/owner_shared_strings.dart';

/// Both keep the art inside the card with the buttons one under the other: [stay] has the second answer as quiet text,
/// [driver] as a second pill.
enum OwnerConfirmLook { stay, driver }

abstract final class OwnerConfirm {
  static Future<bool> ask(
    BuildContext context, {
    required String title,
    String? body,
    required String confirm,
    required String cancel,
    bool destructive = false,
    ListingTone? tone,
    String? art,
    OwnerConfirmLook look = OwnerConfirmLook.stay,
  }) async {
    final t = tone ?? ListingTone.indigo;
    final ok = await Dialog3D.show<bool>(
      context,
      builder: (c) {
        void yes() => Navigator.of(c).pop(true);
        void no() => Navigator.of(c).pop(false);
        return Dialog3D(
          tone: t,
          art: art ?? ListingArt.clipboard,
          artInside: true,
          artSize: look == OwnerConfirmLook.driver ? 84 : 56,
          title: title,
          body: body,
          actions: [
            GradientPillButton(tone: t, label: confirm, onTap: yes, danger: destructive, height: 54, fontSize: Dialog3D.actionFontSize),
            look == OwnerConfirmLook.driver
                ? WhitePillButton(tone: t, label: cancel, onTap: no, height: 54, fontSize: Dialog3D.actionFontSize)
                : SheetLinkButton(label: cancel, onTap: no, muted: true),
          ],
          familyCorner: true,
          tight: true,
          titleSize: 18,
        );
      },
    );
    return ok == true;
  }

  static Future<bool> discard(BuildContext context, {OwnerConfirmLook look = OwnerConfirmLook.stay}) => ask(
        context,
        look: look,
        title: OwnerSharedStrings.discardTitle,
        confirm: OwnerSharedStrings.discard,
        cancel: OwnerSharedStrings.keepEditing,
        destructive: true,
      );
}
