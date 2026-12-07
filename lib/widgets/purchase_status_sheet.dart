import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_plans.dart';
import '../controllers/plan_controller.dart';
import '../features/plan_limits/item_limit_strings.dart';
import '../features/plan_limits/seeker_plan_keys.dart';
import '../features/social/shared/social_me_controller.dart';
import '../utils/app_toast.dart';
import 'plan_subscription_card.dart';
import 'plan_words.dart';

class PurchaseStatusSheet extends StatefulWidget {
  final Color accent;
  final ListingTone? tone;
  const PurchaseStatusSheet({super.key, required this.accent, this.tone});

  @override
  State<PurchaseStatusSheet> createState() => _PurchaseStatusSheetState();
}

class _PurchaseStatusSheetState extends State<PurchaseStatusSheet> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse =
      AnimationController(duration: const Duration(milliseconds: 1200), vsync: this, value: 0);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (KitMotion.reduce(context)) {
      _pulse.stop();
    } else if (!_pulse.isAnimating) {
      _pulse.repeat();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final plans = Get.find<PlanController>();
    const d = 'assets/images/design/travel3d/';
    const good = PlanInk.statusGood;
    const bad = PlanInk.statusBad;
    const warn = PlanInk.statusWarn;
    const grey = PlanInk.statusGrey;
    final tone = widget.tone ?? PlanLook.toneOf(plans.myPlan.value.featureKey);
    return PopScope(
      canPop: false,
      child: Obx(() {
            final s = plans.activePurchase.value;
            final timedOut = plans.pollTimedOut.value;
            if (s == null) {
              return PlanCloseSheet3D(tone: tone, onClose: () => Navigator.pop(context));
            }
            final waiting = s.isOpen && !timedOut;
            final seeker = plans.myPlan.value.featureKey == SeekerPlanKeys.featureKey;
            final String asset;
            final Color color;
            final String title;
            final String body;
            if (s.status == PlanController.nothingToRestore) {
              asset = '${d}shield.png';
              color = grey;
              title = ItemLimitStrings.nothingToRestoreTitle;
              body = ItemLimitStrings.nothingToRestore;
            } else if (s.isGranted && seeker) {
              asset = '${d}crown.png';
              color = good;
              title = ItemLimitStrings.plusActiveTitle;
              final lines = [
                ItemLimitStrings.plusActiveBody(SeekerPlanKeys.paid(SeekerPlanKeys.plansLimit), SeekerPlanKeys.paid(SeekerPlanKeys.eventsLimit),
                    SeekerPlanKeys.paid(SeekerPlanKeys.ridesLimit)),
                if (s.endsAt != null) PlanWords.renewsOn(s.endsAt!),
              ];
              body = lines.join('\n');
            } else if (s.isGranted) {
              asset = '${d}star.png';
              color = good;
              title = 'Plan active';
              body = s.endsAt != null ? '${s.planName} is active till ${PlanStateCopy.date(s.endsAt!)}.' : '${s.planName} is active.';
            } else if (s.status == 'VerifyFailed') {
              asset = '${d}clipboard.png';
              color = bad;
              title = 'Could not verify';
              body = 'If money was taken, your plan activates soon.';
            } else if (s.status == 'Failed') {
              asset = '${d}money_bag.png';
              color = bad;
              title = 'Payment failed';
              body = s.failureReason ?? 'No money was taken. Try again.';
            } else if (s.status == 'Expired') {
              asset = '${d}calendar.png';
              color = grey;
              title = 'Order expired';
              body = 'Please start again.';
            } else if (s.status == 'Refunded') {
              asset = '${d}money_bag.png';
              color = grey;
              title = 'Payment refunded';
              body = 'Your money is on its way back.';
            } else if (s.status == 'StoreUnavailable') {
              asset = '${d}world_map.png';
              color = warn;
              title = 'Google Play unavailable';
              body = 'Try again.';
            } else if (s.status == 'OtherAccount') {
              asset = '${d}key.png';
              color = warn;
              title = 'Already subscribed';
              body = seeker ? ItemLimitStrings.otherAccount : 'This Google account has a subscription on another Bakhli account.';
            } else if (s.status == 'Detached') {
              asset = '${d}pushpin.png';
              color = warn;
              title = 'Subscription closed';
              body = s.endsAt != null
                  ? 'Your old subscription ends on ${PlanStateCopy.date(s.endsAt!)}. Buy again after that.'
                  : 'Your old subscription has ended. Buy again.';
            } else if (s.status == 'Created' && timedOut) {
              asset = '${d}calendar.png';
              color = warn;
              title = 'No payment found';
              body = 'If money was taken, your plan activates soon.';
            } else if (s.isOpen && timedOut) {
              asset = '${d}calendar.png';
              color = warn;
              title = 'Almost there';
              body = 'Plan will activate automatically.';
            } else if (s.isBlocked) {
              asset = '${d}clipboard.png';
              color = warn;
              title = 'Payment on hold';
              body = s.grantBlockedReason == 'AmountMismatch'
                  ? 'Amount did not match. You will be refunded.'
                  : 'Plan could not start. Refund is on its way.';
            } else if (s.isPaid) {
              asset = '${d}money_bag.png';
              color = tone.g2;
              title = 'Activating plan';
              body = 'Payment received.';
            } else if (s.status == 'PlayPending') {
              asset = '${d}money_bag.png';
              color = tone.g2;
              title = 'Waiting for Google Play';
              body = 'Approve the payment in your UPI app.';
            } else if (s.status == 'Restoring') {
              asset = '${d}money_bag.png';
              color = tone.g2;
              title = 'Restoring purchase';
              body = 'Please wait.';
            } else {
              asset = '${d}money_bag.png';
              color = tone.g2;
              title = s.status == 'Created' ? 'Checking payment' : 'Confirming payment';
              body = seeker ? ItemLimitStrings.confirming : 'Please wait.';
            }
            return KeyedSubtree(
              key: ValueKey('$title|$body'),
              child: _StatusPanel(
                tone: tone,
                art: asset,
                status: color,
                title: title,
                body: body,
                waiting: waiting,
                ring: KitMotion.reduce(context) ? null : _pulse,
                doneLabel: s.status == PlanController.nothingToRestore ? ItemLimitStrings.gotIt : 'Done',
                onDone: () {
                  if (s.isGranted) AppToast.success(seeker && (SocialMeController.maybe?.itemLimits.lockedTotal ?? 0) > 0 ? ItemLimitStrings.plusBack : 'Plan updated.');
                  Navigator.pop(context);
                },
              ),
            );
          }),
    );
  }
}

