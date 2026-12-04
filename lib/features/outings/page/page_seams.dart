// The ONLY file of lane APP-2 that names the seams of other W3 lanes (LANES 2.4); W4 fixes a moved path here once.
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../../config/app_routes.dart';
import '../../../design/design.dart';
import '../../buddy/buddy_navigation.dart';
import '../../plan_limits/item_limit_gate.dart';
import '../../plan_limits/locked_item_parts.dart';
import '../../plan_limits/locked_items_banner.dart';
import '../../plan_limits/plan_state_strip.dart';
import '../../plan_limits/plus_gate.dart';
import '../../trip/travel_find.dart';
import '../../trip/trip_navigation.dart';
import '../models/outing_models.dart';
import '../requests/join_cta.dart';
import '../requests/outing_members_sheet.dart';
import '../requests/pending_requests_sheet.dart';
import 'outing_page_menu.dart';

/// Calls into the other lanes. Each entry is a field so a widget test can swap in a stub without the real lane.
abstract final class PageSeams {
  static Future<bool> Function(OutingKind kind) ensureCanCreate = (k) => ItemLimitGate.ensureCanCreate(k);

  static Future<void> Function(BuildContext context) travelModePlus = (c) => PlusGate.show(c, PlusFeatures.travelMode);

  static Future<void> Function(BuildContext context, String tripId, OutingKind kind) pendingRequests =
      (c, id, k) => PendingRequestsSheet.show(c, id, kind: k);

  static Future<void> Function(BuildContext context, OutingPage page, {VoidCallback? onChanged, VoidCallback? onGone}) pageMenu =
      (c, p, {onChanged, onGone}) => OutingPageMenu.show(c, p.card, page: p, onChanged: onChanged, onDeleted: onGone, onLeft: onGone, onBlocked: onGone);

  static Future<void> Function(BuildContext context, Outing outing) members =
      (c, o) => OutingMembersSheet.show(c, o.tripId, outing: o);

  static Future<void> Function(BuildContext context, String tripId, OutingKind kind, {VoidCallback? onBlocked}) report =
      (c, id, k, {onBlocked}) => OutingPageMenu.report(c, id, k, onBlocked: onBlocked);

  static Future<void> Function(BuildContext context, Outing outing) taxi = (c, o) async => TripNavigation.openTaxiFlow(c, o);

  static Future<void> Function(BuildContext context, Outing outing) stay = (c, o) async => TripNavigation.openStayFlow(c, o);

  /// The plain list of the trip city; a page without a map point opens the list the usual way.
  static Future<void> Function(Outing outing, GeoPoint? point) findStay = (o, p) async {
    if (p != null) return TravelFind.stay(cityName: o.city.name, lat: p.latitude, lng: p.longitude);
    await Get.toNamed<void>(AppRoutes.stayBrowse);
  };

  static Future<void> Function(Outing outing, GeoPoint? point) findTaxi = (o, p) async {
    if (p != null) return TravelFind.taxi(cityName: o.city.name, lat: p.latitude, lng: p.longitude);
    await Get.toNamed<void>(AppRoutes.taxiBrowse);
  };

  static Future<void> Function(String tripId) expenses = (id) async => await BuddyNavigation.openExpenses(id);

  static Future<void> Function(String tripId) settleUp = (id) async => await BuddyNavigation.openSettleUp(id);

  static Future<void> Function(String tripId) moneySummary = (id) async => await BuddyNavigation.openMoneySummary(id);

  static Future<void> Function(BuildContext context, OutingKind kind) removeMembersFirst = (c, k) => OutingPageMenu.showRemoveMembersFirst(c, k);

  static Widget Function(OutingPage page, VoidCallback onChanged) joinCta =
      (p, changed) => JoinCta(outing: p.card, viewer: p.viewer, onChanged: changed);

  static Widget Function(Outing outing) lockedPageBanner = (o) => LockedPageBanner(outing: o);

  static Widget Function(Outing outing, VoidCallback onDeleted) lockedPageActions =
      (o, deleted) => LockedPageActions(outing: o, onDeleted: deleted, padding: DS.insets(t: 14));

  static Widget Function(Outing outing, {VoidCallback? onDelete}) lockedCardLine =
      (o, {onDelete}) => LockedCardLine(owner: o.isOwner, kind: o.kind, lockReason: o.lockReason, onDelete: onDelete);

  static Widget Function(Outing outing, String when, {VoidCallback? onDelete, VoidCallback? onTap}) lockedCard =
      (o, when, {onDelete, onTap}) => LockedOutingCard.of(o, when: when, onDelete: onDelete, onTap: onTap);

  static Widget Function() planStateStrip = () => const PlanStateStrip();

  static Widget Function() lockedItemsBanner = () => const LockedItemsBanner();
}
