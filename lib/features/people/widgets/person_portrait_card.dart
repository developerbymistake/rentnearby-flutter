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
import '../../trip/widgets/hub/hub_tile.dart';
import '../people_strings.dart';

/// `rail` = 152.4 x 217.5 r22 (E-B1, H1); `grid` = 176 x 246 r22 (S9, G1, People near you). Height is a ratio of the width.
enum PortraitSize {
  rail(1.43, 22),
  grid(1.40, 22);

  const PortraitSize(this.ratio, this.radius);

  final double ratio;
  final double radius;
}

/// ONE person card of every people list: photo (or a bright colour and initial), "Active today" pill, first name + Plus crown, pin + home city when set. No dates (owner 2026-12-04).
/// The whole card is one tap to the traveller profile; never an age, never a button (friend requests live in the profile).
class PersonPortraitCard extends StatelessWidget {
  const PersonPortraitCard({super.key, required this.person, required this.width, this.size = PortraitSize.rail, this.onTap, this.bottomLine});

  final PersonCard person;
  final double width;
  final PortraitSize size;

  /// Null = `SocialNav.openTraveller(person.userId)`.
  final VoidCallback? onTap;

  /// Profile Views: the time of the view, shown instead of the home city (no pin). Null = the city line.
  final String? bottomLine;

  static TextStyle get nameStyle => Ink3D.text(16, FontWeight.w700, DesignColors.onPrimary, letterSpacing: 0);
  static TextStyle get chipStyle => Ink3D.text(11, FontWeight.w600, DesignColors.onPrimary, letterSpacing: 0);

  /// Card height for [width] at the current text scale (the ratio, or taller when large text needs the room).
  static double heightOf(BuildContext context, double width, {PortraitSize size = PortraitSize.rail}) {
    final t = MediaQuery.textScalerOf(context);
    final pill = DS.s(8) + t.scale(DS.f(11)) * 1.5 + DS.s(6);
    final name = t.scale(DS.f(16)) * 1.5;
    final city = DS.gv(4) + t.scale(DS.f(11)) * 1.5;
    final need = pill + DS.s(96) + name + city + DS.s(14);
    return math.max(width * size.ratio, need);
  }

  @override
  Widget build(BuildContext context) {
    final p = person;
    final pill = PeopleStrings.activeLabel(p.activeLine);
    final line = bottomLine?.trim();
    final city = line ?? p.homeCity?.trim() ?? '';
    final bright = ProfileAvatar.usable(p.photo) == null;
    final tint = PersonTint.of(p.userId);
    final ink = bright ? tint.ink : DesignColors.onPrimary;
    return RepaintBoundary(
      child: SizedBox(
        width: width,
        height: heightOf(context, width, size: size),
        child: Tap3D(
          onTap: onTap ?? () => SocialNav.openTraveller(p.userId),
          label: line == null ? p.name : '${p.name}, $line',
          exclude: true,
          child: PersonCardFrame(
            radius: size.radius,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (bright)
                  PersonTintFill(seed: p.userId, initial: p.initial)
                else ...[
                  PersonPhoto(
                    seed: p.userId,
                    initial: p.initial,
                    photoUrl: p.photo,
                    initialSize: 80,
                    fallbackBuilder: (_) => PersonTintFill(seed: p.userId, initial: p.initial),
                  ),
                  const DecoratedBox(decoration: BoxDecoration(gradient: ProfileLook.photoShade)),
                ],
                if (pill != null)
                  Positioned(
                    top: DS.s(8),
                    right: DS.s(8),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: width - DS.s(16)),
                      child: _ActivePill(label: pill, fill: PersonTint.pillFill),
                    ),
                  ),
                Positioned(
                  left: DS.s(11),
                  right: DS.s(8),
                  bottom: DS.s(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              p.firstName,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              style: nameStyle.copyWith(color: ink),
                            ),
                          ),
                          if (p.plus) ...[Gap.h(5), PlusCrown(show: true, size: 17)],
                        ],
                      ),
                      if (city.isNotEmpty) ...[
                        Gap.v(4),
                        Row(
                          children: [
                            if (line == null) ...[
                              ExcludeSemantics(
                                child: Image.asset(ListingArt.roundPushpin, width: DS.s(12), height: DS.s(12)),
                              ),
                              Gap.h(4),
                            ],
                            Flexible(
                              child: Text(
                                city,
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.ellipsis,
                                style: chipStyle.copyWith(color: ink),
                              ),
                            ),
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
    );
  }
}

/// The card frame shared by real and locked people cards: soft shadow with a 5 dp slab, 2 dp white border, rounded clip.
class PersonCardFrame extends StatelessWidget {
  const PersonCardFrame({super.key, required this.radius, required this.child});

  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final r = DS.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: r,
        boxShadow: DS.shadows([BoxShadow(color: PersonTint.slab, offset: const Offset(0, 5)), const BoxShadow(color: PersonTint.soft, offset: Offset(0, 14), blurRadius: 18)]),
      ),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(borderRadius: r, border: Border.all(color: Colors.white.withValues(alpha: Alpha.v90), width: DS.s(2))),
        child: ClipRRect(borderRadius: r, child: child),
      ),
    );
  }
}

/// Tint gradient + hex pattern (+ the big initial when [initial] is set): the no-photo card, and the fallback while a photo loads or fails.
class PersonTintFill extends StatelessWidget {
  const PersonTintFill({super.key, required this.seed, this.initial});

  final String seed;
  final String? initial;

  @override
  Widget build(BuildContext context) {
    final tint = PersonTint.of(seed);
    final letter = initial;
    return LayoutBuilder(
      builder: (context, box) => Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(decoration: BoxDecoration(gradient: tint.gradient)),
          const CustomPaint(painter: _HexPainter()),
          if (letter != null)
            Positioned(
              left: 0,
              right: 0,
              top: box.maxHeight * 0.24,
              child: ExcludeSemantics(
                child: Text(
                  letter,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  textScaler: TextScaler.noScaling,
                  style: Ink3D.text(box.maxWidth * 0.475, FontWeight.w700, tint.ink, letterSpacing: 0, scaled: false).copyWith(height: 1),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _HexPainter extends CustomPainter {
  const _HexPainter();

  static const double _ref = 122;
  static final Path _pattern = HubTileShapePainter.hexPattern(220, 420);
  static final Paint _stroke = Paint()
    ..style = PaintingStyle.stroke
    ..color = Colors.white.withValues(alpha: Alpha.v55);

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / _ref;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(k, k);
    canvas.drawPath(_pattern, _stroke..strokeWidth = 1 / k);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HexPainter old) => false;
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
        Container(
          width: DS.s(6),
          height: DS.s(6),
          decoration: const BoxDecoration(color: ExploreLook.activeDot, shape: BoxShape.circle),
        ),
        Gap.h(5),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(label, maxLines: 1, softWrap: false, style: PersonPortraitCard.chipStyle.copyWith(color: PersonTint.pillInk)),
          ),
        ),
      ],
    ),
  );
}
