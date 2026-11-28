import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../social/c/plus/seeker_plan_keys.dart';
import '../../social/c/social_strings_c.dart';
import '../../social/b/widgets/social_widgets_b.dart';
import '../../social/shared/social_me_controller.dart';
import '../../social/shared/social_nav.dart';
import '../../trip/utils/trip_clock.dart';
import '../shared/buddy_look.dart';
import '../shared/widgets/buddy_badge.dart';
import '../shared/widgets/buddy_sheet.dart';
import '../shared/widgets/small_pill.dart';
import 'trip_limit_actions.dart';
import 'trip_limit_models.dart';
import 'trip_limit_strings.dart';

abstract final class TripLimitSheet {
  static Future<bool> show(
    BuildContext context,
    TripSlots slots, {
    required TripLimitReason reason,
    TripLimitActions actions = const DefaultTripLimitActions(),
  }) async {
    final freed = await BuddySheet.show<bool>(
      context,
      art: BuddyArt.luggage,
      title: TripLimitStrings.title,
      subtitle: TripLimitStrings.body(reason, slots.limit),
      builder: (c) => _Body(slots: slots, reason: reason, actions: actions),
    );
    return freed == true;
  }
}

class _Body extends StatefulWidget {
  const _Body({required this.slots, required this.reason, required this.actions});

  final TripSlots slots;
  final TripLimitReason reason;
  final TripLimitActions actions;

  @override
  State<_Body> createState() => _BodyState();
}

class _BodyState extends State<_Body> {
  late TripSlots _slots = widget.slots;
  String? _busyId;

  Future<void> _act(TripSlotTrip trip) async {
    if (_busyId != null) return;
    setState(() => _busyId = trip.id);
    var done = false;
    try {
      done = trip.isOwner ? await widget.actions.deleteOwned(context, trip) : await widget.actions.leave(context, trip);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
    if (!done || !mounted) return;
    final next = _slots.without(trip.id);
    if (!next.isFull) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() => _slots = next);
  }

  Widget _row(TripSlotTrip t, {required bool first}) {
    final today = TripClock.today();
    final line = t.isOwner ? TripLimitStrings.ownLine(t.startDate, t.endDate) : TripLimitStrings.viewerLine(t.ownerName, t.startDate, t.endDate);
    return Column(
      key: ValueKey('trip_limit_row_${t.id}'),
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!first) Divider(height: DS.s(1), thickness: DS.s(1), color: BuddyLook.hairline),
        Padding(
          padding: DS.sym(v: 10),
          child: Row(
            children: [
              TripCoverArt(cityKey: t.cityKey, seed: SocialLookB.seedOf(t.cityKey, t.id), size: 48),
              Gap.h(12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(14, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
                    Text(line, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(12, FontWeight.w500, BuddyLook.subText, letterSpacing: 0)),
                    if (t.endedBy(today))
                      Padding(padding: DS.insets(t: 4), child: const BuddyBadge(TripLimitStrings.ended)),
                  ],
                ),
              ),
              Gap.h(8),
              SmallPill(
                key: ValueKey('trip_limit_action_${t.id}'),
                label: t.isOwner ? TripLimitStrings.delete : TripLimitStrings.leave,
                kind: t.isOwner ? SmallPillKind.dangerOutline : SmallPillKind.white,
                busy: _busyId == t.id,
                onTap: _busyId == null ? () => _act(t) : null,
              ),
            ],
          ),
        ),
      ],
    );
  }

  int get _plusTrips {
    if (SocialMeController.maybe?.limits.canUpgrade != true) return 0;
    return SeekerPlanKeys.plusPlan(SeekerPlanKeys.plans?.catalog.value)?.feature(SeekerPlanKeys.activeTrips) ?? 0;
  }

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < _slots.trips.length; i++) _row(_slots.trips[i], first: i == 0),
          if (_plusTrips > _slots.limit) Padding(padding: DS.insets(t: 12), child: _PlusButton(text: SocialStringsC.tripLimitPlus(_plusTrips))),
          if (widget.reason == TripLimitReason.invite)
            Padding(
              padding: DS.insets(t: 10),
              child: Text(
                TripLimitStrings.inviteWaits,
                textAlign: TextAlign.center,
                style: Ink3D.text(12, FontWeight.w500, BuddyLook.subText, letterSpacing: 0),
              ),
            ),
        ],
      );
}

class _PlusButton extends StatelessWidget {
  const _PlusButton({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final tone = BuddyLook.indigo;
    return Tap3D(
      key: const ValueKey('trip_limit_plus'),
      onTap: () => SocialNav.openPlus(from: 'trip_limit'),
      label: text,
      exclude: true,
      child: Container(
        constraints: BoxConstraints(minHeight: DS.s(48)),
        padding: DS.sym(h: 16, v: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: tone.gradient,
          borderRadius: DS.circular(24),
          boxShadow: [BoxShadow(color: tone.shadow.withValues(alpha: Alpha.v40), offset: DS.shadowOffset(const Offset(1.1, 4)), blurRadius: DS.shadowBlur(8))],
        ),
        child: Text(text, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: Ink3D.text(13.5, FontWeight.w700, DesignColors.onPrimary, letterSpacing: 0)),
      ),
    );
  }
}
