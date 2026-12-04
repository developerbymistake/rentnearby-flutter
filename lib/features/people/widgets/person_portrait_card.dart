import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../../widgets/profile_avatar.dart';
import '../../explore/models/explore_models.dart';
import '../../explore/widgets/rail_chevron.dart';
import '../../friends/widgets/person_photo.dart';
import '../../friends/widgets/plus_crown.dart';
import '../../social/a/profile/profile_look.dart';
import '../../social/shared/social_nav.dart';
import '../people_strings.dart';

/// `rail` = 152.4 x 217.5 r22 (E-B1, H1); `grid` = 176 x 246 r22 (S9, G1, People near you). Height is a ratio of the width.
enum PortraitSize {
  rail(1.43, 22),
  grid(1.40, 22);

  const PortraitSize(this.ratio, this.radius);

  final double ratio;
  final double radius;
}

/// ONE person card of every people list: photo (or a bright colour and initial), "Active today" pill, first name + Plus crown, optional dates line.
/// The whole card is one tap to the traveller profile; never an age, never a button (friend requests live in the profile).
class PersonPortraitCard extends StatelessWidget {
  const PersonPortraitCard({super.key, required this.person, required this.width, this.size = PortraitSize.rail, this.whenLine, this.onTap});

  final PersonCard person;
  final double width;
  final PortraitSize size;
  final String? whenLine;

  /// Null = `SocialNav.openTraveller(person.userId)`.
  final VoidCallback? onTap;

  static TextStyle get nameStyle => Ink3D.text(16, FontWeight.w700, DesignColors.onPrimary, letterSpacing: 0);
  static TextStyle get chipStyle => Ink3D.text(11, FontWeight.w600, DesignColors.onPrimary, letterSpacing: 0);

  /// Card height for [width] at the current text scale (the ratio, or taller when large text needs the room).
  static double heightOf(BuildContext context, double width, {PortraitSize size = PortraitSize.rail, bool withWhen = false}) {
    final t = MediaQuery.textScalerOf(context);
    final pill = DS.s(8) + t.scale(DS.f(11)) * 1.5 + DS.s(6);
    final name = t.scale(DS.f(16)) * 1.5;
    final when = withWhen ? DS.gv(4) + t.scale(DS.f(11)) * 1.5 : 0.0;
    final need = pill + DS.s(96) + name + when + DS.s(14);
    return math.max(width * size.ratio, need);
  }

  @override
  Widget build(BuildContext context) {
    final p = person;
    final pill = PeopleStrings.activeLabel(p.activeLine);
    final when = whenLine;
    final radius = DS.circular(size.radius);
    final bright = ProfileAvatar.usable(p.photo) == null;
    return RepaintBoundary(
      child: SizedBox(
        width: width,
        height: heightOf(context, width, size: size, withWhen: when != null),
        child: Tap3D(
          onTap: onTap ?? () => SocialNav.openTraveller(p.userId),
          label: p.name,
          exclude: true,
          child: DecoratedBox(
            decoration: BoxDecoration(borderRadius: radius, boxShadow: bright ? BrightCard.of(p.userId).shadow : ApprovedShadows.white),
            child: ClipRRect(
              borderRadius: radius,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (bright)
                    BrightPersonFill(seed: p.userId, initial: p.initial)
                  else ...[
                    PersonPhoto(seed: p.userId, initial: p.initial, photoUrl: p.photo, initialSize: 80),
                    const DecoratedBox(decoration: BoxDecoration(gradient: ProfileLook.photoShade)),
                  ],
                  if (pill != null)
                    Positioned(
                      top: DS.s(8),
                      right: DS.s(8),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: width - DS.s(16)),
                        child: _ActivePill(label: pill, fill: bright ? BrightCard.pillFill : Ink3D.title.withValues(alpha: Alpha.v40)),
                      ),
                    ),
                  Positioned(
                    left: DS.s(11),
                    right: DS.s(8),
                    bottom: DS.s(when == null ? 14 : 11),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Flexible(child: Text(p.firstName, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: bright ? nameStyle.copyWith(shadows: BrightCard.nameShadow) : nameStyle)),
                            if (p.plus) ...[Gap.h(5), PlusCrown(show: true, size: 17)],
                          ],
                        ),
                        if (when != null) ...[
                          Gap.v(4),
                          Row(
                            children: [
                              ExcludeSemantics(child: Image.asset(ListingArt.calendar, width: DS.s(12), height: DS.s(12))),
                              Gap.h(4),
                              Flexible(child: Text(when, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: chipStyle)),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ActivePill extends StatelessWidget {
  const _ActivePill({required this.label, required this.fill});

  final String label;
  final Color fill;

  @override
  Widget build(BuildContext context) => Container(
        padding: DS.insets(l: 8, t: 3, r: 9, b: 3),
        decoration: BoxDecoration(color: fill, borderRadius: DS.circular(11)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: DS.s(6), height: DS.s(6), decoration: const BoxDecoration(color: ExploreLook.activeDot, shape: BoxShape.circle)),
            Gap.h(5),
            Flexible(child: Text(label, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: PersonPortraitCard.chipStyle)),
          ],
        ),
      );
}
