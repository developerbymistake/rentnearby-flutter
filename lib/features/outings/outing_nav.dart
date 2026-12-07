import 'package:get/get.dart';

import 'models/outing_models.dart';
import 'outing_route_names.dart';

enum MyOutingsTab {
  mine('mine'),
  joined('joined'),
  past('past');

  const MyOutingsTab(this.wire);

  final String wire;

  static MyOutingsTab parse(Object? raw) => MyOutingsTab.values.firstWhere((t) => t.wire == raw || t == raw, orElse: () => MyOutingsTab.mine);
}

enum TravelPurpose { taxi, stay, edit }

/// The ONE way into the feature's screens (route names only); pushed on the global navigator so the dock is hidden.
abstract final class OutingNav {
  static Future<T?>? openCreate<T>(OutingKind kind) => Get.toNamed<T>(OutingRouteNames.create, arguments: {OutingRouteArgs.kind: kind.wire});

  static Future<T?>? openPage<T>(String tripId, {bool openRequests = false, String? memberId}) => Get.toNamed<T>(
        OutingRouteNames.page,
        arguments: {OutingRouteArgs.tripId: tripId, OutingRouteArgs.openRequests: openRequests, OutingRouteArgs.memberId: ?memberId},
        preventDuplicates: false,
      );

  /// After create: the page replaces the create flow, so Back returns to Trips.
  static Future<T?>? replaceWithPage<T>(String tripId) =>
      Get.offNamed<T>(OutingRouteNames.page, arguments: {OutingRouteArgs.tripId: tripId, OutingRouteArgs.openRequests: false});

  static Future<T?>? openMyOutings<T>({MyOutingsTab tab = MyOutingsTab.mine, OutingKind? kind}) =>
      Get.toNamed<T>(OutingRouteNames.myOutings, arguments: {OutingRouteArgs.tab: tab.wire, OutingRouteArgs.chip: ?kind?.wire});

  static Future<T?>? openHub<T>(OutingKind kind) => Get.toNamed<T>(switch (kind) {
        OutingKind.plan => OutingRouteNames.plansHub,
        OutingKind.event => OutingRouteNames.eventsHub,
        OutingKind.ride => OutingRouteNames.ridesHub,
      });

  static Future<T?>? openPlaces<T>(String tripId, {int? day}) =>
      Get.toNamed<T>(OutingRouteNames.places, arguments: {OutingRouteArgs.tripId: tripId, 'day': ?day});

  static Future<T?>? openDays<T>(String tripId) => Get.toNamed<T>(OutingRouteNames.days, arguments: {OutingRouteArgs.tripId: tripId});

  static Future<T?>? openEdit<T>(String tripId) => Get.toNamed<T>(OutingRouteNames.edit, arguments: {OutingRouteArgs.tripId: tripId});

  static Future<T?>? openFeed<T>({OutingKind? kind}) => Get.toNamed<T>(OutingRouteNames.feed, arguments: {OutingRouteArgs.chip: ?kind?.wire});

  static Future<T?>? openTravelDetails<T>(String tripId, TravelPurpose purpose) =>
      Get.toNamed<T>(OutingRouteNames.travelDetails, arguments: {OutingRouteArgs.tripId: tripId, OutingRouteArgs.purpose: purpose.name});

  static Future<T?>? openInviteFriends<T>(String tripId, {OutingKind kind = OutingKind.plan}) =>
      Get.toNamed<T>(OutingRouteNames.inviteFriends, arguments: {OutingRouteArgs.tripId: tripId, OutingRouteArgs.kind: kind.wire});

  static Future<T?>? openInviteLink<T>(String tripId, {OutingKind kind = OutingKind.plan}) =>
      Get.toNamed<T>(OutingRouteNames.inviteLink, arguments: {OutingRouteArgs.tripId: tripId, OutingRouteArgs.kind: kind.wire});

  /// The invite code travels only in memory (from the link fragment); it is never logged or put in a toast.
  static Future<T?>? openInvitePreview<T>(String code) => Get.toNamed<T>(OutingRouteNames.invitePreview, arguments: {OutingRouteArgs.code: code});

  static Future<T?>? openProfileViews<T>() => Get.toNamed<T>(OutingRouteNames.profileViews);

  static Future<T?>? openFriends<T>() => Get.toNamed<T>(OutingRouteNames.friends);

  static Future<T?>? openFriendRequests<T>() => Get.toNamed<T>(OutingRouteNames.friendRequests);

  /// Reads a route argument map defensively (push, deep link or a screen).
  static Map<String, dynamic> args([Object? raw]) {
    final a = raw ?? Get.arguments;
    return a is Map ? Map<String, dynamic>.from(a) : const {};
  }

  static String? tripIdOf([Object? raw]) {
    final id = args(raw)[OutingRouteArgs.tripId];
    return id is String && id.isNotEmpty ? id : null;
  }
}
