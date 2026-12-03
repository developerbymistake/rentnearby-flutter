import 'package:flutter/material.dart';

import '../../design/design.dart';
import '../buddy/shared/buddy_json.dart';
import '../owner_core/plan/plan_card_state.dart';
import '../social/shared/social_me_controller.dart';
import 'item_limit_actions.dart';
import 'item_limit_models.dart';
import 'item_limit_sheet.dart';
import 'item_limit_strings.dart';
import 'seeker_plan_keys.dart';

abstract final class PlusFeatures {
  static const String travelMode = 'travelMode';
  static const String profileViews = 'profileViews';
  static const String groupChat = 'groupChat';
  static const String nearMe = 'nearMe';
  static const String plusBadge = 'plusBadge';
  static const String newChats = 'newChats';
  static const String joinRequests = 'joinRequests';
  static const String womenOnly = 'womenOnly';
  static const String peopleSearch = 'peopleSearch';

  static const List<String> all = [travelMode, profileViews, groupChat, nearMe, plusBadge, newChats, joinRequests, peopleSearch];
}

enum PlusAction { getPlus, fixPayment, resumeInPlay, seeMyRequests, notNow, close, ok }

/// The one Plus entry of every surface (Settings card, P7, sheets, chat lock): on hold = Fix payment or Resume, Plus on sale = Get Plus, else none.
abstract final class PlusEntry {
  static PlusAction? of({required PlanCardState state, required bool canUpgrade, bool paused = false}) {
    if (state == PlanCardState.onHold) return paused ? PlusAction.resumeInPlay : PlusAction.fixPayment;
    return canUpgrade ? PlusAction.getPlus : null;
  }

  /// [limits] defaults to `/social/me.limits`; [canUpgrade] = the refusal data's flag when the server sent one.
  static PlusAction? now({SeekerItemLimits? limits, bool? canUpgrade}) {
    final l = limits ?? SocialMeController.maybe?.itemLimits ?? SeekerItemLimits.unknown;
    return of(state: l.planState, canUpgrade: canUpgrade ?? l.canUpgrade, paused: LimitFacts.read().paused);
  }

  static bool held(PlusAction? a) => a == PlusAction.fixPayment || a == PlusAction.resumeInPlay;

  static String shortLabel(PlusAction a) => a == PlusAction.resumeInPlay ? ItemLimitStrings.resume : PlusView.label(a);

  static void open(PlusAction a) {
    if (a == PlusAction.getPlus) {
      PlusGate.actions.openPlans();
    } else {
      PlusGate.actions.openManagePlay();
    }
  }
}

/// One Plus sheet (frames L10, L10b, L11 and the Plus feature lines); numbers from the error data or `/social/me`, never constants.
class PlusView {
  const PlusView({required this.feature, required this.art, required this.title, required this.body, required this.primary, this.secondary});

  final String feature;
  final String art;
  final String title;
  final String body;
  final PlusAction primary;
  final PlusAction? secondary;

  /// [paused] = `/plans/me.play.paused` (the same fact as the limit sheet and the strip); on hold without it means the payment failed.
  static PlusView of(String feature, {Map<String, dynamic> data = const {}, SeekerItemLimits? limits, int? paidValue, bool paused = false}) {
    final l = limits ?? SeekerItemLimits.unknown;
    final state = data['planState'] != null ? PlanCardStates.parse(data['planState']) : l.planState;
    final canUpgrade = BuddyJson.boolean(data['canUpgrade'], l.canUpgrade);
    final held = PlusEntry.held(PlusEntry.of(state: state, canUpgrade: canUpgrade, paused: paused));
    final heldAction = paused ? PlusAction.resumeInPlay : PlusAction.fixPayment;
    switch (feature) {
      case PlusFeatures.joinRequests:
        final j = data.isEmpty ? JoinLimitData(open: l.joinRequests.used, max: l.joinRequests.limit, canUpgrade: canUpgrade) : JoinLimitData.fromJson(data);
        final title = ItemLimitStrings.openRequests(j.open);
        if (held) {
          return PlusView(feature: feature, art: ListingArt.clipboard, title: title, body: paused ? ItemLimitStrings.joinPaused(j.max) : ItemLimitStrings.joinOnHold(j.max), primary: heldAction, secondary: PlusAction.seeMyRequests);
        }
        if (j.canUpgrade) {
          return PlusView(feature: feature, art: ListingArt.clipboard, title: title, body: ItemLimitStrings.joinFree(paidValue), primary: PlusAction.getPlus, secondary: PlusAction.seeMyRequests);
        }
        return PlusView(feature: feature, art: ListingArt.clipboard, title: title, body: ItemLimitStrings.joinPlus, primary: PlusAction.seeMyRequests, secondary: PlusAction.close);
      case PlusFeatures.newChats:
        final c = NewChatLimitData.fromJson(data);
        final at = c.availableAt;
        final lines = [
          ItemLimitStrings.chatsLine(c.limit),
          if (at != null) ItemLimitStrings.availableAgain(PlusTime.format(at)),
          if (held) paused ? ItemLimitStrings.chatsPaused : ItemLimitStrings.chatsOnHold,
          if (!held && c.canUpgrade && paidValue != null && paidValue > c.limit) ItemLimitStrings.chatsPlus(paidValue),
        ];
        if (held) {
          return PlusView(feature: feature, art: ListingArt.star, title: ItemLimitStrings.chatsTitle, body: lines.join('\n'), primary: heldAction, secondary: PlusAction.notNow);
        }
        return c.canUpgrade
            ? PlusView(feature: feature, art: ListingArt.star, title: ItemLimitStrings.chatsTitle, body: lines.join('\n'), primary: PlusAction.getPlus, secondary: PlusAction.notNow)
            : PlusView(feature: feature, art: ListingArt.star, title: ItemLimitStrings.chatsTitle, body: lines.join('\n'), primary: PlusAction.ok);
      default:
        final line = ItemLimitStrings.featureLine(feature);
        if (held) {
          return PlusView(feature: feature, art: ListingArt.crown, title: ItemLimitStrings.plusFeatureTitle, body: '$line ${paused ? ItemLimitStrings.resumeToUse : ItemLimitStrings.fixToUse}', primary: heldAction, secondary: PlusAction.notNow);
        }
        return canUpgrade
            ? PlusView(feature: feature, art: ListingArt.crown, title: ItemLimitStrings.plusFeatureTitle, body: line, primary: PlusAction.getPlus, secondary: PlusAction.notNow)
            : PlusView(feature: feature, art: ListingArt.crown, title: ItemLimitStrings.plusFeatureTitle, body: line, primary: PlusAction.ok);
    }
  }

