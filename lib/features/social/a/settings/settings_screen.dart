import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../config/app_routes.dart';
import '../../../../controllers/auth_controller.dart';
import '../../../../design/design.dart';
import '../../../../screens/profile_screen.dart';
import '../../../../utils/app_toast.dart';
import '../../../buddy/buddies/data/buddies_api.dart';
import '../../../buddy/buddies/models/buddy_models.dart';
import '../../../buddy/buddy_live.dart';
import '../../../buddy/shared/buddy_result.dart';
import '../../../buddy/shared/buddy_look.dart';
import '../../../buddy/shared/widgets/buddy_page.dart';
import '../../../outings/models/outing_models.dart';
import '../../../outings/outing_nav.dart';
import '../../../owner_core/plan/plan_card_state.dart';
import '../../../plan_limits/item_limit_strings.dart';
import '../../../plan_limits/plus_gate.dart';
import '../../../plan_limits/seeker_plan_copy.dart';
import '../../../plan_limits/seeker_plan_keys.dart';
import '../../shared/social_formats.dart';
import '../../shared/social_me_controller.dart';
import '../../shared/social_models.dart';
import '../../shared/social_strings.dart';
import '../../shared/widgets/safety_guidelines_sheet.dart';
import '../profile/profile_sections.dart';
import '../social_strings_a.dart';
import '../widgets/social_chips_a.dart';
import '../widgets/social_section_card.dart';
import 'pages/about_screen.dart';
import 'pages/settings_pages.dart';
import 'settings_controller.dart';
import 'settings_parts.dart';
import 'settings_strings.dart';

