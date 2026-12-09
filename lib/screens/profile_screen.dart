import 'dart:io';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/replies_kit.dart';
import 'package:bakhli/design/extra/sheet_close_button.dart';
import 'package:bakhli/design/extra/ext_buddy.dart';
import '../config/app_routes.dart';
import '../config/app_tabs.dart';
import '../config/profile_photo_strings.dart';
import '../controllers/auth_controller.dart';
import '../controllers/profile_photo_controller.dart';
import '../controllers/plan_controller.dart';
import '../models/my_plan_model.dart';
import '../controllers/tab_config_controller.dart';
import '../features/outings/outing_route_names.dart';
import '../features/buddy/buddy_strings.dart';
import '../features/buddy/username_actions.dart';
import '../features/buddy/widgets/username_qr_sheet.dart';
import '../utils/account_delete_message.dart';
import '../utils/app_date_format.dart';
import '../utils/app_toast.dart';
import '../utils/input_formatters.dart';
import '../widgets/profile_avatar.dart';
import '../widgets/profile_photo_circle.dart';
import '../widgets/role_option_card.dart';
import '../widgets/tab_header.dart';
import 'privacy_policy_screen.dart';
import 'terms_of_service_screen.dart';
import '../features/buddy/offline/logout_guard.dart';
import '../features/owner_core/plan/plan_card_state.dart';
import '../features/owner_core/plan/profile_plan_card.dart';
import '../features/owner_core/ui/owner_ui.dart';
import '../features/social/a/profile/profile_look.dart';
import '../features/trip/widgets/hub/hub_tokens.dart';
import '../widgets/account_blockers_sheet.dart';
import 'profile/profile_rows.dart';

