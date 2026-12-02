import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../buddy/shared/buddy_look.dart';
import '../../social/a/profile/profile_look.dart';
import '../people_strings.dart';

/// A locked person (Profile Views PV1, H1b, S9): blur over a seeded gradient (never a network image), gold lock, grey bars
/// instead of the name. No identity reaches the phone, so the card has nothing to unblur. Not tappable by itself.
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
  });

  /// Seed of the gradient only (an index or a time), never a user id.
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

  @override
  Widget build(BuildContext context) {
    final line = bottomLine;
    final card = Semantics(
      label: label ?? PeopleStrings.lockedCardLabel,
      excludeSemantics: true,
      child: ClipRRect(
        borderRadius: DS.circular(radius),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: DS.s(10), sigmaY: DS.s(10)),
              child: DecoratedBox(decoration: BoxDecoration(gradient: BuddyLook.avatarGradient(seed))),
            ),
            const DecoratedBox(decoration: BoxDecoration(gradient: ProfileLook.photoShade)),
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
                    Text(line, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(14, FontWeight.w400, DesignColors.onPrimary, letterSpacing: 0)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (width == null && height == null) return RepaintBoundary(child: card);
    return RepaintBoundary(child: SizedBox(width: width, height: height, child: card));
  }
}
