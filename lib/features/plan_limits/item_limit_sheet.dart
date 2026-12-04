import 'package:flutter/material.dart';

import '../../design/design.dart';
import '../../models/store_product.dart';
import '../owner_core/plan/plan_card_state.dart';
import 'item_limit_actions.dart';
import 'item_limit_models.dart';
import 'item_limit_strings.dart';
import 'plan_limit_look.dart';
import 'seeker_plan_keys.dart';

enum LimitAction { getPlus, subscribeAgain, manageMyPlans, close, ok, notNow, resubscribe, fixPayment, resumeInPlay, priceUnavailable }

enum LimitVariant { a, b, c, d, e, f, g, h, i, j }

/// The billing facts the sheet needs beyond [LimitData] (all from `/plans/me` and the Play store, never guessed).
class LimitFacts {
  const LimitFacts({this.pending = false, this.paused = false, this.resumesAt, this.endsAt, this.priceMissing = false});

  final bool pending;
  final bool paused;
  final DateTime? resumesAt;
  final DateTime? endsAt;
  final bool priceMissing;

  static LimitFacts read() {
    final plans = SeekerPlanKeys.plans;
    if (plans == null) return const LimitFacts();
    final me = SeekerPlanKeys.seekerPlan();
    final p = me?.play;
    final active = plans.activePurchase.value;
    final plus = SeekerPlanKeys.plusPlan(plans.catalog.value);
    final storeReady = plans.storeState.value == StoreState.ready || plans.storeState.value == StoreState.unavailable;
    return LimitFacts(
      pending: (active != null && active.isOpen) || me?.openPurchaseId != null || p?.state == 'SUBSCRIPTION_STATE_PENDING',
      paused: p?.paused ?? false,
      resumesAt: p?.pausedAutoResumeAt,
      endsAt: p?.expiryAt ?? me?.endsAt,
      priceMissing: plans.isPlay && storeReady && plus != null && plans.storePriceFor(plus, 1) == null,
    );
  }
}

/// One limit sheet: title, body, art and the two actions of a variant (arch/04 7.2, frames S8, S9, L1, L1b, L2).
class LimitView {
  const LimitView({required this.variant, required this.art, required this.title, required this.body, this.primary, this.secondary});

  final LimitVariant variant;
  final String art;
  final String title;
  final String body;

  /// Null only while a purchase is pending (frame L2: no button, the sheet closes by its close or a drag).
  final LimitAction? primary;
  final LimitAction? secondary;

