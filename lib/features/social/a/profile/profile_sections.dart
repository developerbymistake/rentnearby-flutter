import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../config/app_routes.dart';
import '../../../../design/design.dart';
import '../../../../widgets/empty_section_line.dart';
import '../../../friends/widgets/plus_crown.dart';
import '../../../owner_core/plan/plan_card_state.dart';
import '../../../plan_limits/seeker_plan_keys.dart';
import '../../shared/social_me_controller.dart';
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
      padding: DS.insets(l: 8, t: 4, r: 12, b: 4),
      decoration: BoxDecoration(color: ProfileLook.levelFill, borderRadius: DS.circular(14)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(child: Art3D(asset: l.asset, size: 22, shadowBlur: 2, shadowOffset: const Offset(1, 2))),
          Gap.h(6),
          Flexible(child: Text(ProfileStrings.level(l.index), maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(13.5, FontWeight.w700, DesignColors.onPrimary, letterSpacing: 0))),
        ],
      ),
    );
  }
}

BoxDecoration _whiteCard(double radius, [List<BoxShadow>? shadow]) =>
    BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(radius), boxShadow: shadow ?? ProfileLook.cardShadow);

/// Option A cover: the photo across the width, [actions] top right, name, age and the level chip bottom left.
class ProfileHeroCard extends StatelessWidget {
  const ProfileHeroCard({
    super.key,
    required this.name,
    required this.age,
    required this.level,
    required this.photo,
    required this.actions,
    this.crown = false,
  });

  final String name;
  final int? age;
  final int level;
  final Widget photo;
  final Widget actions;
  final bool crown;

  static const Key nameKey = ValueKey('profile_name_age');

  static double height() => DS.s(ProfileLook.coverHeight, scaled: false);

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        photo,
        Positioned(
          left: DS.s(20),
          right: DS.s(20),
          bottom: DS.s(ProfileLook.statsOverlap + 18),
          child: IgnorePointer(
            child: Column(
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
                            key: nameKey,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Ink3D.text(22, FontWeight.w700, DesignColors.onPrimary, height: 1.2, letterSpacing: 0).copyWith(shadows: ProfileLook.coverTextShadow)),
                      ),
                    ),
                    if (crown) ...[Gap.h(6), PlusCrown(show: crown, size: 22)],
                  ],
                ),
                Gap.v(6),
                LevelChip(level: level),
              ],
            ),
          ),
        ),
        Positioned(right: DS.s(14), top: MediaQuery.paddingOf(context).top + DS.gv(8), child: actions),
      ],
    );
  }
}

/// One cell of the stats card: the number (red dot when [dot]) above the label.
class ProfileTile extends StatelessWidget {
  const ProfileTile({super.key, required this.count, required this.label, required this.onTap, this.dot = false});

  final int count;
  final String label;
  final VoidCallback onTap;
  final bool dot;

  static const Key dotKey = ValueKey('profile_requests_dot');

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$count $label',
      onTap: onTap,
      excludeSemantics: true,
      child: Tap3D(
        onTap: onTap,
        child: Padding(
          padding: DS.sym(h: 4, v: 12),
          child: SizedBox(
            width: double.infinity,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Flexible(child: Text('$count', maxLines: 1, style: Ink3D.text(18, FontWeight.w700, Ink3D.title, height: 1.2, letterSpacing: 0))),
                    if (dot) ...[
                      Gap.h(2),
                      Container(key: dotKey, width: DS.s(8), height: DS.s(8), decoration: const BoxDecoration(shape: BoxShape.circle, color: ProfileLook.dot)),
                    ],
                  ],
                ),
                FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: Ink3D.text(12, FontWeight.w400, Ink3D.sub, letterSpacing: 0))),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The white stats card that overlaps the cover: Trips, Friends, Requests.
class ProfileTiles extends StatelessWidget {
  const ProfileTiles({super.key, required this.trips, required this.friends, required this.requests, required this.onTrips, required this.onFriends, required this.onRequests});

  final int trips;
  final int friends;
  final int requests;
  final VoidCallback onTrips;
  final VoidCallback onFriends;
  final VoidCallback onRequests;

  static const Key tilesKey = ValueKey('profile_tiles');
  static const Key tripsKey = ValueKey('profile_tile_trips');
  static const Key friendsKey = ValueKey('profile_tile_friends');
  static const Key requestsKey = ValueKey('profile_tile_requests');

