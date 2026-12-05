import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../config/error_messages.dart';
import '../../../../widgets/profile_avatar.dart';
import '../../../../design/design.dart';
import '../../../buddy/buddies/models/buddy_models.dart';
import '../../../buddy/shared/widgets/buddy_page.dart';
import '../../../friends/friend_state_store.dart';
import '../../../friends/models/friend_models.dart';
import '../../../friends/widgets/friend_button.dart';
import '../../../friends/widgets/person_photo.dart';
import '../../../friends/widgets/plus_crown.dart';
import '../../shared/social_models.dart';
import '../../shared/social_strings.dart';
import '../../shared/widgets/person_actions.dart';
import '../social_strings_a.dart';
import 'profile_look.dart';
import 'profile_sections.dart';
import 'profile_strings.dart';
import 'traveller_profile_controller.dart';

/// P4a-P4d, another person's profile (Hopsiko layout only): full photo with name and age, About / Interests / Skills cards,
/// ONE floating button. A friends-only profile seen by a non-friend shows only the photo, name and age and the private note.
class TravellerProfileScreen extends StatefulWidget {
  const TravellerProfileScreen({super.key, required this.userId});

  final String userId;

  static const Key menuKey = ValueKey('traveller_menu');
  static const Key backKey = ValueKey('traveller_back');
  static const Key topBarKey = ValueKey('traveller_top_bar');
  static const Key photoKey = ValueKey('traveller_photo');
  static const Key nameKey = ValueKey('traveller_name_age');
  static const Key privateKey = ValueKey('traveller_private_note');
  static const Key fabKey = ValueKey('traveller_friend_button');

  /// Photo height: 60% of the screen, kept between 300 and 520 design units.
  static double photoHeight(BuildContext context) => DS.s((MediaQuery.sizeOf(context).height * 0.6 / DS.size).clamp(300.0, 520.0));

  @override
  State<TravellerProfileScreen> createState() => _TravellerProfileScreenState();
}

class _TravellerProfileScreenState extends State<TravellerProfileScreen> {
  late final String _tag = 'traveller-${widget.userId}-${identityHashCode(this)}';
  late final TravellerProfileController c = Get.put(TravellerProfileController(userId: widget.userId), tag: _tag);

  @override
  void dispose() {
    Get.delete<TravellerProfileController>(tag: _tag);
    super.dispose();
  }

  Future<void> _menu() async {
    final p = c.profile.value;
    if (p == null) return;
    await PersonActions.showMenu(context, person: p.person, contextName: BuddyContext.profile, onBlocked: () {
      FriendStateStore.to.set(widget.userId, FriendState.none);
      if (mounted) Navigator.of(context).maybePop();
    });
  }

  Widget _glass({required Key key, required IconData icon, required String label, required VoidCallback onTap}) => Tap3D(
        tapKey: key,
        onTap: onTap,
        label: label,
        exclude: true,
        child: Container(
          width: HeaderButton3D.size,
          height: HeaderButton3D.size,
          decoration: BoxDecoration(shape: BoxShape.circle, color: ProfileLook.dark.withValues(alpha: Alpha.half)),
          child: Icon(icon, size: HeaderButton3D.art, color: DesignColors.onPrimary),
        ),
      );

  Widget _topBar() => Positioned(
        key: TravellerProfileScreen.topBarKey,
        left: DS.s(14),
        right: DS.s(14),
        top: MediaQuery.paddingOf(context).top + DS.gv(8),
        child: Row(
          children: [
            _glass(key: TravellerProfileScreen.backKey, icon: Icons.arrow_back_rounded, label: 'Back', onTap: () => Navigator.of(context).maybePop()),
            const Spacer(),
            _glass(key: TravellerProfileScreen.menuKey, icon: Icons.more_vert_rounded, label: '${SocialStrings.report} / ${SocialStrings.block}', onTap: _menu),
          ],
        ),
      );