  static LimitView of(LimitData d, LimitFacts f) {
    final k = d.kind;
    final art = k == ItemKind.event ? ListingArt.loudspeaker : ListingArt.luggage;
    final have = ItemLimitStrings.youHave(d.used, k);
    final ends = d.endsAt ?? f.endsAt;
    final date = ends == null ? null : ItemLimitStrings.date(ends);
    if (f.pending) {
      return LimitView(variant: LimitVariant.h, art: ListingArt.alarmClock, title: ItemLimitStrings.pendingTitle, body: ItemLimitStrings.pendingBody);
    }
    switch (d.planState) {
      case PlanCardState.grace:
        return LimitView(
            variant: LimitVariant.d, art: art, title: ItemLimitStrings.paymentIssue, body: ItemLimitStrings.graceBody(k, d.paidLimit > 0 ? d.paidLimit : d.limit), primary: LimitAction.fixPayment, secondary: LimitAction.notNow);
      case PlanCardState.onHold:
        return f.paused
            ? LimitView(
                variant: LimitVariant.f,
                art: ListingArt.alarmClock,
                title: ItemLimitStrings.pausedTitle,
                body: ItemLimitStrings.pausedBody(k, f.resumesAt == null ? null : ItemLimitStrings.date(f.resumesAt!), d.freeLimit > 0 ? d.freeLimit : d.limit),
                primary: LimitAction.resumeInPlay,
                secondary: LimitAction.manageMyPlans)
            : LimitView(
                variant: LimitVariant.e,
                art: ListingArt.alarmClock,
                title: ItemLimitStrings.onHoldTitle,
                body: ItemLimitStrings.onHoldBody(k, d.freeLimit > 0 ? d.freeLimit : d.limit),
                primary: LimitAction.fixPayment,
                secondary: LimitAction.manageMyPlans);
      case PlanCardState.cancelled:
        return LimitView(
            variant: LimitVariant.c,
            art: art,
            title: have,
            body: date == null ? ItemLimitStrings.plusAtCap(k) : ItemLimitStrings.cancelledAtCap(k, date, d.freeLimit),
            primary: LimitAction.resubscribe,
            secondary: LimitAction.manageMyPlans);
      case PlanCardState.plus:
      case PlanCardState.trial:
      case PlanCardState.adminGrant:
        return LimitView(variant: LimitVariant.b, art: art, title: have, body: ItemLimitStrings.plusAtCap(k), primary: LimitAction.manageMyPlans, secondary: LimitAction.close);
      case PlanCardState.paymentOff:
        return LimitView(variant: LimitVariant.i, art: art, title: have, body: ItemLimitStrings.capOnly(k, d.limit), primary: LimitAction.manageMyPlans, secondary: LimitAction.close);
      case PlanCardState.free:
      case PlanCardState.ended:
      case PlanCardState.unknown:
        if (!d.canUpgrade) {
          return LimitView(variant: LimitVariant.i, art: art, title: have, body: ItemLimitStrings.capOnly(k, d.limit), primary: LimitAction.manageMyPlans, secondary: LimitAction.close);
        }
        final locked = d.locked > 0;
        final body = locked ? ItemLimitStrings.lockedAtCap(k, d.locked) : ItemLimitStrings.freeAtCap(k, d.freeLimit > 0 ? d.freeLimit : d.limit, d.paidLimit > 0 ? d.paidLimit : null);
        if (f.priceMissing) {
          return LimitView(variant: LimitVariant.j, art: art, title: have, body: body, primary: LimitAction.priceUnavailable, secondary: LimitAction.notNow);
        }
        return LimitView(
            variant: locked ? LimitVariant.g : LimitVariant.a,
            art: art,
            title: have,
            body: body,
            primary: locked ? LimitAction.subscribeAgain : LimitAction.getPlus,
            secondary: LimitAction.manageMyPlans);
    }
  }

  static String label(LimitAction a) => switch (a) {
        LimitAction.getPlus => ItemLimitStrings.getPlus,
        LimitAction.subscribeAgain => ItemLimitStrings.subscribeAgain,
        LimitAction.manageMyPlans => ItemLimitStrings.manageMyPlans,
        LimitAction.close => ItemLimitStrings.close,
        LimitAction.ok => ItemLimitStrings.ok,
        LimitAction.notNow => ItemLimitStrings.notNow,
        LimitAction.resubscribe => ItemLimitStrings.resubscribe,
        LimitAction.fixPayment => ItemLimitStrings.fixPayment,
        LimitAction.resumeInPlay => ItemLimitStrings.resumeInPlay,
        LimitAction.priceUnavailable => ItemLimitStrings.priceUnavailable,
      };
}

abstract final class ItemLimitSheet {
  static Future<void> show(BuildContext context, LimitData data, {LimitFacts? facts, ItemLimitActions actions = const DefaultItemLimitActions()}) {
    final view = LimitView.of(data, facts ?? LimitFacts.read());
    return Sheet3D.show<void>(context, builder: (c) => LimitSheetBody(view: view, kind: data.kind, onAction: (a) => _run(c, a, data.kind, actions)));
  }

