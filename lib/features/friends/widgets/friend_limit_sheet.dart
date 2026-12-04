import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../design/design.dart';
import '../../outings/outing_route_names.dart';
import '../../plan_limits/plus_gate.dart';
import '../../plan_limits/seeker_plan_keys.dart';
import '../../social/shared/social_me_controller.dart';
import '../friends_strings.dart';
import '../models/friend_models.dart';
import 'countdown_text.dart';

enum FriendLimitVariant { dailyFree, dailyPlus, waiting }

/// P7: the friend request limit sheet; three variants (Free at the daily cap, Plus at the cap, waiting cap).
class FriendLimitSheet extends StatelessWidget {
  const FriendLimitSheet({super.key, required this.variant, required this.data, this.now});

  final FriendLimitVariant variant;
  final FriendLimitData data;
  final DateTime Function()? now;

  static const Key sheetKey = ValueKey('friend_limit_sheet');
  static const Key plusKey = ValueKey('friend_limit_plus');
  static const Key closeKey = ValueKey('friend_limit_close');
  static const Key sentKey = ValueKey('friend_limit_sent');
  static const Key countdownKey = ValueKey('friend_limit_countdown');

  static FriendLimitVariant dailyVariantOf(FriendLimitData d) => PlusEntry.now(canUpgrade: d.canUpgrade) != null ? FriendLimitVariant.dailyFree : FriendLimitVariant.dailyPlus;

  static Future<void> showDaily(BuildContext context, FriendLimitData data) =>
      Sheet3D.show<void>(context, builder: (_) => FriendLimitSheet(variant: dailyVariantOf(data), data: data));

  static Future<void> showWaiting(BuildContext context, FriendLimitData data) =>
      Sheet3D.show<void>(context, builder: (_) => FriendLimitSheet(variant: FriendLimitVariant.waiting, data: data));

  static final ListingTone _tone = ListingTone.indigo;

  Duration get _skew => data.serverNow == null ? Duration.zero : data.serverNow!.difference((now ?? DateTime.now)().toUtc());

  Widget _line(String text) => Text(text, textAlign: TextAlign.center, style: Ink3D.text(14, FontWeight.w400, Ink3D.sub, height: 1.5, letterSpacing: 0));

  Widget _nextLine() {
    final at = data.availableAt;
    if (at == null) return const SizedBox.shrink();
    final style = Ink3D.text(14, FontWeight.w400, Ink3D.sub, height: 1.5, letterSpacing: 0);
    return Wrap(
      alignment: WrapAlignment.center,
      children: [
        Text(FriendsStrings.nextIn, style: style),
        CountdownText(
          key: countdownKey,
          at: at,
          skew: _skew,
          now: now,
          format: (left) => '${FriendsStrings.countdown(left)}.',
          style: Ink3D.text(14, FontWeight.w700, Ink3D.title, height: 1.5, letterSpacing: 0),
        ),
      ],
    );
  }

  Widget _row(String text) => Padding(
        padding: DS.gapInsets(t: 6, b: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.check_rounded, size: DS.s(18), color: ListingTone.indigo.g2),
            Gap.h(10),
            Expanded(child: Text(text, style: Ink3D.text(14, FontWeight.w400, Ink3D.body, height: 1.4, letterSpacing: 0))),
          ],
        ),
      );

  List<Widget> _perks() {
    final limits = SocialMeController.maybe?.itemLimits;
    final plans = limits?.plans.paidLimit ?? 0;
    final events = limits?.events.paidLimit ?? 0;
    final paidRequests = SeekerPlanKeys.paid(SeekerPlanKeys.friendRequests);
    return [
      _row(paidRequests != null && paidRequests > data.max ? FriendsStrings.rowRequestsPaid(paidRequests, data.max) : FriendsStrings.rowRequests(data.max)),
      if (plans > 0 && events > 0) _row(FriendsStrings.rowPlans(plans, events)),
      _row(FriendsStrings.rowViews),
    ];
  }

  void _close(BuildContext context) => Navigator.of(context).maybePop();

  @override
  Widget build(BuildContext context) {
    final waiting = variant == FriendLimitVariant.waiting;
    final entry = variant == FriendLimitVariant.dailyFree ? PlusEntry.now(canUpgrade: data.canUpgrade) : null;
    final free = entry != null;
    final sell = entry == PlusAction.getPlus;
    final buttons = <Widget>[
      if (entry != null)
        GradientPillButton(
          key: plusKey,
          tone: _tone,
          label: sell ? FriendsStrings.getPlus : PlusView.label(entry),
          onTap: () {
            _close(context);
            PlusEntry.open(entry);
          },
        )
      else if (waiting)
        GradientPillButton(
          key: sentKey,
          tone: _tone,
          label: FriendsStrings.sentRequests,
          onTap: () {
            _close(context);
            Get.toNamed(OutingRouteNames.friendRequests, arguments: {OutingRouteArgs.tab: FriendRequestBox.sent.wire});
          },
        )
      else
        GradientPillButton(key: closeKey, tone: _tone, label: FriendsStrings.ok, onTap: () => _close(context)),
      if (free || waiting)
        Padding(
          padding: DS.gapInsets(t: 6),
          child: Center(
            child: TextLink(key: free ? closeKey : null, label: free ? FriendsStrings.notNow : FriendsStrings.ok, onTap: () => _close(context)),
          ),
        ),
    ];
    return Semantics(
      liveRegion: true,
      child: Sheet3D(
        key: sheetKey,
        tone: _tone,
        art: ListingArt.alarmClock,
        title: waiting ? FriendsStrings.waitingTitle : FriendsStrings.limitTitle,
        footer: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: buttons),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (waiting)
              _line(FriendsStrings.waitingBody(data.waiting))
            else ...[
              _line(FriendsStrings.limitBody(data.max)),
              _nextLine(),
              if (sell) ...[
                _line(FriendsStrings.trySooner),
                Gap.v(10),
                ..._perks(),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