part 'profile/owner_profile_cover.dart';
part 'profile/profile_actions.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  static const Key coverKey = ValueKey('owner_profile_cover');
  static const Key plansKey = ValueKey('owner_profile_plans');
  static const Key photoButtonKey = ValueKey('owner_profile_photo_button');

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _auth = Get.find<AuthController>();
  final _photo = ProfilePhotoController.ensure();

  static const int _count = 9;

  bool _pastCover = false;

  // Owners get the cover look; a traveller who falls back to this screen keeps the plain one.
  bool get _ownerLook => !_auth.canUseTravellerFeatures || _auth.isOwnerShell;

  @override
  void initState() {
    super.initState();
    final user = _auth.user.value;
    if (user != null && user.username == null) _auth.refreshProfile();
  }

  static final ListingTone _tone = ListingTone.indigo;
  static final ListingTone _bad = ListingTone.coral;
  static final LinearGradient _logoutGradient = LinearGradient(
    colors: [ListingTone.cC.g2, ListingTone.coral.g2],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  String _initials(String? name) {
    if (name == null || name.trim().isEmpty) return '';
    return name.trim().characters.first.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ListingPalette.indigo.page,
      resizeToAvoidBottomInset: false,
      body: TabEntrance(
        tab: AppTabs.profile,
        child: Obx(() => _ownerLook ? _ownerBody() : _plainBody()),
      ),
    );
  }

  String get _title => Get.find<TabConfigController>().displayNameForIndex(AppTabs.profile, 'Profile');

  Widget _plainBody() {
    var i = 0;
    Widget item(Widget w) => StaggerItem(index: i++, child: w);
    final body = SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: StaggerHost(
        count: _count,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _hero(),
            Gap.v(16),
            item(Obx(() => _auth.isOwner ? _buildPlansCard() : const SizedBox.shrink())),
            ..._sections(item, owner: false),
          ],
        ),
      ),
    );
    return Obx(() => TabHeaderFrame(
          title: _title,
          subtitle: 'Your account',
          color: ListingPalette.indigo.page,
          child: body,
        ));
  }

  Widget _ownerBody() {
    return Builder(builder: (context) {
      var i = 0;
      Widget item(Widget w) => StaggerItem(index: i++, child: w);
      final top = MediaQuery.paddingOf(context).top;
      final height = _OwnerCover.heightOf(context);
      return KitStatusBar(
        lightIcons: !_pastCover,
        child: DecoratedBox(
          decoration: const BoxDecoration(gradient: HubTokens.pageGradient),
          child: Material(
            type: MaterialType.transparency,
            child: Stack(
              fit: StackFit.expand,
              children: [
                NotificationListener<ScrollNotification>(
                  onNotification: (n) => _onOwnerScroll(n, height - top - DS.s(ProfileLook.statsOverlap)),
                  child: SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    child: StaggerHost(
                      count: _count,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _ownerHead(height),
                          ..._sections(item, owner: true),
                        ],
                      ),
                    ),
                  ),
                ),
                if (_pastCover) Positioned(left: 0, right: 0, top: 0, height: top, child: const ColoredBox(color: OwnerUi.headerFill)),
              ],
            ),
          ),
        ),
      );
    });
  }

  bool _onOwnerScroll(ScrollNotification n, double edge) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    final past = n.metrics.pixels > edge;
    if (past != _pastCover) setState(() => _pastCover = past);
    return false;
  }

  /// The cover with the Plans & Billing card over its lower edge (the place of the traveller's stats card).
  Widget _ownerHead(double height) {
    final cover = _OwnerCover(key: ProfileScreen.coverKey, auth: _auth, photo: _photo, title: () => _title, onEditName: _openEditNameSheet);
    return Obx(() {
      if (!_auth.isOwner) return SizedBox(height: height, child: cover);
      return Stack(
        children: [
          Positioned(left: 0, right: 0, top: 0, height: height, child: cover),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: height - DS.s(ProfileLook.statsOverlap)),
              KeyedSubtree(key: ProfileScreen.plansKey, child: _buildPlansCard(owner: true)),
            ],
          ),
        ],
      );
    });
  }

  List<Widget> _sections(Widget Function(Widget) item, {required bool owner}) => [
        Obx(() => ProfileRows.forShell(_auth.shellKind.value)),
        item(Obx(() => _auth.canUseTravellerFeatures
            ? _sectionGroup(BuddyStrings.sectionUsername, [_usernameTile()], owner: owner)
            : const SizedBox.shrink())),
        item(_sectionGroup('ACCOUNT', [
          _accountPhoneTile(),
          _accountVisibilityTile(),
          _accountRoleTile(),
        ], owner: owner)),
        item(Obx(() {
          final rows = <({String art, String title, String route})>[
            if (_auth.canOpenRoute(OutingRouteNames.myOutings)) (art: ListingArt.luggage, title: 'My Trips', route: OutingRouteNames.myOutings),
            if (_auth.jobsBrowseEnabled && ProfileRows.showsJobsFeed(_auth.shellKind.value)) (art: ListingArt.briefcase, title: 'Jobs', route: AppRoutes.jobs),
            (art: ListingArt.warning, title: 'My Reports', route: AppRoutes.myFiledReports),
          ];
          return _sectionGroup('ACTIVITY', [
            for (var r = 0; r < rows.length; r++)
              IconRow3D(
                art: rows[r].art,
                title: rows[r].title,
                divider: r > 0,
                onTap: () => Get.toNamed(rows[r].route),
              ),
          ], owner: owner);
        })),
        item(_sectionGroup('SUPPORT', [
          IconRow3D(art: ListingArt.speechBalloon, title: 'Contact Support', onTap: ProfileActions.contactSupport),
          IconRow3D(art: ListingArt.star, title: 'Rate App', divider: true, onTap: ProfileActions.rateApp),
          IconRow3D(art: ListingArt.airplane, title: 'Share App', divider: true, onTap: ProfileActions.shareApp),
        ], owner: owner)),
        item(_sectionGroup('LEGAL', [
          IconRow3D(
            art: ListingArt.clipboard,
            title: 'Privacy Policy',
            onTap: ProfileActions.openPrivacy,
          ),
          IconRow3D(
            art: ListingArt.clipboard,
            title: 'Terms of Service',
            divider: true,
            onTap: ProfileActions.openTerms,
          ),
        ], owner: owner)),
        item(_logoutButton()),
        item(Builder(
          builder: (inner) => Padding(
            padding: EdgeInsets.fromLTRB(DS.s(18), DS.gv(14), DS.s(18), BarMetrics.bodyBottomOf(inner)),
            child: Center(
              child: Obx(() => TextLink(
                    label: 'Delete Account',
                    onTap: _auth.isLoading.value ? null : () => ProfileActions.confirmDeleteAccount(context),
                  )),
            ),
          ),
        )),
      ];

  Widget _hero() {
    return Padding(
      padding: DS.insets(l: 16, t: 4, r: 16),
      child: Container(
        width: double.infinity,
        padding: DS.insets(l: 20, t: 28, r: 20, b: 30),
        decoration: BoxDecoration(
          gradient: _tone.gradient,
          borderRadius: BorderRadius.circular(DS.radius(32)),
          boxShadow: [BoxShadow(color: _tone.haloBase.withValues(alpha: Alpha.scrim), offset: DS.shadowOffset(const Offset(0, 8)), blurRadius: DS.shadowBlur(20))],
        ),
        child: Obx(() {
          final name = _auth.profileName.value;
          return Row(
            children: [
              _photoButton(name),
              Gap.h(12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Flexible(child: _HeroName(name.trim().isNotEmpty ? name.trim() : 'Your Profile')),
                        Semantics(
                          button: true,
                          label: ProfilePhotoStrings.semEditName,
                          excludeSemantics: true,
                          child: PressScale(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: _openEditNameSheet,
                              child: SizedBox(
                                width: KitMetrics.touch,
                                height: DS.s(28),
                                child: Padding(
                                  padding: EdgeInsets.only(left: DS.gh(8)),
                                  child: Align(alignment: Alignment.centerLeft, child: ProfileRoundButton(icon: Icons.edit_rounded, color: _tone.g2)),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    Gap.v(4),
                    Obx(() => FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            '+91 ${_auth.profilePhone.value}',
                            style: Ink3D.text(14, FontWeight.w400, DesignColors.onPrimary.withValues(alpha: Alpha.v90)),
                            maxLines: 1,
                          ),
                        )),
                  ],
                ),
              ),
            ],
          );
        }),
        ),
    );
  }

  Widget _photoButton(String name) {
    return Obx(() {
      final busy = _photo.busy.value;
      final failed = _photo.failed.value && _photo.localPath.value != null;
      return SizedBox(
        width: DS.s(72),
        height: DS.s(72),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: Semantics(
                container: true,
                button: true,
                enabled: !busy,
                label: ProfilePhotoStrings.semChangePhoto,
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: busy ? null : () => _photo.change(context),
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: ProfilePhotoCircle(
                      size: DS.s(66),
                      url: _auth.user.value?.profilePhotoUrl,
                      localPath: busy ? _photo.localPath.value : null,
                      placeholderPath: _photo.placeholderPath,
                      busy: busy,
                      failed: failed,
                      ringColor: DesignColors.onPrimary.withValues(alpha: Alpha.v60),
                      ringWidth: DS.s(3),
                      failColor: ListingTone.coral.g1,
                      fallback: _avatar(name),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 0,
              bottom: 0,
              child: failed
                  ? Semantics(
                      container: true,
                      button: true,
                      label: ProfilePhotoStrings.semRetryUpload,
                      excludeSemantics: true,
                      child: PressScale(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _photo.retryChange,
                          child: ProfileRoundButton(icon: Icons.refresh_rounded, color: _bad.g2),
                        ),
                      ),
                    )
                  : IgnorePointer(
                      child: ExcludeSemantics(
                        child: Opacity(
                          opacity: busy ? Alpha.v45 : 1,
                          child: ProfileRoundButton(icon: Icons.edit_rounded, color: _tone.g2),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      );
    });
  }

  Widget _avatar(String name) {
    final initials = _initials(name);
    return ColoredBox(
      color: DesignColors.onPrimary.withValues(alpha: Alpha.v25),
      child: Center(
        child: initials.isNotEmpty
            ? Text(initials, maxLines: 1, style: Ink3D.text(28, FontWeight.w700, DesignColors.onPrimary, letterSpacing: 0))
            : ClipOval(
                child: Image.asset('assets/images/design/images/userImage.webp', width: DS.s(54), height: DS.s(54), fit: BoxFit.cover)),
      ),
    );
  }

  Widget _gradientPill(String label, VoidCallback onTap) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: PressScale(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Container(
              padding: DS.sym(h: 18, v: 9),
              decoration: BoxDecoration(
                gradient: _tone.gradient,
                borderRadius: DS.circular(22),
                boxShadow: [BoxShadow(color: _tone.haloBase.withValues(alpha: Alpha.half), offset: DS.shadowOffset(const Offset(1.1, 4)), blurRadius: DS.shadowBlur(8))],
              ),
              child: Text(label, maxLines: 1, style: Ink3D.text(14, FontWeight.w700, DesignColors.onPrimary)),
            ),
          ),
        ),
      );

  Widget _planPill(String label, VoidCallback onTap) => ConstrainedBox(
        constraints: BoxConstraints(maxWidth: DS.s(104)),
        child: FittedBox(fit: BoxFit.scaleDown, child: _gradientPill(label, onTap)),
      );

  Widget _buildPlansCard({bool owner = false}) {
    final plans = Get.find<PlanController>();
    final compact = MediaQuery.sizeOf(context).width < 340 || MediaQuery.textScalerOf(context).scale(10) > 11.5;
    final body = Obx(() {
        final me = plans.myPlan.value;
        final name = me.planName.toLowerCase().contains('plan') ? me.planName : '${me.planName} plan';
        final copy = me.paymentEnabled ? PlanCopies.of(me.featureKey) : null;
        final role = copy == null ? null : ProfilePlanCard.lineFor(copy, me);
        final line = role == null || role == me.planName ? name : role;
        return _row(
          art: ListingArt.moneyBag,
          title: 'Plans & Billing',
          fitTitle: true,
          bold: true,
          below: Text(line, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(13, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
          onTap: () => Get.toNamed(AppRoutes.plansBilling),
          trailing: me.paymentEnabled && !compact
              ? (owner
                  ? OwnerButton(label: me.hasPaidPlan ? 'Manage' : 'Upgrade', onTap: () => Get.toNamed(AppRoutes.plansBilling))
                  : _planPill(me.hasPaidPlan ? 'Manage' : 'Upgrade', () => Get.toNamed(AppRoutes.plansBilling)))
              : Icon(Icons.chevron_right_rounded, size: DS.s(22), color: DesignColors.textDisabled),
        );
    });
    if (owner) return OwnerCard(margin: DS.insets(l: 18, r: 18), padding: DS.sym(h: 4, v: 5), child: body);
    return WhiteCard3D(padding: DS.sym(h: 4, v: 5), child: body);
  }

  Widget _sectionGroup(String label, List<Widget> children, {required bool owner}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(DS.s(22), DS.gv(22), DS.s(22), DS.gv(12)),
          child: Text(label, style: Ink3D.text(12, FontWeight.w700, Ink3D.grey, letterSpacing: 0.8)),
        ),
        owner
            ? OwnerCard(margin: DS.insets(l: 18, r: 18), padding: DS.sym(v: 6), child: Column(children: children))
            : WhiteCard3D(child: Column(children: children)),
      ],
    );
  }

  Widget _row({
    required String art,
    required String title,
    Widget? titleWidget,
    Color? titleColor,
    Color? artTint,
    Widget? below,
    Widget? trailing,
    VoidCallback? onTap,
    bool divider = false,
    bool fitTitle = false,
    bool bold = false,
  }) {
    final style = Ink3D.text(16, bold ? FontWeight.w700 : FontWeight.w500, titleColor ?? Ink3D.title, letterSpacing: 0, height: 1.3);
    final row = Container(
      decoration: divider ? const BoxDecoration(border: Border(top: BorderSide(color: Ink3D.line))) : null,
      padding: DS.sym(h: 18, v: 13),
      child: Row(
        children: [
          SizedBox(
            width: DS.s(56),
            height: DS.s(56),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: artTint ?? _tone.haloBase.withValues(alpha: Alpha.v14), borderRadius: DS.circular(16)),
                  ),
                ),
                Positioned(
                  left: -DS.s(2),
                  top: -DS.s(10),
                  child: ExcludeSemantics(
                    child: Art3D(asset: art, size: 66, shadowBlur: 4, shadowOffset: const Offset(3, 5), shadowAlpha: 0.28),
                  ),
                ),
              ],
            ),
          ),
          Gap.h(14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                titleWidget ??
                (fitTitle
                    ? FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(title, maxLines: 1, style: style))
                    : Text(title, maxLines: 3, overflow: TextOverflow.ellipsis, style: style)),
                if (below != null) Padding(padding: EdgeInsets.only(top: DS.s(4)), child: below),
              ],
            ),
          ),
          if (trailing != null) ...[Gap.h(8), trailing],
        ],
      ),
    );
    if (onTap == null) return row;
    return Semantics(button: true, child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: row));
  }

  Widget _pill(String text, IconData icon, Color color, Color surface) => Container(
        padding: DS.sym(h: 9, v: 3),
        decoration: BoxDecoration(color: surface, borderRadius: DS.circular(12)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: color, size: DS.s(12)),
          Gap.h(4),
          Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(11, FontWeight.w600, color, letterSpacing: 0))),
        ]),
      );

  Widget _usernameTile() {
    return Obx(() {
      final username = _auth.user.value?.username;
      return _row(
        art: ListingArt.key,
        title: username ?? BuddyStrings.usernameLoading,
        titleWidget: username == null ? Semantics(label: BuddyStrings.usernameLoading, child: const BuddySkeletonBar(width: 130, height: 16)) : null,
        titleColor: DesignColors.tealDeep,
        artTint: BuddyInk.artTint,
        fitTitle: true,
        bold: true,
        below: Text(BuddyStrings.myUsername, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(13, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            BuddyRoundButton(
              icon: Icons.qr_code_2_rounded,
              label: BuddyStrings.showQr,
              onTap: username == null ? null : () => UsernameQrSheet.show(context, username: username, name: _auth.profileName.value),
            ),
            Gap.h(6),
            BuddyRoundButton(
              icon: Icons.copy_rounded,
              label: BuddyStrings.copyUsername,
              onTap: username == null ? null : () => UsernameActions.copy(username),
            ),
          ],
        ),
      );
    });
  }

  Widget _accountPhoneTile() {
    return Obx(() {
      final verified = _auth.profilePhoneVerified.value;
      final locked = _auth.profilePhoneChangeLocked.value;
      return _row(
        art: ListingArt.key,
        title: '+91 ${_auth.profilePhone.value}',
        fitTitle: true,
        below: verified
            ? _pill('Verified', Icons.verified_rounded, DesignColors.goodDeep, RepliesTone.goodSurface)
            : _pill('Not verified', Icons.warning_amber_rounded, DesignColors.warnDeep, RepliesTone.warnSurface),
        trailing: locked
            ? null
            : Semantics(
                button: true,
                label: 'Change',
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: ProfileActions.changePhone,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: DS.s(KitMetrics.touch)),
                    child: Padding(
                      padding: EdgeInsets.only(left: DS.s(8)),
                      child: Center(
                        widthFactor: 1,
                        child: Text('Change', maxLines: 1, style: Ink3D.text(13, FontWeight.w700, _tone.g2)),
                      ),
                    ),
                  ),
                ),
              ),
      );
    });
  }

  Widget _accountVisibilityTile() {
    return Obx(() => _row(
          art: ListingArt.star,
          title: 'Contact visible to public',
          below: _auth.isOwner
              ? Text(
                  'Always on for owners',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Ink3D.text(13, FontWeight.w400, Ink3D.grey, letterSpacing: 0, height: 1.35),
                )
              : null,
          divider: true,
          trailing: CupertinoSwitch(
            value: _auth.isOwner || (_auth.user.value?.isContactVisible ?? true),
            onChanged: _auth.isOwner || _auth.isLoading.value ? null : _confirmVisibilityChange,
            activeTrackColor: _tone.g2,
          ),
        ));
  }

  Widget _accountRoleTile() {
    return Obx(() {
      final roleKey = _auth.roleKey.value;
      if (!_auth.canRequestRoleChange) return const SizedBox.shrink();
      final u = _auth.user.value;
      final locked = _auth.roleChangeLocked;
      final blockedUntil = u?.roleRequestBlockedUntil;
      final String title;
      final String sub;
      var amber = false;
      if (locked) {
        title = 'Current role';
        sub = RoleVisuals.displayName(roleKey);
      } else {
        title = 'Change role';
        if (u?.hasPendingRoleRequest ?? false) {
          sub = 'Request pending';
          amber = true;
        } else if (blockedUntil != null) {
          sub = 'Try again after ${AppDateFormat.dateTime(blockedUntil)}';
          amber = true;
        } else if (u?.hasRejectedRoleRequest ?? false) {
          sub = 'Request rejected';
          amber = true;
        } else if (!_auth.roleTabActive) {
          sub = 'Paused';
          amber = true;
        } else {
          sub = 'Now: ${RoleVisuals.displayName(roleKey)}';
        }
      }
      return _row(
        art: ListingArt.panda,
        title: title,
        divider: true,
        below: Text(
          sub,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Ink3D.text(13, amber ? FontWeight.w600 : FontWeight.w400, amber ? DesignColors.warnDeep : Ink3D.grey, letterSpacing: 0, height: 1.35),
        ),
        trailing: locked ? null : Icon(Icons.chevron_right_rounded, size: DS.s(22), color: DesignColors.textDisabled),
        onTap: locked ? null : () => Get.toNamed(AppRoutes.roleChange),
      );
    });
  }

  static Widget _fieldBox(Widget field) => Container(
        decoration: BoxDecoration(
          color: DesignColors.onPrimary,
          borderRadius: DS.circular(38),
          boxShadow: DS.shadows(Ink3D.softShadow),
        ),
        child: field,
      );

  Future<void> _openEditNameSheet() async {
    await showDockSheet(
      context,
      backgroundColor: Colors.transparent,
      elevation: 0,
      builder: (sheetCtx) => _EditNameSheet(
        tone: _tone,
        initialName: _auth.profileName.value.trim(),
        onSave: (name) async {
          final error = await _auth.saveName(name);
          if (error == null) {
            if (sheetCtx.mounted && (ModalRoute.of(sheetCtx)?.isCurrent ?? false)) Navigator.pop(sheetCtx);
            if (mounted) AppToast.success('Profile updated');
          }
          return error;
        },
        onCancel: () => Navigator.pop(sheetCtx),
      ),
    );
  }

  Future<void> _confirmVisibilityChange(bool turningOn) => ProfileActions.confirmContactVisibility(context, turningOn);

  Widget _logoutButton() {
    return Padding(
      padding: EdgeInsets.fromLTRB(DS.s(18), DS.gv(30), DS.s(18), 0),
      child: Semantics(
        button: true,
        label: 'Logout',
        excludeSemantics: true,
        child: PressScale(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => ProfileActions.confirmLogout(context),
            child: Container(
              padding: DS.all(15),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: _logoutGradient,
                borderRadius: DS.circular(30),
                boxShadow: [BoxShadow(color: _bad.g2.withValues(alpha: Alpha.v45), offset: DS.shadowOffset(const Offset(3, 8)), blurRadius: DS.shadowBlur(14))],
              ),
              child: Text('Logout', maxLines: 1, style: Ink3D.text(17, FontWeight.w700, DesignColors.onPrimary)),
            ),
          ),
        ),
      ),
    );
  }

  static Dialog _dialog(Widget child) => Dialog(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        elevation: 0,
        insetPadding: DS.sym(h: 24, v: 24),
        child: child,
      );
}

