import 'package:flutter/material.dart';

import '../../design/design.dart';
import '../../models/my_plan_model.dart';
import '../../widgets/plan_words.dart';
import '../owner_core/plan/plan_card_state.dart';
import '../social/a/settings/settings_strings.dart';
import 'item_limit_strings.dart';
import 'plan_limit_look.dart';
import 'plan_limit_widgets.dart';

/// Plus perk card (S1b), moved from the old Seeker paywall (`PlusPerk`).
class PlusPerk {
  const PlusPerk({required this.art, required this.title, this.subtitle});

  final String art;
  final String title;
  final String? subtitle;

  static const List<PlusPerk> seeker = [
    PlusPerk(art: ListingArt.airplane, title: ItemLimitStrings.perkTravelMode, subtitle: ItemLimitStrings.perkTravelModeSub),
    PlusPerk(art: ListingArt.search, title: ItemLimitStrings.perkProfileViews, subtitle: ItemLimitStrings.perkProfileViewsSub),
    PlusPerk(art: ListingArt.crown, title: ItemLimitStrings.perkBadge, subtitle: ItemLimitStrings.perkBadgeSub),
  ];
}

/// The dark Plus hero of a Seeker who has no subscription (`.hero2`, S1): crown, gold name, tagline, monthly price from Play.
class PlusHeroCard extends StatelessWidget {
  const PlusHeroCard({super.key, this.price});

  /// Store price ("₹199"); null while Play has not answered (the price line is left out, never guessed).
  final String? price;

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 360;
    final art = narrow ? 76.0 : 92.0;
    final p = price;
    return Semantics(
      container: true,
      label: [ItemLimitStrings.plusName, ItemLimitStrings.plusTagline, if (p != null) ItemLimitStrings.perMonth(p)].join('. '),
      excludeSemantics: true,
      child: Padding(
        padding: DS.insets(l: 20, t: 34, r: 20),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              key: const ValueKey('plus_hero'),
              width: double.infinity,
              constraints: BoxConstraints(minHeight: DS.s(132)),
              padding: DS.insets(l: narrow ? 96 : 112, t: 18, r: 18, b: 16),
              decoration: BoxDecoration(gradient: PlanLimitLook.plus.gradient, borderRadius: PlanLimitLook.notched(40), boxShadow: PlanLimitLook.glow(PlanLimitLook.plus)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(ItemLimitStrings.plusName, style: Ink3D.text(21, FontWeight.w700, PlanLimitLook.gold, letterSpacing: 0)),
                  Gap.v(3),
                  Text(ItemLimitStrings.plusTagline, style: Ink3D.text(12.5, FontWeight.w400, Colors.white.withValues(alpha: Alpha.v92), height: 1.4, letterSpacing: 0)),
                  if (p != null) ...[
                    Gap.v(8),
                    Text.rich(
                      TextSpan(children: [
                        TextSpan(text: p, style: Ink3D.text(26, FontWeight.w700, Colors.white, letterSpacing: 0)),
                        TextSpan(text: ' / month', style: Ink3D.text(13, FontWeight.w400, Colors.white.withValues(alpha: Alpha.high), letterSpacing: 0)),
                      ]),
                    ),
                  ],
                ],
              ),
            ),
            Positioned(left: DS.s(12), top: DS.s(-18), child: ExcludeSemantics(child: Art3D(asset: ListingArt.crown, size: art, shadowAlpha: 0.4))),
          ],
        ),
      ),
    );
  }
}

/// Text, tag and tone of the Seeker current-plan card per state (`.curp`, S2-S5b); copy reused from [PlanWords].
class PlusCardView {
  const PlusCardView({required this.sub, required this.tag, required this.tone});

  final String sub;
  final String tag;
  final ListingTone tone;

