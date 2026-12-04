import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../../../outings/models/outing_models.dart';
import 'chat_strings_outing.dart';

abstract final class WhoCanSendSheet {
  static const Key everyoneKey = ValueKey('who_can_send_everyone');
  static const Key onlyMeKey = ValueKey('who_can_send_only_me');

  /// Resolves true for "Only me", false for "Everyone", null when closed.
  static Future<bool?> show(BuildContext context, {required bool onlyOwner, OutingKind kind = OutingKind.plan}) => SheetFrame.show<bool>(
        context,
        builder: (c) => ArtSheet(
          art: ListingArt.crown,
          title: ChatStrings.whoCanSend,
          body: ChatStrings.whoCanSendLine(kind),
          extra: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BigOptionRow(
                key: everyoneKey,
                leading: _art(ListingArt.panda),
                title: ChatStrings.everyone,
                sub: ChatStrings.everyoneLine(kind),
                compact: true,
                outlined: true,
                check: true,
                selected: !onlyOwner,
                onTap: () => Navigator.of(c).pop(false),
              ),
              BigOptionRow(
                key: onlyMeKey,
                leading: _art(ListingArt.crown),
                title: ChatStrings.onlyMe,
                sub: ChatStrings.onlyMeLine,
                compact: true,
                outlined: true,
                check: true,
                selected: onlyOwner,
                onTap: () => Navigator.of(c).pop(true),
              ),
            ],
          ),
        ),
      );

  static Widget _art(String asset) => ExcludeSemantics(child: Art3D(asset: asset, size: 44, shadowBlur: 3, shadowOffset: const Offset(2, 3)));
}