  static Widget _split(Widget child) => DecoratedBox(
        decoration: const BoxDecoration(border: Border(left: BorderSide(color: ProfileLook.divider))),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      key: tilesKey,
      margin: DS.gapInsets(l: 20, r: 20),
      decoration: _whiteCard(24, ProfileLook.statsShadow),
      child: Row(
        children: [
          Expanded(child: ProfileTile(key: tripsKey, count: trips, label: ProfileStrings.trips, onTap: onTrips)),
          Expanded(child: _split(ProfileTile(key: friendsKey, count: friends, label: ProfileStrings.friends, onTap: onFriends))),
          Expanded(child: _split(ProfileTile(key: requestsKey, count: requests, label: ProfileStrings.requests, dot: requests > 0, onTap: onRequests))),
        ],
      ),
    );
  }
}

/// "Profile N% complete" with its bar and Edit profile; the button moves below when the title would not fit on one line.
class ProfileProgressCard extends StatelessWidget {
  const ProfileProgressCard({super.key, required this.percent, required this.onEdit});

  final int percent;
  final VoidCallback onEdit;

  static const Key cardKey = ValueKey('profile_progress_card');
  static const Key barKey = ValueKey('profile_progress_bar');
  static const Key editKey = ValueKey('profile_edit_button');

  static double _textWidth(BuildContext context, String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: DefaultTextStyle.of(context).style.merge(style)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  @override
  Widget build(BuildContext context) {
    final title = ProfileStrings.completeLabel(percent);
    final style = Ink3D.text(13, FontWeight.w700, Ink3D.title, letterSpacing: 0);
    Widget button(bool wide) => GradientPillButton(
          key: editKey,
          tone: ProfileLook.tone,
          label: ProfileStrings.editProfile,
          onTap: onEdit,
          height: ProfileLook.headerPill,
          fontSize: ProfileLook.headerPillFont,
          expand: wide,
        );
    final progress = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(title, maxLines: 1, softWrap: false, style: style)),
        Gap.v(7),
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: DS.circular(4),
            child: Container(
              key: barKey,
              height: DS.s(8),
              color: ProfileLook.progressTrack,
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: (percent / 100).clamp(0.0, 1.0),
                heightFactor: 1,
                child: const DecoratedBox(decoration: BoxDecoration(gradient: ProfileLook.progressFill)),
              ),
            ),
          ),
        ),
      ],
    );
    return Container(
      key: cardKey,
      margin: DS.gapInsets(l: 20, t: 12, r: 20),
      padding: DS.sym(h: 14, v: 13),
      decoration: _whiteCard(ProfileLook.cardRadius),
      child: LayoutBuilder(builder: (context, box) {
        final buttonRoom = _textWidth(context, ProfileStrings.editProfile, Ink3D.text(ProfileLook.headerPillFont, FontWeight.w700, DesignColors.onPrimary)) + DS.s(48);
        final stack = _textWidth(context, title, style) + DS.gh(12) + buttonRoom > box.maxWidth;
        return stack
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [progress, Gap.v(12), button(true)])
            : Row(children: [Expanded(child: progress), Gap.h(12), button(false)]);
      }),
    );
  }
}

/// The Plus banner of the own profile: same visibility and tap as `PlusBanner`, with Get Plus across the bottom.
class ProfilePlusBanner extends StatefulWidget {
  const ProfilePlusBanner({super.key});

  static const Key bannerKey = ValueKey('plus_banner');

  @override
  State<ProfilePlusBanner> createState() => _ProfilePlusBannerState();
}

class _ProfilePlusBannerState extends State<ProfilePlusBanner> {
  @override
  void initState() {
    super.initState();
    final plans = SeekerPlanKeys.plans;
    if (plans != null && plans.catalog.value == null) plans.loadCatalog();
  }

  @override
  Widget build(BuildContext context) {
    final me = SocialMeController.maybe;
    if (me == null) return const SizedBox.shrink();
    return Obx(() {
      final l = me.itemLimits;
      if (l.isUnknown || me.plus.isPlus || !l.canUpgrade || l.planState == PlanCardState.onHold) return const SizedBox.shrink();
      return _card();
    });
  }

