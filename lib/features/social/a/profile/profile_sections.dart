import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../../../friends/widgets/plus_crown.dart';
import '../../shared/travel_levels.dart';
import 'profile_look.dart';
import 'profile_strings.dart';

/// Avatar inside the completion ring with the % badge (mock `.ring`, `.pc`): green arc for the filled part.
class CompletionRing extends StatelessWidget {
  const CompletionRing({super.key, required this.percent, required this.size, required this.child, this.badge = true});

  final int percent;
  final double size;
  final Widget child;
  final bool badge;

  static const Key badgeKey = ValueKey('completion_ring_badge');
  static const double stroke = 6;
  static const double border = 3;

  @override
  Widget build(BuildContext context) {
    final box = DS.s(size);
    return Semantics(
      label: ProfileStrings.completeLabel(percent),
      child: SizedBox(
        width: box,
        height: box + DS.s(8),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            Container(
              width: box,
              height: box,
              decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: ProfileLook.ringShadow),
              child: CustomPaint(
                painter: _RingPainter(value: percent / 100, stroke: DS.s(stroke)),
                child: Padding(
                  padding: EdgeInsets.all(DS.s(stroke)),
                  child: DecoratedBox(
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: DesignColors.surface, width: DS.s(border))),
                    child: ClipOval(child: child),
                  ),
                ),
              ),
            ),
            if (badge)
              Positioned(
                top: box - DS.s(14),
                child: Container(
                  key: badgeKey,
                  padding: DS.sym(h: 10, v: 2),
                  decoration: BoxDecoration(
                    color: ProfileLook.ringDone,
                    borderRadius: DS.circular(12),
                    border: Border.all(color: DesignColors.surface, width: DS.s(2)),
                  ),
                  child: Text(ProfileStrings.percent(percent), maxLines: 1, textScaler: TextScaler.noScaling, style: Ink3D.text(12, FontWeight.w700, DesignColors.onPrimary, letterSpacing: 0)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({required this.value, required this.stroke});

  final double value;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final r = rect.deflate(stroke / 2);
    final track = Paint()
      ..color = ProfileLook.ringTrack
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawArc(r, 0, math.pi * 2, false, track);
    if (value <= 0) return;
    final done = Paint()
      ..color = ProfileLook.ringDone
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;
    canvas.drawArc(r, -math.pi / 2, math.pi * 2 * value.clamp(0.0, 1.0), false, done);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value || old.stroke != stroke;
}

/// Level chip under the name (mock `.lvl2`): the level trophy and "Level N".
class LevelChip extends StatelessWidget {
  const LevelChip({super.key, required this.level});

  final int level;

  static const Key chipKey = ValueKey('profile_level_chip');

  @override
  Widget build(BuildContext context) {
    final l = TravelLevels.at(level);
    return Container(
      key: chipKey,
      padding: DS.insets(l: 8, t: 4, r: 14, b: 4),
      decoration: BoxDecoration(color: ProfileLook.levelFill, borderRadius: DS.circular(14)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(child: Art3D(asset: l.asset, size: 22, shadowBlur: 2, shadowOffset: const Offset(1, 2))),
          Gap.h(6),
          Flexible(child: Text(ProfileStrings.level(l.index), maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(13.5, FontWeight.w700, ProfileLook.levelInk, letterSpacing: 0))),
        ],
      ),
    );
  }
}

/// P1 head (mock `.phd`): the ring on the LEFT; name and age, the level chip and Edit profile on the RIGHT. Below 300 dp of
/// room, or with large text, the right column moves under the ring so nothing is clipped.
class ProfileHeroCard extends StatelessWidget {
  const ProfileHeroCard({
    super.key,
    required this.name,
    required this.age,
    required this.level,
    required this.percent,
    required this.photo,
    required this.onEdit,
    this.crown = false,
  });

  final String name;
  final int? age;
  final int level;
  final int percent;
  final Widget photo;
  final VoidCallback onEdit;
  final bool crown;

  static const Key editKey = ValueKey('profile_edit_button');
  static const Key nameKey = ValueKey('profile_name_age');
  static const double stackBelow = 300;

  @override
  Widget build(BuildContext context) {
    final ring = CompletionRing(percent: percent, size: ProfileLook.ringP1, child: photo);
    final right = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Semantics(
                header: true,
                child: Text(ProfileStrings.nameAge(name, age),
                    key: nameKey, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(22, FontWeight.w700, Ink3D.title, height: 1.2, letterSpacing: 0)),
              ),
            ),
            if (crown) ...[Gap.h(6), PlusCrown(show: crown, size: 22)],
          ],
        ),
        Gap.v(8),
        LevelChip(level: level),
        Gap.v(12),
        WhitePillButton(key: editKey, tone: ProfileLook.tone, label: ProfileStrings.editProfile, onTap: onEdit, height: ProfileLook.headerPill, fontSize: ProfileLook.headerPillFont, expand: false),
      ],
    );
    return LayoutBuilder(builder: (context, box) {
      final scale = MediaQuery.textScalerOf(context).scale(1);
      final stack = box.maxWidth - DS.s(ProfileLook.ringP1) - DS.gh(34) - DS.gh(48) < DS.s(150) || scale > 1.2 && box.maxWidth < DS.s(stackBelow + 120);
      return Padding(
        padding: DS.gapInsets(l: 24, t: 12, r: 24),
        child: stack
            ? Column(crossAxisAlignment: CrossAxisAlignment.center, children: [ring, Gap.v(14), right])
            : Row(children: [ring, Gap.h(34), Expanded(child: right)]),
      );
    });
  }
}