class AccountDeleteBlockedDialog extends StatelessWidget {
  const AccountDeleteBlockedDialog({super.key, required this.reasons, required this.onClose});

  final List<String> reasons;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final tone = _ProfileScreenState._bad;
    return _ProfileScreenState._dialog(
      RepliesEntrance(
        child: _ProfileSheet(
          tone: tone,
          art: ListingArt.clipboard,
          title: 'Cannot delete yet',
          dialog: true,
          primaryLabel: 'OK',
          onPrimary: onClose,
          extra: Padding(
            padding: EdgeInsets.only(top: DS.gv(14)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final r in reasons)
                  Container(
                    margin: EdgeInsets.only(bottom: DS.gv(8)),
                    padding: DS.sym(h: 16, v: 12),
                    decoration: BoxDecoration(color: tone.tint, borderRadius: DS.circular(16)),
                    child: Text(r, style: Ink3D.text(13, FontWeight.w500, tone.text, height: 1.5, letterSpacing: 0)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EditNameSheet extends StatefulWidget {
  const _EditNameSheet({
    required this.tone,
    required this.initialName,
    required this.onSave,
    required this.onCancel,
  });

  final ListingTone tone;
  final String initialName;
  final Future<String?> Function(String) onSave;
  final VoidCallback onCancel;

  @override
  State<_EditNameSheet> createState() => _EditNameSheetState();
}

class _EditNameSheetState extends State<_EditNameSheet> {
  late final TextEditingController _ctrl = TextEditingController(text: widget.initialName);
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    String? error;
    try {
      error = await widget.onSave(_ctrl.text.trim());
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error == null || error.isEmpty ? null : error;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final canSave = _ctrl.text.trim().isNotEmpty;
    final error = _error;
    return PopScope(
      canPop: !_saving,
      child: RepliesEntrance(
        child: _ProfileSheet(
          tone: widget.tone,
          art: ListingArt.profile,
          title: 'Edit name',
          primaryLabel: 'Save',
          primaryLoading: _saving,
          onPrimary: canSave && !_saving ? _save : null,
          secondaryLabel: 'Cancel',
          onSecondary: _saving ? null : widget.onCancel,
          closeEnabled: !_saving,
          extra: Padding(
            padding: EdgeInsets.only(top: DS.gv(18)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                _ProfileScreenState._fieldBox(DeferredAutofocus(
                  autofocus: true,
                  builder: (_, node) => TextFormField(
                    controller: _ctrl,
                    focusNode: node,
                    readOnly: _saving,
                    maxLength: 100,
                    inputFormatters: noEmojiInputFormatters,
                    style: Ink3D.text(16, FontWeight.w500, Ink3D.title, letterSpacing: 0),
                    decoration: InputDecoration(
                      hintText: 'Enter your full name',
                      hintStyle: Ink3D.text(16, FontWeight.w400, Ink3D.hint, letterSpacing: 0),
                      counterText: '',
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      contentPadding: DS.sym(h: 22, v: 16),
                    ),
                    onChanged: (_) => setState(() => _error = null),
                  ),
                )),
                if (error != null)
                  Padding(
                    padding: EdgeInsets.fromLTRB(DS.s(6), DS.gv(8), DS.s(6), 0),
                    child: Text(error, maxLines: 3, overflow: TextOverflow.ellipsis, style: Ink3D.text(13, FontWeight.w600, Form3D.errorText, letterSpacing: 0)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog({required this.onConfirm, required this.onCancel, this.seeker = false});

  final bool seeker;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  static const paidTimeLost = 'Your plan ends now. The paid time left is lost.';

  // A cancelled plan that still runs: deletion is allowed and the rest of the paid time goes with the account.
  static bool paidTimeLeft(MyPlanModel plan, DateTime now) {
    final play = plan.play;
    if (play != null) return !play.autoRenewEnabled && (play.expiryAt?.isAfter(now) ?? false) && !play.expired;
    return plan.isPaid && (plan.endsAt?.isAfter(now) ?? false);
  }

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final TextEditingController _ctrl = TextEditingController();
  late final bool _paidTimeLeft =
      Get.isRegistered<PlanController>() && _DeleteAccountDialog.paidTimeLeft(Get.find<PlanController>().myPlan.value, DateTime.now());

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canDelete = _ctrl.text.trim() == 'DELETE';
    return _ProfileScreenState._dialog(
      RepliesEntrance(
        child: _ProfileSheet(
          tone: _ProfileScreenState._bad,
          art: widget.seeker ? null : ListingArt.clipboard,
          linkSecondary: widget.seeker,
          title: 'Delete Account',
          dialog: true,
          primaryLabel: 'Delete Account',
          onPrimary: canDelete ? widget.onConfirm : null,
          secondaryLabel: 'Cancel',
          onSecondary: widget.onCancel,
          extra: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Gap.v(12),
              Container(
                width: double.infinity,
                padding: widget.seeker ? null : DS.sym(h: 16, v: 12),
                decoration: widget.seeker ? null : BoxDecoration(color: _ProfileScreenState._bad.tint, borderRadius: DS.circular(16)),
                child: Text(
                  'This will delete your account, listings, photos, photo check information and plan, as allowed by law. This cannot be undone.',
                  textAlign: widget.seeker ? TextAlign.center : null,
                  style: widget.seeker
                      ? Ink3D.text(15, FontWeight.w400, Ink3D.copy, height: 1.45, letterSpacing: 0)
                      : Ink3D.text(13, FontWeight.w500, _ProfileScreenState._bad.text, height: 1.5, letterSpacing: 0),
                ),
              ),
              if (_paidTimeLeft) ...[
                Gap.v(10),
                Text(
                  _DeleteAccountDialog.paidTimeLost,
                  style: Ink3D.text(13, FontWeight.w600, _ProfileScreenState._bad.text, height: 1.5, letterSpacing: 0),
                ),
              ],
              Gap.v(18),
              Text('Type DELETE to confirm', style: Ink3D.text(13, FontWeight.w600, Ink3D.grey, letterSpacing: 0)),
              Gap.v(8),
              _ProfileScreenState._fieldBox(DeferredAutofocus(
                autofocus: true,
                builder: (_, node) => TextField(
                  controller: _ctrl,
                  focusNode: node,
                  onChanged: (_) => setState(() {}),
                  textCapitalization: TextCapitalization.characters,
                  style: Ink3D.text(15, FontWeight.w600, Ink3D.title, letterSpacing: 2),
                  decoration: InputDecoration(
                    hintText: 'DELETE',
                    hintStyle: Ink3D.text(15, FontWeight.w400, Ink3D.hint, letterSpacing: 2),
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: OutlineInputBorder(
                        borderRadius: DS.circular(38), borderSide: BorderSide(color: _ProfileScreenState._bad.g2, width: 1.5)),
                    contentPadding: DS.sym(h: 20, v: 14),
                  ),
                ),
              )),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroName extends StatelessWidget {
  const _HeroName(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      const base = 22.0;
      var size = base;
      final scaler = MediaQuery.textScalerOf(context);
      var longest = 0.0;
      for (final w in text.split(RegExp(r'\s+'))) {
        final tp = TextPainter(
          text: TextSpan(text: w, style: Ink3D.text(base, FontWeight.w700, DesignColors.onPrimary)),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
          maxLines: 1,
        )..layout();
        if (tp.width > longest) longest = tp.width;
        tp.dispose();
      }
      final room = c.maxWidth - 6;
      if (longest > room && c.maxWidth.isFinite) size = (base * room / longest).clamp(8.0, base);
      return Text(
        text,
        style: Ink3D.text(size, FontWeight.w700, DesignColors.onPrimary, height: 1.25),
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
      );
    });
  }
}

class _ProfileSheet extends StatelessWidget {
  const _ProfileSheet({
    required this.tone,
    required this.art,
    required this.title,
    this.body = '',
    this.extra,
    required this.primaryLabel,
    required this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
    this.dialog = false,
    this.primaryLoading = false,
    this.closeEnabled = true,
    this.linkSecondary = false,
  });

  final ListingTone tone;
  final String? art;
  final String title;
  final String body;
  final Widget? extra;
  final String primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final bool dialog;
  final bool primaryLoading;
  final bool closeEnabled;
  final bool linkSecondary;

  static double get _artRoom => DS.s(56);
  static const BorderRadius _primaryRadius = BorderRadius.all(Radius.circular(20));

  Widget _button(String label, VoidCallback? onTap, {required bool primary, bool loading = false}) {
    return Padding(
      padding: EdgeInsets.only(top: DS.gv(primary ? 22 : 12)),
      child: Semantics(
        button: true,
        enabled: onTap != null,
        label: label,
        excludeSemantics: true,
        child: Opacity(
          opacity: onTap == null && !loading ? 0.5 : 1,
          child: PressScale(
            enabled: onTap != null,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: Container(
                constraints: BoxConstraints(minHeight: DS.s(primary ? 54 : 50), minWidth: double.infinity),
                padding: DS.sym(h: 14, v: 8),
                alignment: Alignment.center,
                decoration: primary
                    ? BoxDecoration(
                        borderRadius: DS.br(_primaryRadius),
                        gradient: tone.gradient,
                        boxShadow: onTap == null && !loading
                            ? null
                            : [BoxShadow(color: tone.haloBase.withValues(alpha: Alpha.half), offset: DS.shadowOffset(const Offset(1.1, 6)), blurRadius: DS.shadowBlur(14))],
                      )
                    : linkSecondary
                        ? null
                        : BoxDecoration(color: DesignColors.onPrimary, borderRadius: DS.circular(18), boxShadow: DS.shadows(Ink3D.softShadow)),
                child: loading
                    ? SizedBox.square(
                        dimension: DS.s(22),
                        child: const CircularProgressIndicator(strokeWidth: 2.5, color: DesignColors.onPrimary),
                      )
                    : Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Ink3D.text(primary ? 17 : 16, FontWeight.w700, primary ? DesignColors.onPrimary : linkSecondary ? DesignColors.brandNavy : tone.text)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = dialog ? 0.0 : MediaQuery.viewPaddingOf(context).bottom;
    final radius = dialog ? DS.circular(32) : BorderRadius.vertical(top: Radius.circular(DS.radius(32)));
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.topCenter,
      children: [
        Padding(
          padding: art == null ? EdgeInsets.zero : EdgeInsets.only(top: _artRoom),
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: DesignColors.onPrimary,
              borderRadius: radius,
              boxShadow: [BoxShadow(color: TemplateTokens.black.withValues(alpha: Alpha.soft), offset: DS.shadowOffset(const Offset(0, -4)), blurRadius: DS.shadowBlur(24))],
            ),
            child: Material(
              type: MaterialType.transparency,
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(DS.s(22), DS.s(art == null ? 24 : 66), DS.s(22), DS.s(22) + bottom),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: DS.s(520)),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(title,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: Ink3D.text(22, FontWeight.w700, Ink3D.title, height: 1.3)),
                        if (body.isNotEmpty)
                          Padding(
                            padding: EdgeInsets.only(top: DS.s(6)),
                            child: Text(body,
                                maxLines: 6,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: Ink3D.text(15, FontWeight.w400, Ink3D.copy, height: 1.45, letterSpacing: 0)),
                          ),
                        ?extra,
                        _button(primaryLabel, onPrimary, primary: true, loading: primaryLoading),
                        if (secondaryLabel != null) _button(secondaryLabel!, onSecondary, primary: false),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (art != null) Positioned(
          top: 0,
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: Art3D(asset: art!, size: 104, halo: 112, haloColor: tone.haloBase.withValues(alpha: Alpha.v18), shadowAlpha: 0.3),
            ),
          ),
        ),
        if (!dialog) Positioned(top: (art == null ? 0 : _artRoom) + DS.s(12), right: DS.s(12), child: SheetCloseButton(enabled: closeEnabled)),
      ],
    );
  }
}