/// P8 / P8b: the Seeker's Settings (owners keep these rows in [ProfileScreen]). Plus card on top, Plus perks, Account,
/// Privacy, Notifications, Support, About, Logout and Delete account.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  static const Key plusKey = ProfilePlusCard.cardKey;
  static const Key travelModeKey = ValueKey('settings_travel_mode');
  static const Key badgeKey = ValueKey('settings_plus_badge');
  static const Key contactKey = ValueKey('settings_contact_visible');
  static const Key visibilityKey = ValueKey('settings_profile_visibility');
  static const Key policyKey = ValueKey('settings_policy');
  static const Key blockedKey = ValueKey('settings_blocked');
  static const Key safetyKey = ValueKey('settings_safety_tips');
  static const Key notificationsKey = ValueKey('settings_notifications');
  static const Key supportKey = ValueKey('settings_support');
  static const Key feedbackKey = ValueKey('settings_feedback');
  static const Key aboutKey = ValueKey('settings_about');
  static const Key logoutKey = ValueKey('settings_logout');
  static const Key deleteKey = ValueKey('settings_delete');
  static const Key verifiedPillKey = ValueKey('settings_phone_verified');
  static const Key profileLoadingKey = ValueKey('settings_profile_loading');
  static const Key profileErrorKey = ValueKey('settings_profile_error');

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final String _tag = 'settings-${identityHashCode(this)}';
  late final SocialSettingsController c = Get.put(SocialSettingsController(), tag: _tag);
  final _auth = Get.find<AuthController>();
  final _blocked = RxnInt();
  Worker? _blocksWorker;
  int _blocksGen = 0;

  @override
  void initState() {
    super.initState();
    _loadBlocked();
    _blocksWorker = ever(BuddyLive.blocks, (_) => _loadBlocked());
    SeekerPlanKeys.plans?.refreshPlan();
    SocialMeController.maybe?.refreshQuiet();
  }

  @override
  void dispose() {
    _blocksWorker?.dispose();
    Get.delete<SocialSettingsController>(tag: _tag);
    super.dispose();
  }

  static Widget get _chevron => Icon(Icons.chevron_right_rounded, size: DS.s(22), color: DesignColors.textDisabled);

  Future<void> _set(String key, Object value) async {
    final error = await c.updatePrivacy(key, value);
    if (error != null) {
      AppToast.error(error);
    } else {
      AppToast.success(SettingsStrings.saved);
    }
  }

  Future<void> _pick({required String title, required String current, required List<(String, String, String?)> options, required String key, Object Function(String v)? map}) async {
    final picked = await Sheet3D.show<String>(context, builder: (_) => ValueSheet(title: title, current: current, options: options));
    if (picked != null && picked != current) await _set(key, map == null ? picked : map(picked));
  }

  Future<void> _pickVisibility(bool isPrivate) => _pick(
        title: SettingsStrings.profileVisibility,
        current: isPrivate ? SettingsStrings.friendsOnly : SettingsStrings.everyone,
        options: const [
          (SettingsStrings.everyone, SettingsStrings.everyone, SettingsStrings.everyoneProfileLine),
          (SettingsStrings.friendsOnly, SettingsStrings.friendsOnly, SettingsStrings.friendsProfileLine),
        ],
        key: 'isPrivate',
        map: (v) => v == SettingsStrings.friendsOnly,
      );

  Future<void> _pickPolicy(String current) => _pick(
        title: SettingsStrings.whoCanMessage,
        current: MessagePolicies.of(current),
        options: const [
          (MessagePolicies.everyone, SettingsStrings.everyone, SettingsStrings.everyoneMessageLine),
          (MessagePolicies.friends, SettingsStrings.friendsOnly, null),
        ],
        key: 'messagePolicy',
      );

  Future<void> _badge(bool show) async {
    final error = await c.setPlusBadge(show);
    if (error != null) AppToast.error(error);
  }

  Future<void> _loadBlocked() async {
    final gen = ++_blocksGen;
    final r = await const BuddiesApi().blocks();
    if (!mounted || gen != _blocksGen || r is! BuddyOk<BlockedList>) return;
    _blocked.value = r.value.count;
  }

  static String? _blockedLine(int? n) => n == null ? null : (n > 0 ? SettingsStrings.blocked(n) : SettingsStrings.blockedNone);

  Widget _blockedRow(int? n) => IconRow3D(
        key: SettingsScreen.blockedKey,
        art: ListingArt.shield,
        title: SettingsStrings.blockedPeople,
        subtitle: _blockedLine(n),
        divider: true,
        trailing: _chevron,
        onTap: () => Get.toNamed(AppRoutes.buddiesBlocked),
      );

  Widget _plusCard(SocialMe? me) {
    final isPlus = me?.plus.isPlus ?? false;
    final entry = PlusEntry.now(limits: me?.itemLimits);
    if (entry != null && PlusEntry.held(entry)) {
      return ProfilePlusCard(
        title: SettingsStrings.plusName,
        line: entry == PlusAction.resumeInPlay ? ItemLimitStrings.stripPaused : ItemLimitStrings.stripOnHold,
        action: PlusEntry.shortLabel(entry),
        margin: DS.gapInsets(l: 20, t: 34, r: 20),
        onTap: () => PlusEntry.open(entry),
      );
    }
    if (isPlus) {
      final plan = SeekerPlanKeys.seekerPlan();
      final status = plan == null ? null : const SeekerPlanCopy().profileLine(plan);
      return ProfilePlusCard(
        title: SettingsStrings.plusName,
        line: status == null ? SettingsStrings.plusActive : '${SettingsStrings.plusActive} · $status',
        action: SettingsStrings.manage,
        margin: DS.gapInsets(l: 20, t: 34, r: 20),
        onTap: () => Get.toNamed(AppRoutes.plansBilling),
      );
    }
    if (entry == null) return const SizedBox.shrink();
    final l = me?.itemLimits;
    final known = l != null && !l.isUnknown;
    return ProfilePlusCard(
      title: SettingsStrings.plusName,
      line: SettingsStrings.plusFreeLine(known ? l.plans.paidLimit : null, known ? l.events.paidLimit : null),
      action: SettingsStrings.getPlus,
      margin: DS.gapInsets(l: 20, t: 34, r: 20),
      onTap: () => PlusEntry.open(entry),
    );
  }

  Widget _perks(SocialMe? me) {
    final isPlus = me?.plus.isPlus ?? false;
    final travel = me?.itemLimits.travelMode ?? isPlus;
    final badgeOnSale = isPlus || me?.itemLimits.planState != PlanCardState.paymentOff;
    return LabeledRowsSection(label: SettingsStrings.perksLabel, children: [
      IconRow3D(
        key: SettingsScreen.travelModeKey,
        art: ListingArt.airplane,
        title: SettingsStrings.travelMode,
        subtitleChild: RowSubLine(text: SettingsStrings.travelModeLine, plusTag: !travel),
        trailing: _chevron,
        onTap: travel ? () => OutingNav.openFeed(kind: OutingKind.event) : () => PlusGate.show(context, PlusFeatures.travelMode),
      ),
      if (badgeOnSale)
        IconRow3D(
          key: SettingsScreen.badgeKey,
          art: ListingArt.crown,
          title: SettingsStrings.plusBadge,
          subtitleChild: RowSubLine(text: SettingsStrings.plusBadgeLine, plusTag: !isPlus),
          divider: true,
          onTap: isPlus ? null : () => PlusGate.show(context, PlusFeatures.plusBadge),
          trailing: isPlus
              ? Obx(() => Switch3D(
                    tone: ListingTone.indigo,
                    value: SocialMeController.maybe?.plus.showBadge ?? false,
                    semanticsLabel: SettingsStrings.plusBadge,
                    onChanged: c.busy.contains(SocialSettingsController.badgeKey) ? null : _badge,
                  ))
              : Switch3D(
                  tone: ListingTone.indigo,
                  value: false,
                  semanticsLabel: SettingsStrings.plusBadge,
                  onChanged: (_) => PlusGate.show(context, PlusFeatures.plusBadge),
                ),
        ),
    ]);
  }

  Widget _phoneRow() => Obx(() {
        final verified = _auth.profilePhoneVerified.value;
        final locked = _auth.profilePhoneChangeLocked.value;
        return IconRow3D(
          art: ListingArt.mobilePhone,
          title: '+91 ${SocialFormats.maskPhone(_auth.profilePhone.value)}',
          subtitle: verified ? SettingsStrings.phone : SocialStringsA.notVerified,
          subtitleChild: verified
              ? Wrap(spacing: DS.gh(6), crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text(SettingsStrings.phone, style: Ink3D.text(13, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
                  const TagChip(key: SettingsScreen.verifiedPillKey, text: SocialStringsA.verified, kind: TagKind.place, small: true),
                ])
              : null,
          trailing: locked
              ? null
              : Tap3D(
                  onTap: ProfileActions.changePhone,
                  label: SettingsStrings.change,
                  exclude: true,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: DS.s(KitMetrics.touch)),
                    child: Center(
                      widthFactor: 1,
                      child: Container(
                        padding: DS.sym(h: 10, v: 3),
                        decoration: BoxDecoration(color: BuddyLook.pillOff, borderRadius: DS.circular(12)),
                        child: Text(SettingsStrings.change, style: Ink3D.text(12.5, FontWeight.w700, ListingTone.indigo.g2, letterSpacing: 0)),
                      ),
                    ),
                  ),
                ),
        );
      });

  Widget _contactRow() => Obx(() {
        final on = _auth.user.value?.isContactVisible ?? true;
        return IconRow3D(
          key: SettingsScreen.contactKey,
          art: ListingArt.speechBalloon,
          title: SettingsStrings.contactVisible,
          divider: true,
          trailing: Switch3D(
            tone: ListingTone.indigo,
            value: on,
            semanticsLabel: SettingsStrings.contactVisible,
            onChanged: _auth.isLoading.value ? null : (v) => ProfileActions.confirmContactVisibility(context, v, seeker: true),
          ),
        );
      });

  Widget _profileState() {
    final me = SocialMeController.maybe;
    if (me != null && me.failed.value && !me.loading.value) {
      return Padding(
        key: SettingsScreen.profileErrorKey,
        padding: DS.gapInsets(t: 8, b: 8),
        child: StateCard.error(title: SocialStrings.failed, actionLabel: SocialStrings.retry, onAction: me.load),
      );
    }
    return Padding(
      key: SettingsScreen.profileLoadingKey,
      padding: DS.gapInsets(l: 16, t: 12, r: 16, b: 4),
      child: Column(children: [for (var i = 0; i < 2; i++) ...[if (i > 0) Gap.v(12), SkeletonBox(height: DS.s(44), borderRadius: DS.circular(14))]]),
    );
  }

  List<Widget> _privacy(MyProfile? p) => [
        if (p != null) ...[
          Obx(() {
            final isPrivate = c.valueOf<bool>('isPrivate', p.isPrivate);
            return IconRow3D(
              key: SettingsScreen.visibilityKey,
              art: ListingArt.locked,
              title: SettingsStrings.profileVisibility,
              subtitle: isPrivate ? SettingsStrings.friendsOnly : SettingsStrings.everyone,
              trailing: _chevron,
              onTap: c.busy.contains('isPrivate') ? null : () => _pickVisibility(isPrivate),
            );
          }),
          Obx(() {
            final policy = MessagePolicies.of(c.valueOf<String>('messagePolicy', p.messagePolicy));
            return IconRow3D(
              key: SettingsScreen.policyKey,
              art: ListingArt.speechBalloon,
              title: SettingsStrings.whoCanMessage,
              subtitle: policy == MessagePolicies.friends ? SettingsStrings.friendsOnly : SettingsStrings.everyone,
              divider: true,
              trailing: _chevron,
              onTap: c.busy.contains('messagePolicy') ? null : () => _pickPolicy(policy),
            );
          }),
        ] else
          _profileState(),
        Obx(() => _blockedRow(_blocked.value)),
        IconRow3D(
          key: SettingsScreen.safetyKey,
          art: ListingArt.bulb,
          title: SettingsStrings.safetyTips,
          divider: true,
          trailing: _chevron,
          onTap: () => SafetyGuidelinesSheet.showReadOnly(context),
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final version = AboutScreen.versionName();
    return BuddyPage(
      title: SettingsStrings.title,
      body: Obx(() {
        final me = SocialMeController.maybe?.me.value;
        final p = me?.profile;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _plusCard(me),
            _perks(me),
            LabeledRowsSection(label: SettingsStrings.accountLabel, children: [_phoneRow(), _contactRow()]),
            LabeledRowsSection(label: SettingsStrings.privacyLabel, children: _privacy(p)),
            LabeledRowsSection(label: SettingsStrings.notificationsLabel, children: [
              IconRow3D(
                key: SettingsScreen.notificationsKey,
                art: ListingArt.bell,
                title: SettingsStrings.notifications,
                subtitle: SettingsStrings.notificationsLine,
                trailing: _chevron,
                onTap: () => Get.toNamed(AppRoutes.notificationSettings),
              ),
            ]),
            LabeledRowsSection(label: SettingsStrings.supportLabel, children: [
              IconRow3D(key: SettingsScreen.supportKey, art: ListingArt.speechBalloon, title: SettingsStrings.contactSupport, trailing: _chevron, onTap: SettingsPages.openHelp),
              IconRow3D(
                key: SettingsScreen.feedbackKey,
                art: ListingArt.memo,
                title: SettingsStrings.sendFeedback,
                subtitle: SettingsStrings.sendFeedbackLine,
                divider: true,
                trailing: _chevron,
                onTap: SettingsPages.openFeedback,
              ),
              IconRow3D(art: ListingArt.star, title: SettingsStrings.rateApp, divider: true, trailing: _chevron, onTap: ProfileActions.rateApp),
              IconRow3D(art: ListingArt.airplane, title: SettingsStrings.shareApp, divider: true, trailing: _chevron, onTap: ProfileActions.shareApp),
            ]),
            LabeledRowsSection(label: SettingsStrings.aboutLabel, children: [
              IconRow3D(art: ListingArt.clipboard, title: SettingsStrings.privacyPolicy, trailing: _chevron, onTap: ProfileActions.openPrivacy),
              IconRow3D(art: ListingArt.clipboard, title: SettingsStrings.terms, divider: true, trailing: _chevron, onTap: ProfileActions.openTerms),
              IconRow3D(
                key: SettingsScreen.aboutKey,
                art: ListingArt.gear,
                title: SettingsStrings.about,
                subtitle: version == null ? null : SettingsStrings.version(version),
                divider: true,
                trailing: _chevron,
                onTap: SettingsPages.openAbout,
              ),
            ]),
            Padding(
              padding: DS.gapInsets(l: 20, t: 24, r: 20),
              child: GradientPillButton(
                key: SettingsScreen.logoutKey,
                tone: ListingTone.coral,
                danger: true,
                height: 60,
                label: SettingsStrings.logout,
                onTap: () => ProfileActions.confirmLogout(context),
              ),
            ),
            Padding(
              padding: DS.gapInsets(t: 12, b: 16),
              child: Center(
                child: TextLink(
                  key: SettingsScreen.deleteKey,
                  label: SettingsStrings.deleteAccount,
                  onTap: _auth.isLoading.value ? null : () => ProfileActions.confirmDeleteAccount(context),
                ),
              ),
            ),
          ],
        );
      }),
    );
  }
}

