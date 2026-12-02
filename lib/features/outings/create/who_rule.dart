import '../../owner_core/plan/plan_card_state.dart';
import '../models/outing_models.dart';
import '../outing_rules.dart';

/// Line under the three Who cards (frames 6, 6b, 6c, L9).
enum WhoNote { info, womenIsPlus, onHold, paused, pending, genderMissing }

/// What a tap on a Who card does.
enum WhoTap { selected, menCannotWomen, womenCannotMen, needsPlus, needsGender }

/// Card states of the Who step, from the creator gender of `/social/me.profile` and the Plus facts of `/social/me.limits`.
/// Same truth table as the server (`gender_rule_table.json` through [OutingRules.genderRule]).
class WhoView {
  const WhoView({required this.gender, required this.hasPlus, required this.planState, this.canUpgrade = true, this.pending = false, this.paused = false});

  /// null = profile not loaded yet: nothing is locked and the server decides.
  final String? gender;
  final bool hasPlus;
  final PlanCardState planState;

  /// Same facts as the limit sheet (`LimitFacts`): a purchase waiting for the server, a subscription paused in Google Play.
  final bool pending;
  final bool paused;

  /// false = Plus is not on sale for this user: no PLUS tag and no See Plus line.
  final bool canUpgrade;

  String get _g => (gender ?? '').toLowerCase();
  bool get known => gender != null;
  bool get isMale => _g == 'male';
  bool get isFemale => _g == 'female';
  bool get missing => known && !isMale && !isFemale;

  /// Frame L9: a woman whose Plus is on hold, paused or purchase-pending cannot pick Women yet.
  bool get womenPlusBlocked => isFemale && !hasPlus && (pending || paused || planState == PlanCardState.onHold);

  bool get menLocked => isFemale || missing;
  bool get womenLocked => isMale || missing || womenPlusBlocked;

  /// The PLUS tag shows on the Women card for a woman (frame 6b), with or without Plus.
  bool get womenTag => isFemale && (hasPlus || canUpgrade);

  WhoNote get note {
    if (missing) return WhoNote.genderMissing;
    if (womenPlusBlocked) {
      if (pending) return WhoNote.pending;
      if (paused) return WhoNote.paused;
      return WhoNote.onHold;
    }
    if (isFemale && !hasPlus) return canUpgrade ? WhoNote.womenIsPlus : WhoNote.info;
    return WhoNote.info;
  }

  WhoTap tap(JoinGender g) {
    if (!known) return WhoTap.selected;
    final r = OutingRules.genderRule(creatorGender: gender!, joinGender: g.wire, hasPlus: hasPlus);
    return switch (r) {
      GenderRuleResult.allowed => WhoTap.selected,
      GenderRuleResult.refusedMen => WhoTap.menCannotWomen,
      GenderRuleResult.refusedWomen => WhoTap.womenCannotMen,
      GenderRuleResult.refusedOther => WhoTap.needsGender,
      GenderRuleResult.plusRequired => WhoTap.needsPlus,
    };
  }

  bool allows(JoinGender g) => tap(g) == WhoTap.selected;
}