  static PlusCardView? of(PlanCardState s, MyPlanModel me, {String? price}) {
    final p = me.play;
    final at = p?.expiryAt ?? me.endsAt;
    String d(DateTime x) => PlanWords.date(x);
    switch (s) {
      case PlanCardState.trial:
        final t = p?.trialEndsAt ?? at;
        return PlusCardView(sub: t == null ? ItemLimitStrings.plusName : PlanWords.trialEndsOn(t), tag: ItemLimitStrings.tagTrial, tone: PlanLimitLook.plus);
      case PlanCardState.plus:
        return PlusCardView(sub: at == null ? ItemLimitStrings.renewsMonthly : ItemLimitStrings.renewsOnPrice(d(at), price), tag: ItemLimitStrings.tagActive, tone: PlanLimitLook.plus);
      case PlanCardState.adminGrant:
        return PlusCardView(sub: at == null ? ItemLimitStrings.plusName : PlanWords.plusTill(at), tag: ItemLimitStrings.tagActive, tone: PlanLimitLook.plus);
      case PlanCardState.cancelled:
        return PlusCardView(sub: at == null ? PlanWords.autoRenewOff : ItemLimitStrings.endsOn(d(at)), tag: ItemLimitStrings.tagCancelled, tone: PlanLimitLook.cancelled);
      case PlanCardState.ended:
        return PlusCardView(sub: at == null ? PlanWords.subscriptionEnded : ItemLimitStrings.endedOn(d(at)), tag: ItemLimitStrings.tagEnded, tone: PlanLimitLook.ended);
      case PlanCardState.grace:
        return const PlusCardView(sub: ItemLimitStrings.couldNotRenew, tag: ItemLimitStrings.tagIssue, tone: PlanLimitLook.issue);
      case PlanCardState.onHold:
        final paused = p?.paused == true;
        final resume = p?.pausedAutoResumeAt;
        return paused
            ? PlusCardView(sub: ItemLimitStrings.pausedLine(resume == null ? null : d(resume)), tag: ItemLimitStrings.tagPaused, tone: PlanLimitLook.issue)
            : const PlusCardView(sub: ItemLimitStrings.onHoldLine, tag: ItemLimitStrings.tagOnHold, tone: PlanLimitLook.issue);
      default:
        return null;
    }
  }
}

class PlusCurrentCard extends StatelessWidget {
  const PlusCurrentCard({super.key, required this.view});

  final PlusCardView view;

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 360;
    return Semantics(
      container: true,
      label: '${ItemLimitStrings.plusName}. ${view.sub}. ${view.tag}',
      excludeSemantics: true,
      child: Padding(
        padding: DS.insets(l: 20, t: 28, r: 20),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              key: ValueKey('plus_current_${view.tag}'),
              width: double.infinity,
              constraints: BoxConstraints(minHeight: DS.s(116)),
              padding: DS.insets(l: narrow ? 92 : 108, t: 16, r: 18, b: 16),
              decoration: BoxDecoration(gradient: view.tone.gradient, borderRadius: PlanLimitLook.notched(36), boxShadow: PlanLimitLook.glow(view.tone)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(ItemLimitStrings.plusName, style: Ink3D.text(19, FontWeight.w700, Colors.white, letterSpacing: 0)),
                  Gap.v(3),
                  Text(view.sub, style: Ink3D.text(13, FontWeight.w400, Colors.white.withValues(alpha: Alpha.v93), height: 1.35, letterSpacing: 0)),
                  Gap.v(8),
                  Container(
                    padding: DS.sym(h: 12, v: 3),
                    decoration: BoxDecoration(color: PlanLimitLook.onDark, borderRadius: DS.circular(12)),
                    child: Text(view.tag, style: Ink3D.text(12, FontWeight.w700, Colors.white, letterSpacing: 0)),
                  ),
                ],
              ),
            ),
            Positioned(left: DS.s(12), top: DS.s(-14), child: ExcludeSemantics(child: Art3D(asset: ListingArt.crown, size: narrow ? 72 : 86, shadowAlpha: 0.35))),
          ],
        ),
      ),
    );
  }
}

class PlusPerkCards extends StatelessWidget {
  const PlusPerkCards({super.key, this.perks = PlusPerk.seeker});

  final List<PlusPerk> perks;