/// P8v / P10: one value sheet (radio rows with an optional line, Save), the layout of the old policy sheet.
class ValueSheet extends StatefulWidget {
  const ValueSheet({super.key, required this.title, required this.current, required this.options});

  final String title;
  final String current;
  final List<(String value, String label, String? line)> options;

  static Key optionKey(String v) => ValueKey('value_sheet_$v');
  static const Key saveKey = ValueKey('value_sheet_save');

  @override
  State<ValueSheet> createState() => _ValueSheetState();
}

class _ValueSheetState extends State<ValueSheet> {
  late String _value = widget.current;

  @override
  Widget build(BuildContext context) {
    final tone = ListingTone.indigo;
    return Sheet3D(
      tone: tone,
      title: widget.title,
      centerTitle: false,
      footer: GradientPillButton(key: ValueSheet.saveKey, tone: tone, label: SettingsStrings.save, onTap: () => Navigator.of(context).pop(_value)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (value, label, line) in widget.options)
            Padding(
              padding: DS.gapInsets(b: 10),
              child: Tap3D(
                tapKey: ValueSheet.optionKey(value),
                onTap: () => setState(() => _value = value),
                label: line == null ? label : '$label. $line',
                selected: _value == value,
                exclude: true,
                child: Container(
                  padding: DS.sym(h: 14, v: 12),
                  decoration: BoxDecoration(color: DesignColors.scaffold, borderRadius: DS.circular(16)),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(label, style: Ink3D.text(15, FontWeight.w600, Ink3D.title, letterSpacing: 0)),
                            if (line != null) Text(line, style: Ink3D.text(12.5, FontWeight.w400, Ink3D.grey, height: 1.4, letterSpacing: 0)),
                          ],
                        ),
                      ),
                      Gap.h(12),
                      Icon(_value == value ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                          size: DS.s(24), color: _value == value ? tone.g2 : BuddyLook.checkOff),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