  static void _run(BuildContext c, LimitAction a, ItemKind kind, ItemLimitActions actions) {
    if (a == LimitAction.priceUnavailable) return;
    Navigator.of(c).pop();
    switch (a) {
      case LimitAction.getPlus:
      case LimitAction.subscribeAgain:
        actions.openPlans();
      case LimitAction.manageMyPlans:
        actions.openMyItems(kind);
      case LimitAction.resubscribe:
      case LimitAction.fixPayment:
      case LimitAction.resumeInPlay:
        actions.openManagePlay();
      default:
        break;
    }
  }
}

/// The drawn sheet (lf2 item limit): handle, art, heading, one body paragraph, the pill CTA and one text action under it.
class LimitSheetBody extends StatelessWidget {
  const LimitSheetBody({super.key, required this.view, required this.onAction, this.kind = ItemKind.plan});

  final LimitView view;
  final ValueChanged<LimitAction> onAction;

  /// Events draw their main button orange; the text action stays blue.
  final ItemKind kind;

  @override
  Widget build(BuildContext context) {
    final primary = view.primary;
    final secondary = view.secondary;
    final live = primary != LimitAction.priceUnavailable;
    return ArtSheet(
      key: ValueKey('limit_sheet_${view.variant.name}'),
      tone: PlanLimitLook.action,
      art: view.art,
      title: view.title,
      showClose: primary == null && secondary == null,
      extra: Text(view.body, key: const ValueKey('plan_sheet_body'), textAlign: TextAlign.center, style: Ink3D.text(14.5, FontWeight.w400, Ink3D.copy, height: 1.5)),
      actions: [
        if (primary != null)
          GradientPillButton(
            key: const ValueKey('plan_sheet_primary'),
            tone: kind == ItemKind.event ? ListingTone.sunrise : PlanLimitLook.action,
            label: LimitView.label(primary),
            enabled: live,
            offColor: DesignColors.progressTrack,
            offLabelColor: Form3D.todoText,
            onTap: live ? () => onAction(primary) : null,
          ),
        if (secondary != null)
          SheetLinkButton(
            key: const ValueKey('plan_sheet_secondary'),
            tone: PlanLimitLook.action,
            label: LimitView.label(secondary),
            onTap: () => onAction(secondary),
          ),
      ],
    );
  }
}

/// Layout of the Plus feature sheets, on the existing [Sheet3D] and [GradientPillButton].
class PlanSheet extends StatelessWidget {
  const PlanSheet({
    super.key,
    required this.art,
    required this.title,
    required this.body,
    required this.primaryLabel,
    required this.onPrimary,
    this.primaryEnabled = true,
    this.secondaryLabel,
    this.onSecondary,
    this.extra,
  });

  final String art;
  final String title;
  final String body;
  /// Null = no button (the pending variant); the sheet then shows its close.
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final bool primaryEnabled;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final tone = PlanLimitLook.action;
    final second = secondaryLabel;
    final first = primaryLabel;
    return Sheet3D(
      tone: tone,
      art: art,
      title: title,
      showClose: first == null && second == null,
      footer: first == null && second == null ? null : Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (first != null) GradientPillButton(key: const ValueKey('plan_sheet_primary'), tone: tone, label: first, enabled: primaryEnabled, onTap: primaryEnabled ? onPrimary : null),
          if (second != null)
            Padding(
              padding: DS.insets(t: 4),
              child: Tap3D(
                key: const ValueKey('plan_sheet_secondary'),
                onTap: onSecondary,
                label: second,
                exclude: true,
                child: Container(
                  constraints: BoxConstraints(minHeight: DS.s(44)),
                  alignment: Alignment.center,
                  child: Text(second, textAlign: TextAlign.center, style: Ink3D.text(14, FontWeight.w600, PlanLimitLook.link, letterSpacing: 0)),
                ),
              ),
            ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(body, key: const ValueKey('plan_sheet_body'), textAlign: TextAlign.center, style: Ink3D.text(14, FontWeight.w400, PlanLimitLook.copy, height: 1.5, letterSpacing: 0)),
          ?extra,
        ],
      ),
    );
  }
}