  Widget _card() {
    return Padding(
      padding: DS.gapInsets(l: 20, t: 12, r: 20),
      child: Tap3D(
        onTap: () => Get.toNamed(AppRoutes.plansBilling),
        label: '${ProfileStrings.plusTitle}. ${ProfileStrings.plusLine}. ${ProfileStrings.getPlus}',
        exclude: true,
        child: Container(
          key: ProfilePlusBanner.bannerKey,
          width: double.infinity,
          padding: DS.all(16),
          decoration: BoxDecoration(gradient: ProfileLook.plusCardGradient, borderRadius: DS.circular(24), boxShadow: ProfileLook.plusShadow),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const ExcludeSemantics(child: Art3D(asset: ListingArt.crown, size: 52, shadowAlpha: 0.4)),
                  Gap.h(12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(ProfileStrings.plusTitle, maxLines: 1, softWrap: false, style: Ink3D.text(17, FontWeight.w700, ProfileLook.gold, letterSpacing: 0)),
                        ),
                        Gap.v(3),
                        Text(ProfileStrings.plusLine, style: Ink3D.text(12, FontWeight.w400, DesignColors.onPrimary.withValues(alpha: Alpha.v92), height: 1.4, letterSpacing: 0)),
                      ],
                    ),
                  ),
                ],
              ),
              Gap.v(12),
              Container(
                width: double.infinity,
                padding: DS.sym(h: 16, v: 11),
                decoration: BoxDecoration(color: ProfileLook.gold, borderRadius: DS.circular(22)),
                child: Text(ProfileStrings.getPlus, textAlign: TextAlign.center, style: Ink3D.text(12.5, FontWeight.w700, ProfileLook.plusNavy, letterSpacing: 0)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One of the two tiles side by side (My Trips, My Events).
class ProfileDoorTile extends StatelessWidget {
  const ProfileDoorTile({super.key, required this.art, required this.title, required this.line, required this.gradient, required this.onTap});

  final String art;
  final String title;
  final String? line;
  final Gradient gradient;
  final VoidCallback onTap;

  static Widget _oneLine(String text, TextStyle style) =>
      FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(text, maxLines: 1, softWrap: false, style: style));

  @override
  Widget build(BuildContext context) {
    final sub = line;
    return Semantics(
      button: true,
      label: sub == null ? title : '$title, $sub',
      onTap: onTap,
      excludeSemantics: true,
      child: Tap3D(
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: DS.all(13),
          decoration: BoxDecoration(gradient: gradient, borderRadius: DS.circular(24), boxShadow: ProfileLook.cardShadow),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Art3D(asset: art, size: 54, shadowBlur: 4, shadowOffset: const Offset(3, 5)),
              Gap.v(8),
              _oneLine(title, Ink3D.text(15.5, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
              if (sub != null) _oneLine(sub, Ink3D.text(12, FontWeight.w400, Ink3D.sub, letterSpacing: 0)),
            ],
          ),
        ),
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
                borderRadius: DS.circular(ProfileLook.cardRadius),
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
              decoration: BoxDecoration(color: ProfileLook.chipFill, borderRadius: DS.circular(18)),
              child: Text(t, style: Ink3D.text(14.5, FontWeight.w500, ProfileLook.tagInk, letterSpacing: 0)),
            ),
        ],
      );

  Widget _card(Key key, String title, List<Widget> children) => Container(
        key: key,
        width: double.infinity,
        margin: DS.gapInsets(b: 12),
        padding: DS.sym(h: 18, v: 16),
        decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(ProfileLook.cardRadius), boxShadow: ProfileLook.cardShadow),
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
    Widget none(String line) => EmptySectionLine(line, padding: EdgeInsets.zero);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _card(aboutKey, ProfileStrings.about, [
          if (text.isNotEmpty) Text(text, style: Ink3D.text(14.5, FontWeight.w400, Ink3D.sub, height: 1.5, letterSpacing: 0)),
          if (text.isNotEmpty && city.isNotEmpty) Gap.v(10),
          if (city.isNotEmpty) chips([ProfileStrings.from(city)]),
          if (text.isEmpty && city.isEmpty) none(ProfileStrings.noAbout),
        ]),
        _card(interestsKey, ProfileStrings.interests, [interests.isEmpty ? none(ProfileStrings.noInterests) : chips(interests)]),
        _card(skillsKey, ProfileStrings.skills, [skills.isEmpty ? none(ProfileStrings.noSkills) : chips(skills)]),
      ],
    );
  }
}