  Widget _photo(TravellerProfile p) {
    final h = TravellerProfileScreen.photoHeight(context);
    return SizedBox(
      key: TravellerProfileScreen.photoKey,
      height: h,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PersonPhoto(seed: p.person.userId, initial: p.person.initial, photoUrl: p.person.photoUrl),
          if (ProfileAvatar.usable(p.person.photoUrl) != null) const DecoratedBox(decoration: BoxDecoration(gradient: ProfileLook.photoShade)),
          Positioned(
            left: DS.s(20),
            right: DS.s(20),
            bottom: DS.s(62),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Semantics(
                    header: true,
                    child: Text(
                      ProfileStrings.nameAge(p.person.name, p.age),
                      key: TravellerProfileScreen.nameKey,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Ink3D.text(22, FontWeight.w700, DesignColors.onPrimary, height: 1.2, letterSpacing: 0),
                    ),
                  ),
                ),
                if (p.plus) ...[Gap.h(6), PlusCrown(show: p.plus, size: 26)],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _privateNote(TravellerProfile p) => Container(
        key: TravellerProfileScreen.privateKey,
        padding: DS.sym(h: 18, v: 16),
        decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(ProfileLook.cardRadius), boxShadow: ProfileLook.cardShadow),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const ExcludeSemantics(child: Art3D(asset: ListingArt.locked, size: 46, shadowBlur: 3, shadowOffset: Offset(3, 4))),
            Gap.h(12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(ProfileStrings.privateTitle, style: Ink3D.text(15.5, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
                  Gap.v(2),
                  Text(ProfileStrings.privateLine(p.person.name.trim().split(' ').first), style: Ink3D.text(14.5, FontWeight.w400, Ink3D.sub, height: 1.5, letterSpacing: 0)),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _content(TravellerProfile p) {
    final fabRoom = DS.s(ProfileLook.fab) + DS.s(28) * 2 + MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: DesignColors.scaffold,
      body: KitStatusBar(
        lightIcons: true,
        child: Stack(
          children: [
            SingleChildScrollView(
              padding: EdgeInsets.only(bottom: fabRoom),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _photo(p),
                  Transform.translate(
                    offset: Offset(0, -DS.s(30)),
                    child: Container(
                      padding: DS.gapInsets(l: 16, t: 16, r: 16),
                      decoration: BoxDecoration(color: ListingPalette.indigo.page, borderRadius: DS.br(const BorderRadius.vertical(top: Radius.circular(30)))),
                      child: p.privateLocked
                          ? _privateNote(p)
                          : ProfileChipsSection(about: p.about, homeCity: p.person.homeCity, interests: p.interests, skills: p.skills),
                    ),
                  ),
                ],
              ),
            ),
            _topBar(),
            Positioned(
              left: DS.s(20),
              right: DS.s(20),
              bottom: DS.s(28) + MediaQuery.paddingOf(context).bottom,
              child: Center(
                child: FriendButton(
                  key: TravellerProfileScreen.fabKey,
                  userId: p.person.userId,
                  state: p.friend,
                  name: p.person.name,
                  photoUrl: p.person.photoUrl,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _failedTitle() {
    final e = c.loadError;
    return (e == null ? null : ErrorMessages.messageFor(e, fallback: SocialStrings.failed)) ?? SocialStrings.failed;
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final p = c.profile.value;
      final st = c.state.value;
      if (st == TravellerLoad.ready && p != null) return _content(p);
      return BuddyPage(
        title: p?.person.name ?? '',
        body: switch (st) {
          TravellerLoad.gone => Padding(padding: DS.gapInsets(t: 40), child: StateCard(title: SocialStringsA.travellerGone, asset: ListingArt.panda)),
          TravellerLoad.offline => Padding(
              padding: DS.gapInsets(t: 40),
              child: StateCard.error(title: SocialStrings.offline, actionLabel: SocialStrings.retry, onAction: c.load),
            ),
          TravellerLoad.failed => Padding(
              padding: DS.gapInsets(t: 40),
              child: StateCard.error(title: _failedTitle(), actionLabel: SocialStrings.retry, onAction: c.load),
            ),
          _ => Padding(
              padding: DS.gapInsets(l: 18, t: 8, r: 18),
              child: Column(children: [SkeletonBox(height: DS.s(300), borderRadius: DS.circular(30)), Gap.v(22), SkeletonBox(height: DS.s(120), borderRadius: DS.circular(24))]),
            ),
        },
      );
    });
  }
}