/// lf2 purchase status: art in a status coloured circle inside the sheet, a turning ring while the app is waiting.
class _StatusPanel extends StatelessWidget {
  const _StatusPanel({required this.tone, required this.art, required this.status, required this.title, required this.body, required this.waiting, required this.ring, required this.doneLabel, required this.onDone});

  final ListingTone tone;
  final String art;
  final Color status;
  final String title;
  final String body;
  final bool waiting;
  final Animation<double>? ring;
  final String doneLabel;
  final VoidCallback onDone;

  Widget _halo() {
    final turn = ring;
    final arc = CircularProgressIndicator(value: 0.3, strokeWidth: DS.s(4), strokeCap: StrokeCap.round, color: status, backgroundColor: status.withValues(alpha: Alpha.v22));
    return SizedBox(
      width: DS.s(124),
      height: DS.s(124),
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, color: status.withValues(alpha: Alpha.v16))),
          if (waiting) turn == null ? arc : RotationTransition(turns: turn, child: arc),
          Center(child: ExcludeSemantics(child: Art3D(asset: art, size: 78, shadowBlur: 5, shadowOffset: const Offset(3, 6)))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: DesignColors.surface,
          borderRadius: DS.br(const BorderRadius.vertical(top: Radius.circular(32))),
          boxShadow: PlanInk.sheetShadow,
        ),
        child: SingleChildScrollView(
          padding: DS.insets(l: 22, t: 22, r: 22, b: 20).copyWith(bottom: DS.s(20) + MediaQuery.paddingOf(context).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: _halo()),
              Gap.v(14),
              Semantics(header: true, child: Text(title, textAlign: TextAlign.center, style: Ink3D.text(24, FontWeight.w700, Ink3D.title, height: 1.25))),
              Gap.v(6),
              Text(body, textAlign: TextAlign.center, style: Ink3D.text(15, FontWeight.w400, PlanInk.copy, height: 1.45, letterSpacing: 0)),
              Gap.v(18),
              if (waiting)
                SizedBox(
                  height: DS.s(54),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final a in const [Alpha.v40, Alpha.v55, Alpha.full])
                        Container(
                          margin: DS.sym(h: 4),
                          width: DS.s(9),
                          height: DS.s(9),
                          decoration: BoxDecoration(color: status.withValues(alpha: a), shape: BoxShape.circle),
                        ),
                    ],
                  ),
                )
              else
                GradientPillButton(tone: tone, label: doneLabel, onTap: onDone),
            ],
          ),
        ),
      );
}