/// One of the three P1 tiles on the existing [SectionTile] (Tap3D press, `SectionTile.skeleton` while loading): clay art,
/// the number above the label.
class ProfileTile extends StatelessWidget {
  const ProfileTile({super.key, required this.art, required this.count, required this.label, required this.onTap});

  final String art;
  final int count;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$count $label',
      onTap: onTap,
      excludeSemantics: true,
      child: SectionTile(
        onTap: onTap,
        padding: EdgeInsets.zero,
        child: Padding(
          padding: DS.insets(l: 6, t: 8, r: 6, b: 8),
          child: SizedBox(
            width: double.infinity,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Art3D(asset: art, size: 46, shadowBlur: 4, shadowOffset: const Offset(3, 5)),
                Gap.v(2),
                Text('$count', maxLines: 1, style: Ink3D.text(18, FontWeight.w700, Ink3D.title, height: 1.2, letterSpacing: 0)),
                Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(12, FontWeight.w400, Ink3D.sub, letterSpacing: 0)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The three P1 tiles: Trips, Friends, Requests; they wrap to two rows on a narrow screen with large text.
class ProfileTiles extends StatelessWidget {
  const ProfileTiles({super.key, required this.trips, required this.friends, required this.requests, required this.onTrips, required this.onFriends, required this.onRequests, this.loading = false});

  final int trips;
  final int friends;
  final int requests;
  final VoidCallback onTrips;
  final VoidCallback onFriends;
  final VoidCallback onRequests;
  final bool loading;

  static const Key tilesKey = ValueKey('profile_tiles');
  static const Key tripsKey = ValueKey('profile_tile_trips');
  static const Key friendsKey = ValueKey('profile_tile_friends');
  static const Key requestsKey = ValueKey('profile_tile_requests');

  @override
  Widget build(BuildContext context) {
    final tiles = loading
        ? [for (var i = 0; i < 3; i++) SectionTile.skeleton(lines: 3)]
        : [
            ProfileTile(key: tripsKey, art: ListingArt.luggage, count: trips, label: ProfileStrings.trips, onTap: onTrips),
            ProfileTile(key: friendsKey, art: ProfileLook.friendsArt, count: friends, label: ProfileStrings.friends, onTap: onFriends),
            ProfileTile(key: requestsKey, art: ListingArt.clipboard, count: requests, label: ProfileStrings.requests, onTap: onRequests),
          ];
    return Padding(
      key: tilesKey,
      padding: DS.gapInsets(l: 20, t: 20, r: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < tiles.length; i++) ...[if (i > 0) Gap.h(10), Expanded(child: tiles[i])],
        ],
      ),
    );
  }
}

/// The dark Plus card (mock `.plusb`): crown art over the left edge, gold title, a white line and an optional gold button.
class ProfilePlusCard extends StatelessWidget {
  const ProfilePlusCard({super.key, required this.title, required this.line, this.action, required this.onTap, this.margin});

  final String title;
  final String line;
  final String? action;
  final VoidCallback onTap;
  final EdgeInsets? margin;

  static const Key cardKey = ValueKey('profile_plus_card');

  @override
  Widget build(BuildContext context) {
    final act = action;
    return Padding(
      padding: margin ?? DS.gapInsets(l: 20, t: 34, r: 20),
      child: Tap3D(
        onTap: onTap,
        label: act == null ? '$title. $line' : '$title. $line. $act',
        exclude: true,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              key: cardKey,
              width: double.infinity,
              constraints: BoxConstraints(minHeight: DS.s(96)),
              padding: DS.insets(l: 108, t: 16, r: 18, b: 14),
              decoration: BoxDecoration(
                gradient: ProfileLook.plusGradient,
                borderRadius: DS.br(const BorderRadius.only(topLeft: Radius.circular(8), topRight: Radius.circular(34), bottomLeft: Radius.circular(8), bottomRight: Radius.circular(8))),
                boxShadow: ProfileLook.plusShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: Ink3D.text(17, FontWeight.w700, ProfileLook.gold, letterSpacing: 0)),
                  Gap.v(3),
                  Text(line, style: Ink3D.text(12, FontWeight.w400, DesignColors.onPrimary.withValues(alpha: Alpha.v92), height: 1.4, letterSpacing: 0)),
                  if (act != null) ...[
                    Gap.v(9),
                    Container(
                      padding: DS.sym(h: 16, v: 6),
                      decoration: BoxDecoration(color: ProfileLook.gold, borderRadius: DS.circular(16)),
                      child: Text(act, maxLines: 1, style: Ink3D.text(12.5, FontWeight.w700, ProfileLook.plusNavy, letterSpacing: 0)),
                    ),
                  ],
                ],
              ),
            ),
            Positioned(left: DS.s(12), top: -DS.s(14), child: const ExcludeSemantics(child: Art3D(asset: ListingArt.crown, size: 86, shadowAlpha: 0.4))),
          ],
        ),
      ),
    );
  }
}

