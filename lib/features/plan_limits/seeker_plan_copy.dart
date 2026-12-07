import '../../design/design.dart';
import '../../design/extra/ext_plans.dart';
import '../../models/my_plan_model.dart';
import '../../widgets/plan_words.dart';
import '../owner_core/home/owner_home_models.dart';
import '../owner_core/plan/plan_card_state.dart';
import '../social/shared/social_me_controller.dart';
import 'item_limit_models.dart';
import 'item_limit_strings.dart';
import 'seeker_plan_keys.dart';

enum SeekerPlanPill { upgrade, manage, fix, none }

/// The Seeker wording of the shared Plans & Billing screen (arch/04 7.5, frames S1-S5b); registered in [PlanCopies].
class SeekerPlanCopy extends PlanRoleCopy {
  const SeekerPlanCopy();

  @override
  String get featureKey => SeekerPlanKeys.featureKey;
  @override
  String? get subtitle => null;
  @override
  ListingTone get homeTone => ListingTone.indigo;
  @override
  String get offLine => ItemLimitStrings.paidPlansComing;
  @override
  String get onHoldBody => 'Fix your payment in Google Play. Nothing is locked yet.';
  @override
  bool get showsWeek => false;
  @override
  String? get chooseLabel => null;
  @override
  void openChoose() {}

  static SeekerItemLimits get _limits => SocialMeController.maybe?.itemLimits ?? SeekerItemLimits.unknown;

  @override
  String heroSubtitle(PlanCardState s, MyPlanModel me) => ItemLimitStrings.plusTagline;

  @override
  List<PlanHeroLine> heroLines(PlanCardState s, MyPlanModel me, PlanValues v) => const [];

  @override
  PlanHeroMeter? heroMeter(PlanCardState s, MyPlanModel me, PlanValues v) => null;

  @override
  String? subNote(PlanCardState s, MyPlanModel me, PlanValues v) {
    final l = _limits;
    if (l.isUnknown || l.lockedTotal == 0) return null;
    return ItemLimitStrings.lockedNote(l.plans.locked, l.events.locked, l.rides.locked);
  }

  static int? _free(PlanValues v, String key) => v.freeFeatures[key];
  static int? _plus(PlanValues v, String key) => v.plusFeatures[key];

  @override
  List<PlanRowData> compareRows(PlanValues v) {
    PlanRowData row(String label, String art, PlanCellData free, PlanCellData plus) => PlanRowData(
          label: label,
          art: art,
          cells: [free, plus],
          semantics: PlanWords.row(label, CompareCellData.spoken(free), CompareCellData.spoken(plus)),
        );
    PlanCellData flag(bool on) => PlanCellData('', on ? PlanCellKind.yes : PlanCellKind.no);
    PlanRowData? number(String label, String art, String key) {
      final f = _free(v, key);
      final p = _plus(v, key);
      if (f == null && p == null) return null;
      return row(label, art, CompareCellData.text('${f ?? 0}'), CompareCellData.text('${p ?? f ?? 0}'));
    }

    PlanRowData? words(String label, String art, String key, String off, String on) {
      if (_free(v, key) == null && _plus(v, key) == null) return null;
      return row(label, art, CompareCellData.text((_free(v, key) ?? 0) > 0 ? on : off), CompareCellData.text((_plus(v, key) ?? 0) > 0 ? on : off));
    }

    PlanRowData? yesNo(String label, String art, String key) {
      if (_free(v, key) == null && _plus(v, key) == null) return null;
      return row(label, art, flag((_free(v, key) ?? 0) > 0), flag((_plus(v, key) ?? 0) > 0));
    }

    return [
      ?number(ItemLimitStrings.rowPlans, ListingArt.luggage, SeekerPlanKeys.plansLimit),
      ?number(ItemLimitStrings.rowEvents, ListingArt.loudspeaker, SeekerPlanKeys.eventsLimit),
      ?number(ItemLimitStrings.rowRides, ListingArt.motorcycle, SeekerPlanKeys.ridesLimit),
      ?number(ItemLimitStrings.rowFriendRequests, ListingArt.panda, SeekerPlanKeys.friendRequests),
      ?number(ItemLimitStrings.rowJoinRequests, ListingArt.clipboard, SeekerPlanKeys.joinRequests),
      ?number(ItemLimitStrings.rowNewChats, ListingArt.speechBalloon, SeekerPlanKeys.newChats),
      ?yesNo(ItemLimitStrings.rowWomenOnly, ListingArt.shield, SeekerPlanKeys.genderOnly),
      ?words(ItemLimitStrings.rowProfileViews, ListingArt.search, SeekerPlanKeys.profileViews, ItemLimitStrings.countWord, ItemLimitStrings.seeWho),
      ?words(ItemLimitStrings.rowTravelMode, ListingArt.airplane, SeekerPlanKeys.travelMode, ItemLimitStrings.ownCity, ItemLimitStrings.anyCity),
      ?yesNo(ItemLimitStrings.rowPeopleSearch, ListingArt.compass, SeekerPlanKeys.peopleSearch),
      ?yesNo(ItemLimitStrings.rowPeopleNear, ListingArt.roundPushpin, SeekerPlanKeys.nearMe),
      row(ItemLimitStrings.rowPlusBadge, ListingArt.crown, flag(false), flag(true)),
    ];
  }

