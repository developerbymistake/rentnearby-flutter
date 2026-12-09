import 'package:flutter/material.dart';

import '../config/user_photos_strings.dart';
import '../design/design.dart';

/// Blue tick beside a name: a photo-verified traveller by default, or the official account with its own colour and label.
class VerifiedTick extends StatelessWidget {
  const VerifiedTick({
    super.key,
    this.size = 16,
    this.color = DesignColors.primaryLight,
    this.semanticLabel = UserPhotosStrings.verifiedLabel,
    this.iconKey = tickKey,
    this.onCover = false,
  });

  final double size;
  final Color color;
  final String semanticLabel;
  final Key iconKey;

  /// A white badge with a royal-blue check, for the own profile cover.
  final bool onCover;

  static const Key tickKey = ValueKey('verified_tick');

  @override
  Widget build(BuildContext context) => Semantics(
    label: semanticLabel,
    child: ExcludeSemantics(
      child: onCover
          ? Stack(
              key: iconKey,
              alignment: Alignment.center,
              children: [
                Icon(
                  Icons.verified_rounded,
                  size: DS.s(size),
                  color: DesignColors.surface,
                ),
                Icon(
                  Icons.check_rounded,
                  size: DS.s(size * 0.58),
                  color: DesignColors.brandRoyal,
                ),
              ],
            )
          : Icon(
              Icons.verified_rounded,
              key: iconKey,
              size: DS.s(size),
              color: color,
            ),
    ),
  );
}
