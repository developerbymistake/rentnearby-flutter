import 'package:flutter/material.dart';

import '../../design/design.dart';
import '../buddy/shared/buddy_format.dart';
import '../outings/data/outing_errors.dart';
import '../outings/data/outing_repository.dart';
import '../outings/models/outing_models.dart';
import '../outings/outing_strings.dart';
import '../social/shared/social_me_controller.dart';
import 'item_limit_actions.dart';
import 'item_limit_models.dart';
import 'item_limit_strings.dart';
import 'plan_limit_look.dart';

/// "Dec 20 – Dec 22", "Within 2 months" or the event day: the one date line of locked rows and cards.
abstract final class ItemWhen {
  static String line(OutingWhen w) => switch (w) {
        OutingExact(:final start, :final end) => BuddyFormat.dateRange(start, end),
        OutingRough(:final months) => OutingStrings.withinMonths(months),
        OutingAt(:final eventAt) => BuddyFormat.dayMonth(eventAt.isUtc ? eventAt.toLocal() : eventAt),
      };

  static String ofMap(Map<String, dynamic> raw) => raw.isEmpty ? '' : line(OutingWhen.fromJson(raw));
}

/// The list of locked plans and events (L7), each with Delete; at the bottom Subscribe to unlock all.
abstract final class LockedItemsSheet {
  static ItemLimitActions actions = const DefaultItemLimitActions();

  static Future<OutingResult<LockedItems>> Function() load = () => OutingRepository.instance.locked(force: true);

  /// [kind] null lists both kinds; the Plans or Events page passes its own kind.
  static Future<void> show(BuildContext context, {ItemKind? kind}) =>
      Sheet3D.show<void>(context, builder: (c) => LockedItemsSheetBody(kind: kind));
}

class LockedItemsSheetBody extends StatefulWidget {
  const LockedItemsSheetBody({super.key, this.kind});

  final ItemKind? kind;

  @override
  State<LockedItemsSheetBody> createState() => _LockedItemsSheetBodyState();
}

class _LockedItemsSheetBodyState extends State<LockedItemsSheetBody> {
  OutingResult<LockedItems>? _result;
  String? _busy;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_result != null) setState(() => _result = null);
    final r = await LockedItemsSheet.load();
    if (mounted) setState(() => _result = r);
  }

  bool _shown(LockedItem i) => widget.kind == null || i.kind == widget.kind;

  Future<void> _delete(LockedItem item) async {
    if (_busy != null) return;
    setState(() => _busy = item.tripId);
    final done = await LockedItemsSheet.actions.deleteItem(context, item.tripId, item.kind);
    if (!mounted) return;
    setState(() => _busy = null);
    if (!done) return;
    final r = _result;
    if (r is OutingOk<LockedItems>) {
      final left = [for (final i in r.value.items) if (i.tripId != item.tripId) i];
      if (!left.any(_shown)) {
        Navigator.of(context).pop();
        return;
      }
      setState(() => _result = OutingOk(LockedItems(items: left, freePlans: r.value.freePlans, freeEvents: r.value.freeEvents)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;
    final canUpgrade = SocialMeController.maybe?.itemLimits.canUpgrade ?? true;
    final items = r is OutingOk<LockedItems> ? [for (final i in r.value.items) if (_shown(i)) i] : const <LockedItem>[];
    final anyPlanLock = items.any((i) => i.lockReason != ItemLockReason.overLimit);
    return Sheet3D(
      tone: PlanLimitLook.action,
      title: ItemLimitStrings.lockedSheetTitle,
      centerTitle: false,
      largeTitle: true,
      grip: true,
      size: SheetSize.list,
      footer: canUpgrade && anyPlanLock
          ? GradientPillButton(
              key: const ValueKey('locked_sheet_subscribe'),
              tone: PlanLimitLook.action,
              label: ItemLimitStrings.subscribeUnlockAll,
              onTap: () {
                Navigator.of(context).pop();
                LockedItemsSheet.actions.openPlans();
              },
            )
          : null,
      child: switch (r) {
        null => Column(mainAxisSize: MainAxisSize.min, children: [for (var i = 0; i < 3; i++) Padding(padding: DS.insets(b: 10), child: SkeletonBox(height: DS.s(66), radius: DS.radius(18)))]),
        OutingErr<LockedItems>() => _message(ItemLimitStrings.lockedLoadFailed, retry: true),
        OutingOk<LockedItems>() when items.isEmpty => _message(ItemLimitStrings.nothingLocked),
        OutingOk<LockedItems>() => Column(
            key: const ValueKey('locked_sheet_rows'),
            mainAxisSize: MainAxisSize.min,
            children: [for (final i in items) _row(i)],
          ),
      },
    );
  }

  Widget _message(String text, {bool retry = false}) => Padding(
        padding: DS.insets(t: 8, b: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(text, textAlign: TextAlign.center, style: Ink3D.text(14, FontWeight.w400, PlanLimitLook.copy, height: 1.5, letterSpacing: 0)),
            if (retry) ...[
              Gap.v(10),
              GradientPillButton(tone: PlanLimitLook.action, label: ItemLimitStrings.retry, expand: false, onTap: _load),
            ],
          ],
        ),
      );

  Widget _row(LockedItem i) {
    final sub = i.lockReason == ItemLockReason.overLimit ? ItemLimitStrings.deleteToUnlock(i.kind) : ItemLimitStrings.rowLine(i.kind, ItemWhen.ofMap(i.when));
    final busy = _busy == i.tripId;
    return Container(
      key: ValueKey('locked_row_${i.tripId}'),
      margin: DS.insets(b: 10),
      padding: DS.insets(l: 14, t: 12, r: 14, b: 12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: DS.circular(20), boxShadow: PlanLimitLook.softCard),
      child: Row(
        children: [
          Container(
            width: DS.s(42),
            height: DS.s(42),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: PlanLimitLook.iconTile, borderRadius: DS.circular(12)),
            child: ExcludeSemantics(child: Icon(Icons.lock_rounded, size: DS.s(19), color: PlanLimitLook.greyInk)),
          ),
          Gap.h(12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(i.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(15, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
                Text(sub, style: Ink3D.text(12.5, FontWeight.w400, PlanLimitLook.muted, letterSpacing: 0)),
              ],
            ),
          ),
          Gap.h(8),
          Tap3D(
            key: ValueKey('locked_row_delete_${i.tripId}'),
            onTap: _busy == null ? () => _delete(i) : null,
            label: '${ItemLimitStrings.delete} ${i.title}',
            exclude: true,
            child: Container(
              constraints: BoxConstraints(minHeight: DS.s(50), minWidth: DS.s(64)),
              padding: DS.sym(h: 12, v: 6),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: PlanLimitLook.redFill, borderRadius: DS.circular(25), border: Border.all(color: PlanLimitLook.deleteRing, width: DS.s(1.5))),
              child: busy
                  ? SizedBox(width: DS.s(16), height: DS.s(16), child: CircularProgressIndicator(strokeWidth: DS.s(2), color: PlanLimitLook.deleteInk))
                  : Text(ItemLimitStrings.delete, style: Ink3D.text(12.5, FontWeight.w700, PlanLimitLook.deleteInk, letterSpacing: 0)),
            ),
          ),
        ],
      ),
    );
  }
}
