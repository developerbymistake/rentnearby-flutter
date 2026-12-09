import 'dart:async';

import 'package:get/get.dart';

import '../../buddy/buddy_live.dart';
import '../../buddy/shared/buddy_result.dart';
import '../../face/face_gate.dart';
import '../../explore/models/explore_models.dart' show DistrictRef;
import '../../outings/models/outing_places.dart';
import '../../plan_limits/item_limit_models.dart';
import 'data/social_me_api.dart';
import 'social_models.dart';
import 'social_strings.dart';

class SocialMeController extends GetxController {
  SocialMeController({SocialMeApi api = const SocialMeApi(), DateTime Function() clock = DateTime.now})
      : _api = api,
        _clock = clock;

  static SocialMeController get to => Get.find<SocialMeController>();

  static SocialMeController? get maybe => Get.isRegistered<SocialMeController>() ? Get.find<SocialMeController>() : null;

  static const sharedTripsDebounce = Duration(milliseconds: 600);

  static const showRefreshGap = Duration(seconds: 5);

  final SocialMeApi _api;
  final DateTime Function() _clock;
  DateTime? _answeredAt;
  int _viewsGen = 0;
  int _pushedViews = 0;
  final me = Rxn<SocialMe>();
  final loading = false.obs;
  final failed = false.obs;
  int _gen = 0;
  int _unreadGen = 0;
  ChatUnread? _pushedUnread;
  bool _quietRunning = false;
  Worker? _sharedWorker;
  Timer? _sharedTimer;

  MyProfile? get profile => me.value?.profile;

  SocialCatalogData get catalog => me.value?.catalog ?? SocialCatalogData.empty;

  /// Plans / events / join-request numbers and planState (the limit gate reads only this; unknown never blocks).
  SeekerItemLimits get itemLimits => me.value?.itemLimits ?? SeekerItemLimits.unknown;

  /// `None`, `Checking`, `Review`, `Verified` or `Rejected` from the last `/social/me`.
  String get faceStatus => me.value?.faceStatus ?? 'None';

  bool get faceVerified => me.value?.faceVerified ?? false;

  /// A verification result that arrived by push or from the result screen: the tick follows at once, `/social/me` confirms it.
  void applyFaceStatus(String status) {
    final current = me.value;
    if (current == null || current.faceStatus == status) return;
    me.value = current.copyWith(faceStatus: status);
    FaceGatePending.statusChanged(current.faceStatus, status);
    unawaited(refreshQuiet());
  }

  MeCounts get counts => me.value?.counts ?? MeCounts.zero;

  PlusState get plus => me.value?.plus ?? PlusState.none;

  EventCityRef? get eventCity => me.value?.eventCity;

  DistrictRef? get eventDistrict => me.value?.eventDistrict;

  /// Server clock minus device clock at the last `/social/me`, for countdowns ("available again at").
  Duration serverOffset = Duration.zero;

  DateTime serverNow([DateTime? deviceNow]) => (deviceNow ?? DateTime.now()).toUtc().add(serverOffset);

  /// Seam for APP-6 and SocialLive: one coalesced quiet refetch of `/social/me` (a purchase, a limits hint, a refusal).
  Future<void> invalidate() => refreshQuiet();

  @override
  void onInit() {
    super.onInit();
    _sharedWorker = ever<int>(BuddyLive.sharedTrips, (_) {
      _sharedTimer?.cancel();
      _sharedTimer = Timer(sharedTripsDebounce, refreshQuiet);
    });
    load();
  }

  @override
  void onClose() {
    _sharedWorker?.dispose();
    _sharedTimer?.cancel();
    super.onClose();
  }

  Future<void> load() async {
    final gen = ++_gen;
    final unreadGen = _unreadGen;
    final viewsGen = _viewsGen;
    loading.value = me.value == null;
    final result = await _api.me();
    if (gen != _gen) return;
    loading.value = false;
    if (result case BuddyOk<SocialMe>(:final value)) {
      _set(value, unreadGen, viewsGen);
    } else if (me.value == null) {
      failed.value = true;
    }
  }

