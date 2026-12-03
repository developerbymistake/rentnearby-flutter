import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../social/a/profile/profile_look.dart';
import '../people_strings.dart';

/// A locked person: a drawn blurred shape, never a photo (no identity reaches the phone). Null [onTap] = caller taps.
class LockedPersonCard extends StatelessWidget {
  const LockedPersonCard({
    super.key,
    required this.seed,
    this.width,
    this.height,
    this.radius = 26,
    this.lockSize = 58,
    this.bottomLine,
    this.label,
    this.onTap,
  });

  /// Seed of the colour only (an index or a time), never a user id.
  final String seed;

  /// Null = fill the parent's constraints (grid cell).
  final double? width;
  final double? height;

  /// Design units through the DS scale API.
  final double radius;
  final double lockSize;

  /// Profile Views: the time of the view.
  final String? bottomLine;

  /// Semantics; null = [PeopleStrings.lockedCardLabel].
  final String? label;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final line = bottomLine;
    final semantics = label ?? PeopleStrings.lockedCardLabel;
    Widget card = ClipRRect(
      borderRadius: DS.circular(radius),
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(decoration: BoxDecoration(gradient: BrightCard.of(seed).gradient)),
          const BlurredPersonFigure(),
          Center(
            child: Container(
              width: DS.s(lockSize),
              height: DS.s(lockSize),
              decoration: BoxDecoration(shape: BoxShape.circle, gradient: ProfileLook.lockGradient, boxShadow: DS.shadows(Ink3D.whiteBtn)),
              child: Icon(Icons.lock_rounded, size: DS.s(lockSize * 24 / 58), color: DesignColors.onPrimary),
            ),
          ),
          Positioned(
            left: DS.s(14),
            right: DS.s(14),
            bottom: DS.s(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(children: [
                  Container(width: DS.s(70), height: DS.s(11), decoration: BoxDecoration(color: ProfileLook.nameBar, borderRadius: DS.circular(6))),
                  Gap.h(6),
                  Container(width: DS.s(28), height: DS.s(11), decoration: BoxDecoration(color: ProfileLook.nameBar, borderRadius: DS.circular(6))),
                ]),
                if (line != null) ...[
                  Gap.v(10),
                  Text(
                    line,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Ink3D.text(14, FontWeight.w400, DesignColors.onPrimary, letterSpacing: 0).copyWith(shadows: BrightCard.nameShadow),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
    final tap = onTap;
    card = tap == null
        ? Semantics(label: semantics, excludeSemantics: true, child: card)
        : Tap3D(onTap: tap, label: semantics, exclude: true, child: card);
    if (width == null && height == null) return RepaintBoundary(child: card);
    return RepaintBoundary(child: SizedBox(width: width, height: height, child: card));
  }
}
