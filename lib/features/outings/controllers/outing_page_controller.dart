import 'dart:async';

import 'package:get/get.dart';

import '../../../services/hub_link.dart';
import '../../buddy/buddy_live.dart';
import '../../social/shared/social_live.dart';
import '../data/outing_errors.dart';
import '../data/outing_repository.dart';
import '../models/outing_models.dart';

enum OutingPageLoad { loading, ready, notFound, offline, failed }

/// One plan or event page (every role, both kinds). Tag = tripId so the join CTA and the sheets find it; the page
/// screens that show the same outing share it through [acquire] / [release].
class OutingPageController extends GetxController {
  OutingPageController({required this.tripId, OutingRepository? repository, HubLink? hub})
      : _repo = repository ?? OutingRepository.instance,
        _hub = hub ?? HubLink.instance;

  final String tripId;
  final OutingRepository _repo;
  final HubLink _hub;

  final state = OutingPageLoad.loading.obs;
  final page = Rxn<OutingPage>();

  /// X2: the page shows the copy saved on this phone because the network failed.
  final offlineCopy = false.obs;

  /// X1 variant: the viewer was a member of this outing when it was last seen and now gets a 404.
  final removed = false.obs;

  int _gen = 0;
  int _holders = 0;
  bool _visible = true;
  bool _dirty = false;
  bool _watching = false;
  final _workers = <Worker>[];

  static String tagOf(String tripId) => 'outing-page-$tripId';

  static OutingPageController? of(String tripId) =>
      Get.isRegistered<OutingPageController>(tag: tagOf(tripId)) ? Get.find<OutingPageController>(tag: tagOf(tripId)) : null;

  static OutingPageController acquire(String tripId, {OutingPageController Function()? create}) {
    final c = of(tripId) ?? Get.put<OutingPageController>(create?.call() ?? OutingPageController(tripId: tripId), tag: tagOf(tripId));
    c._holders++;
    return c;
  }

  static void release(String tripId) {
    final c = of(tripId);
    if (c == null) return;
    c._holders--;
    if (c._holders <= 0) Get.delete<OutingPageController>(tag: tagOf(tripId));
  }

  Outing? get card => page.value?.card;

  bool get _member {
    final r = page.value?.viewer.role;
    return r == OutingViewerRole.owner || r == OutingViewerRole.member;
  }

  @override
  void onInit() {
    super.onInit();
    for (final scope in const [PlanScopes.page, PlanScopes.members, PlanScopes.requests]) {
      _workers.add(ever<int>(SocialLive.trip(tripId, scope), (_) => _hint()));
    }
    _workers.add(ever<int>(BuddyLive.expenses(tripId), (_) => _hint()));
    _hub.addConnectedListener(_rewatch);
    _hub.addRevalidateListener(_revalidate);
  }

  @override
  void onClose() {
    for (final w in _workers) {
      w.dispose();
    }
    _hub.removeConnectedListener(_rewatch);
    _hub.removeRevalidateListener(_revalidate);
    if (_watching) unawaited(_hub.invoke('UnwatchOuting', [tripId]));
    super.onClose();
  }

  /// The screen tells the controller when a route covers it; hints that arrive while covered run once on return.
  void setVisible(bool visible) {
    if (_visible == visible) return;
    _visible = visible;
    if (visible && _dirty) {
      _dirty = false;
      load(force: true);
    }
  }

  void _hint() {
    if (!_visible) {
      _dirty = true;
      return;
    }
    load(force: true);
  }

  void _revalidate() {
    if (_visible) load(force: true);
  }

  Future<void> _rewatch() async {
    if (_watching) await _hub.invoke('WatchOuting', [tripId]);
  }

  void _syncWatch() {
    final want = _member && state.value == OutingPageLoad.ready;
    if (want == _watching) return;
    _watching = want;
    unawaited(_hub.invoke(want ? 'WatchOuting' : 'UnwatchOuting', [tripId]));
  }

  /// First paint from the phone copy (instant), then the server answer (ETag); a hint or pull forces a fresh read.
  Future<void> load({bool force = false}) async {
    final gen = ++_gen;
    OutingPage? cached;
    if (page.value == null) {
      cached = await _repo.cachedPage(tripId);
      if (gen != _gen) return;
      if (cached != null) {
        page.value = cached;
        state.value = OutingPageLoad.ready;
      }
    }
    final r = await _repo.page(tripId, force: force);
    if (gen != _gen) return;
    switch (r) {
      case OutingOk<OutingPage>(:final value):
        page.value = value;
        offlineCopy.value = false;
        removed.value = false;
        state.value = OutingPageLoad.ready;
      case OutingErr<OutingPage>(:final failure):
        _fail(failure, cached ?? page.value);
    }
    _syncWatch();
  }

  void _fail(OutingFailure f, OutingPage? before) {
    if (f is OutingNotFound) {
      removed.value = before?.viewer.role == OutingViewerRole.member;
      page.value = null;
      offlineCopy.value = false;
      state.value = OutingPageLoad.notFound;
      SocialLive.forgetTrip(tripId);
      return;
    }
    if (page.value != null) {
      offlineCopy.value = f is OutingOffline;
      state.value = OutingPageLoad.ready;
      return;
    }
    state.value = f is OutingOffline ? OutingPageLoad.offline : OutingPageLoad.failed;
  }

  /// After the join CTA or the menu changed something on the server.
  void changed() {
    _dirty = false;
    load(force: true);
  }
}