  // A hub unread or a views page count that arrived while the request was in flight is newer than its answer.
  void _set(SocialMe value, int unreadGen, int viewsGen) {
    final pushed = _pushedUnread;
    if (unreadGen != _unreadGen && pushed != null) value = value.copyWith(chatUnread: pushed);
    if (viewsGen != _viewsGen) value = value.copyWith(counts: value.counts._withProfileViews(_pushedViews));
    _answeredAt = _clock();
    final at = value.serverNow;
    if (at != null) serverOffset = at.difference(DateTime.now().toUtc());
    final before = faceStatus;
    me.value = value;
    if (value.faceGate == false) FaceGate.learnedOff();
    FaceGatePending.statusChanged(before, value.faceStatus);
    failed.value = false;
  }

  Future<void> refreshQuiet() async {
    if (_quietRunning) return;
    _quietRunning = true;
    try {
      final gen = ++_gen;
      final unreadGen = _unreadGen;
      final viewsGen = _viewsGen;
      final result = await _api.me();
      if (gen != _gen) return;
      loading.value = false;
      if (result case BuddyOk<SocialMe>(:final value)) {
        _set(value, unreadGen, viewsGen);
      } else if (me.value == null) {
        failed.value = true;
      }
    } finally {
      _quietRunning = false;
    }
  }

  Future<void> refreshOnShow() async {
    if (me.value == null) return;
    final at = _answeredAt;
    if (at != null && _clock().difference(at) < showRefreshGap) return;
    await refreshQuiet();
  }

  void applyProfileViews(int n) {
    _viewsGen++;
    _pushedViews = n;
    final current = me.value;
    if (current != null && current.counts.profileViews != n) me.value = current.copyWith(counts: current.counts._withProfileViews(n));
  }

  /// false only when the server said so; unknown (not loaded, older answer) never blocks, the server enforces.
  bool get guidelinesMissing => me.value?.guidelinesAccepted == false;

  Future<String?> acceptGuidelines() async {
    final r = await _api.acceptGuidelines();
    switch (r) {
      case BuddyOk():
        applyGuidelinesAccepted(true);
        return null;
      case BuddyRefused(:final message):
        return message ?? SocialStrings.failed;
      case BuddyOffline():
        return SocialStrings.offline;
      case BuddyFailed():
        return SocialStrings.failed;
    }
  }

  void applyGuidelinesAccepted(bool accepted) {
    final current = me.value;
    if (current == null) return;
    _gen++;
    loading.value = false;
    me.value = current.copyWith(guidelinesAccepted: accepted);
  }

  void applyProfile(MyProfile p) {
    _gen++;
    loading.value = false;
    final current = me.value;
    me.value = current == null ? SocialMe(profile: p) : current.copyWith(profile: p);
  }

  void applyUnread(ChatUnread u) {
    _unreadGen++;
    _pushedUnread = u;
    final current = me.value;
    if (current != null) me.value = current.copyWith(chatUnread: u);
  }

  /// The answer of `POST /social/me/event-city`.
  void applyEventCity(EventCityResult answer) {
    final current = me.value;
    if (current == null) return;
    final city = answer.eventCity;
    final district = answer.district;
    final sameCity = city == null || (city.key == current.eventCity?.key && city.name == current.eventCity?.name);
    if (sameCity && district?.id == current.eventDistrict?.id && district?.name == current.eventDistrict?.name) return;
    me.value = current.withEventPlace(city, district);
  }

  void applyPlusBadge(bool show) {
    final current = me.value;
    if (current != null) me.value = current.copyWith(plus: PlusState(isPlus: current.plus.isPlus, showBadge: show));
  }

  void applyFriendRequests(int n) {
    final current = me.value;
    if (current != null) me.value = current.copyWith(counts: current.counts.withFriendRequests(n));
  }

  void clear() {
    _gen++;
    _unreadGen++;
    _pushedUnread = null;
    _answeredAt = null;
    me.value = null;
    loading.value = false;
    failed.value = false;
  }
}

extension on MeCounts {
  MeCounts _withProfileViews(int n) => MeCounts(
        friends: friends,
        friendRequests: friendRequests,
        joinRequests: joinRequests,
        invites: invites,
        chatUnread: chatUnread,
        profileViews: n,
        joinedPlans: joinedPlans,
        joinedEvents: joinedEvents,
        joinedRides: joinedRides,
      );
}