  static String label(PlusAction a) => switch (a) {
        PlusAction.getPlus => ItemLimitStrings.getPlus,
        PlusAction.fixPayment => ItemLimitStrings.fixPayment,
        PlusAction.resumeInPlay => ItemLimitStrings.resumeInPlay,
        PlusAction.seeMyRequests => ItemLimitStrings.seeMyRequests,
        PlusAction.notNow => ItemLimitStrings.notNow,
        PlusAction.close => ItemLimitStrings.close,
        PlusAction.ok => ItemLimitStrings.ok,
      };
}

abstract final class PlusGate {
  static ItemLimitActions actions = const DefaultItemLimitActions();

  static String? _paidKey(String feature) => switch (feature) {
        PlusFeatures.joinRequests => SeekerPlanKeys.joinRequests,
        PlusFeatures.newChats => SeekerPlanKeys.newChats,
        _ => null,
      };

  /// [data] is the refusal data when the server refused (JoinRequestLimit, NewChatLimit, PlusRequired); empty for a pre-check.
  /// [title] / [line] / [art] replace the copy for a caller with its own drawn wording (the free group-chat message C4b, Teleport T1).
  /// [single] = one button (T1); a held or paused account keeps its two buttons.
  static Future<void> show(BuildContext context, String feature, {Map<String, dynamic> data = const {}, String? title, String? line, String? art, bool single = false, ItemKind? kind}) {
    final me = SocialMeController.maybe;
    final key = _paidKey(feature);
    final base = PlusView.of(feature, data: data, limits: me?.itemLimits, paidValue: key == null ? null : SeekerPlanKeys.paid(key), paused: LimitFacts.read().paused);
    final view = viewFor(base, title: title, line: line, art: art, single: single);
    return Sheet3D.show<void>(
      context,
      builder: (c) => KeyedSubtree(
        key: const ValueKey('plus_limit_sheet'),
        child: PlanSheet(
          key: ValueKey('plus_sheet_$feature'),
          art: view.art,
          title: view.title,
          body: view.body,
          primaryLabel: PlusView.label(view.primary),
          onPrimary: () => _run(c, view.primary, kind),
          secondaryLabel: view.secondary == null ? null : PlusView.label(view.secondary!),
          onSecondary: view.secondary == null ? null : () => _run(c, view.secondary!, kind),
        ),
      ),
    );
  }

  static PlusView viewFor(PlusView base, {String? title, String? line, String? art, bool single = false}) {
    final held = base.primary == PlusAction.fixPayment || base.primary == PlusAction.resumeInPlay;
    final dropSecond = single && !held;
    if (title == null && line == null && art == null && !dropSecond) return base;
    return PlusView(
      feature: base.feature,
      art: art ?? base.art,
      title: title ?? base.title,
      body: _bodyFor(base, line, held),
      primary: base.primary,
      secondary: dropSecond ? null : base.secondary,
    );
  }

  static String _bodyFor(PlusView base, String? line, bool held) {
    if (line == null) return base.body;
    if (!held) return line;
    if (base.feature == PlusFeatures.joinRequests || base.feature == PlusFeatures.newChats) return base.body;
    return '$line ${base.primary == PlusAction.resumeInPlay ? ItemLimitStrings.resumeToUse : ItemLimitStrings.fixToUse}';
  }

  static void _run(BuildContext c, PlusAction a, ItemKind? kind) {
    Navigator.of(c).pop();
    switch (a) {
      case PlusAction.getPlus:
        actions.openPlans();
      case PlusAction.fixPayment:
      case PlusAction.resumeInPlay:
        actions.openManagePlay();
      case PlusAction.seeMyRequests:
        actions.openSentRequests(kind: kind);
      default:
        break;
    }
  }
}

abstract final class PlusTime {
  static const _m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  /// "3 Dec, 5:44 AM" in the phone's time zone.
  static String format(DateTime at) {
    final l = at.isUtc ? at.toLocal() : at;
    final h = l.hour % 12 == 0 ? 12 : l.hour % 12;
    final mm = l.minute.toString().padLeft(2, '0');
    return '${l.day} ${_m[l.month - 1]}, $h:$mm ${l.hour < 12 ? 'AM' : 'PM'}';
  }
}
