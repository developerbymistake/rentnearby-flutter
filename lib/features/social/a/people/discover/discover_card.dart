import 'package:flutter/material.dart';

import '../../../../../design/design.dart';
import '../../../../buddy/shared/buddy_look.dart';
import '../../../../buddy/shared/widgets/buddy_avatar.dart';
import '../../../shared/data/follow_api.dart';
import '../../../shared/social_models.dart';
import '../../../shared/social_nav.dart';
import '../../../shared/widgets/follow_button.dart';
import '../../../shared/widgets/travel_level_widgets.dart';
import '../../social_strings_a.dart';
import '../people_strings.dart';

/// One suggested traveller (I-15 grid card; [small] = rail card of B1/B2: no username, no X).
class DiscoverCard extends StatelessWidget {
  const DiscoverCard({
    super.key,
    required this.item,
    required this.reason,
    this.onHide,
    this.onFollowChanged,
    this.small = false,
    this.api = const FollowApi(),
  });

  final DiscoverPerson item;
  final String reason;
  final VoidCallback? onHide;
  final void Function(bool iFollow, bool requested)? onFollowChanged;
  final bool small;
  final FollowApi api;

  static Key keyOf(String userId) => ValueKey('discover_$userId');
  static Key hideKeyOf(String userId) => ValueKey('discover_hide_$userId');
  static Key pillKeyOf(String userId) => ValueKey('discover_pill_$userId');

  static String artOf(String kind) => switch (kind) {
        DiscoverReasonKinds.sameTrip => ListingArt.mountain,
        DiscoverReasonKinds.travelledWith => ListingArt.luggage,
        DiscoverReasonKinds.near => ListingArt.roundPushpin,
        DiscoverReasonKinds.interests || DiscoverReasonKinds.places => ListingArt.compass,
        _ => ListingArt.panda,
      };

  Widget _avatar() {
    final p = item.person;
    final size = small ? BuddyAvatarSize.md : BuddyAvatarSize.lg;
    final level = p.travelLevel;
    return SizedBox(
      width: DS.s(size.box),
      height: DS.s(size.box),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          BuddyAvatar(initial: p.initial, seed: p.userId, size: size, photoUrl: p.photoUrl),
          Positioned(
            right: -DS.s(4),
            bottom: -DS.s(2),
            child: Semantics(label: level.name, excludeSemantics: true, child: TrophyTile(level: level, size: LevelSizes.badge, round: true)),
          ),
        ],
      ),
    );
  }

  // Rail card (B1/B2): small art and one line of reason.
  Widget _reasonLine() => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ExcludeSemantics(child: Art3D(asset: artOf(item.reason.kind), size: 16, shadowBlur: 2, shadowOffset: const Offset(1, 2))),
          Gap.h(5),
          Flexible(child: Text(reason, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: Ink3D.text(12.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0))),
        ],
      );

  // Grid card: one short reason in a pill.
  Widget _reasonPill() => Container(
        key: pillKeyOf(item.person.userId),
        padding: DS.sym(h: 10, v: 3),
        decoration: BoxDecoration(color: ListingPalette.indigo.tint, borderRadius: DS.circular(12)),
        child: Text(reason, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: Ink3D.text(12.5, FontWeight.w400, BuddyLook.indigoText, letterSpacing: 0)),
      );

  @override
  Widget build(BuildContext context) {
    final p = item.person;
    final hide = onHide;
    final handle = PeopleStrings.handleLine(p.username, p.homeCity);
    final body = Padding(
      padding: small ? DS.insets(l: 8, t: 12, r: 8, b: 10) : DS.insets(l: 10, t: 14, r: 10, b: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _avatar(),
          Gap.v(small ? 8 : 10),
          Text(p.shortName, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: Ink3D.text(15, FontWeight.w600, Ink3D.title, letterSpacing: 0)),
          if (!small)
            Text(handle.isEmpty ? ' ' : handle, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: Ink3D.text(12.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
          Gap.v(small ? 6 : 8),
          if (small) _reasonLine() else _reasonPill(),
          Gap.v(small ? 10 : 12),
          FollowButton(
            userId: p.userId,
            iFollow: item.iFollow,
            followRequested: item.followRequested,
            followsMe: item.followsMe,
            compact: true,
            wide: !small,
            api: api,
            onChanged: onFollowChanged,
          ),
        ],
      ),
    );
    return Container(
      key: keyOf(p.userId),
      decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.br(CardRadius.card), boxShadow: BuddyLook.cardShadows(DS.size)),
      child: Stack(
        children: [
          Tap3D(onTap: () => SocialNav.openTraveller(p.userId), label: p.name, child: body),
          if (hide != null && !small)
            Positioned(
              top: 0,
              right: 0,
              child: Tap3D(
                tapKey: hideKeyOf(p.userId),
                onTap: hide,
                label: SocialStringsA.hideLabel(p.shortName),
                exclude: true,
                child: SizedBox(
                  width: DS.s(KitMetrics.touch),
                  height: DS.s(KitMetrics.touch),
                  child: Icon(Icons.close_rounded, size: DS.s(16), color: Form3D.hint),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