  @override
  Widget build(BuildContext context) => Padding(
        padding: DS.insets(t: 12),
        child: Column(
          key: const ValueKey('plus_perks'),
          children: [
            for (final p in perks)
              Semantics(
                container: true,
                label: [p.title, ?p.subtitle].join('. '),
                excludeSemantics: true,
                child: Container(
                  margin: DS.insets(l: 20, r: 20, b: 10),
                  padding: DS.insets(l: 14, t: 12, r: 14, b: 12),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: DS.circular(22), boxShadow: PlanLimitLook.softCard),
                  child: Row(children: [
                    Art3D(asset: p.art, size: 58, shadowAlpha: 0.25),
                    Gap.h(14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                        Text(p.title, style: Ink3D.text(15, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
                        if (p.subtitle case final sub?) Text(sub, style: Ink3D.text(12.5, FontWeight.w400, PlanLimitLook.copy, height: 1.4, letterSpacing: 0)),
                      ]),
                    ),
                  ]),
                ),
              ),
          ],
        ),
      );
}

/// "You have" list of an entitled Seeker (S2).
class PlusHaveList extends StatelessWidget {
  const PlusHaveList({super.key, required this.lines});

  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    if (lines.isEmpty) return const SizedBox.shrink();
    return Container(
      key: const ValueKey('plus_have'),
      margin: DS.insets(l: 20, t: 12, r: 20),
      decoration: BoxDecoration(color: Colors.white, borderRadius: DS.circular(22), boxShadow: PlanLimitLook.softCard),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: DS.insets(l: 14, t: 12, r: 14, b: 8),
            child: Semantics(header: true, child: Text(ItemLimitStrings.youHaveHead, style: Ink3D.text(12, FontWeight.w700, PlanLimitLook.label, letterSpacing: 0))),
          ),
          for (final l in lines)
            Container(
              padding: DS.insets(l: 14, t: 9, r: 14, b: 9),
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: PlanLimitLook.hairline))),
              child: Row(children: [
                ExcludeSemantics(child: Icon(Icons.check_rounded, size: DS.s(16), color: PlanLimitLook.paid)),
                Gap.h(8),
                Expanded(child: Text(l, style: Ink3D.text(13, FontWeight.w400, Ink3D.title, letterSpacing: 0))),
              ]),
            ),
        ],
      ),
    );
  }
}

/// Privacy Policy and Terms of Service at the end of Plans & Billing.
class PlanLegalLinks extends StatelessWidget {
  const PlanLegalLinks({super.key, required this.onPrivacy, required this.onTerms});

  final VoidCallback onPrivacy;
  final VoidCallback onTerms;

  static const Key privacyKey = ValueKey('plans_privacy_link');
  static const Key termsKey = ValueKey('plans_terms_link');

  @override
  Widget build(BuildContext context) => Padding(
        padding: DS.insets(l: 20, t: 8, r: 20),
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: DS.s(22),
          children: [
            PlanTextAction(key: privacyKey, label: SettingsStrings.privacyPolicy, onTap: onPrivacy),
            PlanTextAction(key: termsKey, label: SettingsStrings.terms, onTap: onTerms),
          ],
        ),
      );
}

/// Coupon and Restore links, then the fine print (S1b).
class PlusLinksAndFinePrint extends StatelessWidget {
  const PlusLinksAndFinePrint({super.key, this.onCoupon, required this.restoreLabel, this.onRestore, this.showFinePrint = true});

  final VoidCallback? onCoupon;
  final String restoreLabel;
  final VoidCallback? onRestore;
  final bool showFinePrint;

  @override
  Widget build(BuildContext context) => Padding(
        padding: DS.insets(l: 20, t: 8, r: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              alignment: WrapAlignment.center,
              spacing: DS.s(22),
              children: [
                if (onCoupon != null) PlanTextAction(key: const ValueKey('plus_coupon_link'), label: ItemLimitStrings.haveCoupon, onTap: onCoupon),
                PlanTextAction(key: const ValueKey('plus_restore_link'), label: restoreLabel, onTap: onRestore),
              ],
            ),
            if (showFinePrint)
              Padding(
                padding: DS.insets(l: 8, t: 8, r: 8),
                child: Text(ItemLimitStrings.finePrint, textAlign: TextAlign.center, style: Ink3D.text(11.5, FontWeight.w400, PlanLimitLook.fine, height: 1.5, letterSpacing: 0)),
              ),
          ],
        ),
      );
}