  /// "You have" list of an entitled Seeker (S2), numbers from the catalog.
  static List<String> haveLines(PlanValues v) {
    final plans = _plus(v, SeekerPlanKeys.plansLimit);
    final events = _plus(v, SeekerPlanKeys.eventsLimit);
    final friends = _plus(v, SeekerPlanKeys.friendRequests);
    return [
      if (plans != null && events != null) ItemLimitStrings.havePlansEvents(plans, events, _plus(v, SeekerPlanKeys.ridesLimit)),
      if ((_plus(v, SeekerPlanKeys.genderOnly) ?? 0) > 0) ItemLimitStrings.haveWomenOnly,
      if (friends != null) ItemLimitStrings.haveFriendRequests(friends),
      if ((_plus(v, SeekerPlanKeys.profileViews) ?? 0) > 0) ItemLimitStrings.haveProfileViews,
      ItemLimitStrings.haveTravelBadge,
    ];
  }

  @override
  List<(String, String)> weekCells(OwnerWeekly w) => const [];

  @override
  PlanHomeView homeCard(OwnerPlanCard? card, {String? city, PlanValues v = const PlanValues()}) =>
      PlanHomeView(state: card?.state ?? PlanCardState.unknown, title: ItemLimitStrings.plusName, art: ListingArt.crown);

  /// Column `P.line` of arch/04 section 2: the Profile "Plans & Billing" row line.
  @override
  String profileLine(MyPlanModel me) {
    final p = me.play;
    final at = p?.expiryAt ?? me.endsAt;
    if (me.openPurchaseId != null) return ItemLimitStrings.pendingTitle;
    switch (PlanCardStates.ofPlan(me)) {
      case PlanCardState.trial:
        final t = p?.trialEndsAt ?? at;
        return t == null ? PlanWords.trial : PlanWords.trialEndsOn(t);
      case PlanCardState.plus:
        return at == null ? ItemLimitStrings.plusName : PlanWords.renewsOn(at);
      case PlanCardState.cancelled:
      case PlanCardState.adminGrant:
        return at == null ? ItemLimitStrings.plusName : PlanWords.plusTill(at);
      case PlanCardState.grace:
        return PlanWords.paymentIssue;
      case PlanCardState.onHold:
        if (p?.paused == true) return ItemLimitStrings.pausedLine(p?.pausedAutoResumeAt == null ? null : PlanWords.date(p!.pausedAutoResumeAt!));
        return PlanWords.paymentOnHold;
      case PlanCardState.ended:
        return PlanWords.subscriptionEnded;
      default:
        return PlanWords.freePlan;
    }
  }

  /// Pill of the Profile row: Upgrade (Free, Ended), Manage (Trial, Plus, Cancelled, AdminGrant), Fix (Grace, OnHold).
  static SeekerPlanPill pill(MyPlanModel me) => switch (PlanCardStates.ofPlan(me)) {
        PlanCardState.free || PlanCardState.ended => SeekerPlanPill.upgrade,
        PlanCardState.trial || PlanCardState.plus || PlanCardState.cancelled || PlanCardState.adminGrant => SeekerPlanPill.manage,
        PlanCardState.grace || PlanCardState.onHold => SeekerPlanPill.fix,
        _ => SeekerPlanPill.none,
      };

  static String? pillLabel(SeekerPlanPill p) => switch (p) {
        SeekerPlanPill.upgrade => 'Upgrade',
        SeekerPlanPill.manage => 'Manage',
        SeekerPlanPill.fix => PlanWords.fix,
        SeekerPlanPill.none => null,
      };
}