/// P1b: "Request limit reached / Available again at ..." (mock `.limb`), under the Plus banner.
class RequestLimitBanner extends StatelessWidget {
  const RequestLimitBanner({super.key, required this.when});

  final String when;

  static const Key bannerKey = ValueKey('profile_request_limit');

  @override
  Widget build(BuildContext context) => Semantics(
        key: bannerKey,
        liveRegion: true,
        child: Container(
          width: double.infinity,
          margin: DS.gapInsets(l: 20, t: 12, r: 20),
          padding: DS.sym(h: 16, v: 12),
          decoration: BoxDecoration(gradient: ProfileLook.limitGradient, borderRadius: DS.circular(18), boxShadow: ProfileLook.limitShadow),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(ProfileStrings.limitTitle, style: Ink3D.text(15, FontWeight.w700, DesignColors.onPrimary, letterSpacing: 0)),
              Text(ProfileStrings.availableAgain(when), style: Ink3D.text(12.5, FontWeight.w400, DesignColors.onPrimary.withValues(alpha: Alpha.v95), letterSpacing: 0)),
            ],
          ),
        ),
      );
}

/// About, Interests and Skills of another person (P4a-P4c, mock `.c5`): white cards with plain chips.
class ProfileChipsSection extends StatelessWidget {
  const ProfileChipsSection({super.key, required this.about, required this.homeCity, required this.interests, required this.skills});

  final String about;
  final String? homeCity;
  final List<String> interests;
  final List<String> skills;

  static const Key aboutKey = ValueKey('profile_about_card');
  static const Key interestsKey = ValueKey('profile_interests_card');
  static const Key skillsKey = ValueKey('profile_skills_card');

  static Widget chips(List<String> items) => Wrap(
        spacing: DS.gh(8),
        runSpacing: DS.gv(8),
        children: [
          for (final t in items)
            Container(
              padding: DS.sym(h: 16, v: 9),
              decoration: BoxDecoration(color: Form3D.fill, borderRadius: DS.circular(18)),
              child: Text(t, style: Ink3D.text(14.5, FontWeight.w500, Ink3D.body, letterSpacing: 0)),
            ),
        ],
      );

  Widget _card(Key key, String title, List<Widget> children) => Container(
        key: key,
        width: double.infinity,
        margin: DS.gapInsets(b: 12),
        padding: DS.sym(h: 18, v: 16),
        decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(24), boxShadow: ProfileLook.cardShadow),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(header: true, child: Text(title, style: Ink3D.text(20, FontWeight.w700, Ink3D.title, letterSpacing: 0))),
            Gap.v(10),
            ...children,
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final text = about.trim();
    final city = (homeCity ?? '').trim();
    final cards = <Widget>[
      if (text.isNotEmpty || city.isNotEmpty)
        _card(aboutKey, ProfileStrings.about, [
          if (text.isNotEmpty) Text(text, style: Ink3D.text(14.5, FontWeight.w400, Ink3D.sub, height: 1.5, letterSpacing: 0)),
          if (text.isNotEmpty && city.isNotEmpty) Gap.v(10),
          if (city.isNotEmpty) chips([ProfileStrings.from(city)]),
        ]),
      if (interests.isNotEmpty) _card(interestsKey, ProfileStrings.interests, [chips(interests)]),
      if (skills.isNotEmpty) _card(skillsKey, ProfileStrings.skills, [chips(skills)]),
    ];
    if (cards.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: cards);
  }
}
