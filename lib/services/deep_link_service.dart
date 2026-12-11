import 'dart:async';
import 'dart:io';
import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:play_install_referrer/play_install_referrer.dart';
import '../config/app_routes.dart';
import '../config/app_tabs.dart';
import '../controllers/auth_controller.dart';
import '../controllers/location_controller.dart';
import '../controllers/tab_config_controller.dart';
import '../features/outings/outing_nav.dart';
import '../features/outings/outing_route_names.dart';
import '../features/stay/guest/stay_navigation.dart';
import 'api_service.dart';
import 'storage_service.dart';
import '../widgets/global_location_gates.dart';

/// `type` -> where to resolve a `/go/{type}/{...slugSegments}` payload. `slugSegments` is how
/// many path segments after `type` make up the slug (1, a flat slug).
class _DeepLinkTypeConfig {
  final String bySlugPath;
  final int slugSegments;
  final int tabIndex;

  const _DeepLinkTypeConfig(this.bySlugPath, this.slugSegments, this.tabIndex);
}

const Map<String, _DeepLinkTypeConfig> _deepLinkTypes = {
  's': _DeepLinkTypeConfig('/stays/by-slug', 1, AppTabs.stays),
  't': _DeepLinkTypeConfig('/taxis/by-slug', 1, AppTabs.taxi),
};

/// Receiver for `developerbymistake.tech/go/{type}/{...slugSegments}` smart-link payloads, from
/// two distinct sources:
///
/// 1. **Android App Links** (`AppLinks`, this class's original purpose) — fires while the app
///    is already installed and the OS has verified the domain, whether cold-starting the app
///    or tapping the link while it's already running.
/// 2. **Google Play Install Referrer** (`_consumeInstallReferrer`) — the deferred-deep-link
///    case: a user without the app scans the QR, gets bounced to the Play Store (see backend's
///    `/go/{type}/...` fallback routes, which encode type+slug into the store URL's `referrer`
///    param), installs, and opens the app for the first time. Play hands that referrer string
///    back on this very first launch only — everything downstream (queueing, resolving,
///    navigating) is identical to the App Links path, it just starts from a different capture
///    point.
///
/// A cold-started, freshly-installed user opens straight into `splash_screen.dart`, which
/// routes to `main`/`intro`/`login` purely off session state — none of the listing screens
/// exist in the navigator yet at that point. So a link caught before `MainScreen` has ever
/// mounted this session is cached here (`_pendingType`/`_pendingSlugParts`) instead of resolved
/// immediately, and replayed once `MainScreen.initState()` calls [markMainReady] — which only
/// happens after intro/login have already completed (splash's only route to `main`). A link
/// caught while `MainScreen` has already mounted at least once this session resolves
/// immediately — either a tab switch (visible right away if `MainScreen` is the current screen,
/// or as soon as the user returns to it if something else is pushed on top) or a route push
/// (on top of whatever screen is currently showing). The install-referrer path is only
/// *started* during `init()`, before `runApp()` — its actual plugin call is a platform-channel
/// round-trip that can resolve after `MainScreen` has already mounted and called
/// [markMainReady] (e.g. an already-logged-in cold start, which skips intro/login), so
/// `_consumeInstallReferrer` mirrors `_handleUri`'s own `_mainReady` check rather than assuming
/// it always resolves first.
class DeepLinkService extends GetxService {
  static DeepLinkService get to => Get.find<DeepLinkService>();

  final AppLinks _appLinks = AppLinks();
  StreamSubscription<Uri>? _sub;
  bool _mainReady = false;
  String? _pendingType;
  List<String>? _pendingSlugParts;
  ({String route, String value})? _pendingOuting;

  Future<void> init() async {
    _sub = _appLinks.uriLinkStream.listen(_handleUri, onError: (_) {});

    try {
      final initial = await _appLinks.getInitialLink();
      if (initial != null) _handleUri(initial);
    } catch (_) {}

    await _consumeInstallReferrer();
  }

  @override
  void onClose() {
    _sub?.cancel();
    super.onClose();
  }

  /// Called once from `MainScreen.initState()` (post-frame) — flips the ready flag and
  /// replays anything a `/go/` link (App Link or install referrer) cached before `main` was
  /// ever reached this session.
  void markMainReady() {
    _mainReady = true;
    final type = _pendingType;
    final slugParts = _pendingSlugParts;
    _pendingType = null;
    _pendingSlugParts = null;
    final outing = _pendingOuting;
    _pendingOuting = null;
    if (outing != null) {
      _openOuting(outing);
    } else if (type != null && slugParts != null) {
      unawaited(_resolveAndNavigate(type, slugParts));
    }
  }

  static final RegExp _guid = RegExp(r'^[0-9a-fA-F]{8}-?([0-9a-fA-F]{4}-?){3}[0-9a-fA-F]{12}$');
  static final RegExp _code = RegExp(r'^[0-9a-fA-F]{32}$');

  /// `/go/p#<code>` (invite: opens the preview page, which never redeems) and `/go/o/{tripId}` (share: opens the page).
  /// The code is only kept in memory until main is ready; it is never logged or stored.
  @visibleForTesting
  static ({String route, String value})? outingTarget(Uri uri) {
    final s = uri.pathSegments;
    if (s.length < 2 || s[0] != 'go') return null;
    if (s[1] == 'p' && s.length == 2) {
      final code = uri.fragment.trim();
      return _code.hasMatch(code) ? (route: OutingRouteNames.invitePreview, value: code) : null;
    }
    if (s[1] == 'o' && s.length == 3 && _guid.hasMatch(s[2])) return (route: OutingRouteNames.page, value: s[2]);
    return null;
  }

  @visibleForTesting
  void handleForTest(Uri uri) => _handleUri(uri);

  void _openOuting(({String route, String value}) t) => GlobalLocationGates.afterLock(() => _showOuting(t));

  void _showOuting(({String route, String value}) t) {
    if (!Get.isRegistered<AuthController>() || !Get.find<AuthController>().canOpenRoute(t.route)) return;
    if (t.route == OutingRouteNames.invitePreview) {
      OutingNav.openInvitePreview<void>(t.value);
    } else {
      OutingNav.openPage<void>(t.value);
    }
  }

  void _handleUri(Uri uri) {
    // Only /go/{type}/... is a listing deep link — anything else (incl. plain /app
    // opens, which have no in-app listener at all today and just launch the app normally) is
    // ignored.
    final outing = outingTarget(uri);
    if (outing != null) {
      if (_mainReady) {
        _openOuting(outing);
      } else {
        _pendingOuting = outing;
        _pendingType = null;
        _pendingSlugParts = null;
      }
      return;
    }
    final segments = uri.pathSegments;
    if (segments.length < 2 || segments[0] != 'go') return;
    final type = segments[1];
    final config = _deepLinkTypes[type];
    if (config == null) return;

    final slugParts = segments.skip(2).take(config.slugSegments).toList();
    if (slugParts.length != config.slugSegments || slugParts.any((s) => s.isEmpty)) return;

    if (_mainReady) {
      unawaited(_resolveAndNavigate(type, slugParts));
    } else {
      // Last link wins if more than one arrives before main is reached.
      _pendingOuting = null;
      _pendingType = type;
      _pendingSlugParts = slugParts;
    }
  }

  /// A fresh install's first-ever launch has no App Link intent data (the user tapped the app
  /// icon after installing, not a link) — so this only ever has something to contribute when
  /// `_handleUri` above found nothing. Play returns the same referrer on every future cold
  /// start too (it's tied to the install record, not "first launch"), so the
  /// `StorageService`-backed one-time guard is what stops this from re-navigating to the same
  /// install-time target on every unrelated future open.
  ///
  /// The plugin call below is a real platform-channel round-trip — it can resolve well after
  /// `runApp()` and, on an already-logged-in cold start (splash skips intro/login), even after
  /// `MainScreen` has already mounted and called [markMainReady] once. So unlike the doc
  /// comment on this class used to claim, this path is NOT guaranteed to run before
  /// `_mainReady` flips true — it must handle both cases exactly like `_handleUri` does: resolve
  /// immediately if main is already ready, otherwise queue.
  Future<void> _consumeInstallReferrer() async {
    if (!Platform.isAndroid) return;

    try {
      if (StorageService.getInstallReferrerConsumed()) return;

      final referrerDetails = await PlayInstallReferrer.installReferrer;
      final raw = referrerDetails.installReferrer;
      if (raw == null || raw.isEmpty) {
        // Organic install, no referrer at all — nothing will ever change here, consume once.
        StorageService.saveInstallReferrerConsumed();
        return;
      }

      final params = Uri.splitQueryString(raw);
      final type = params['type'];
      final rawSlug = params['slug'];
      final config = type == null ? null : _deepLinkTypes[type];
      final slugParts = rawSlug == null
          ? const <String>[]
          : rawSlug.split('/').where((s) => s.isNotEmpty).toList();

      if (type == null || type.isEmpty || config == null || slugParts.length != config.slugSegments) {
        // Foreign/ad-attribution referrer with no type+slug of ours — never changes, consume once.
        StorageService.saveInstallReferrerConsumed();
        return;
      }

      if (_mainReady) {
        // MainScreen already mounted and drained the pending slot before this plugin call
        // resolved — resolve directly, exactly like _handleUri does for the same case, instead
        // of writing into a slot nothing will ever drain again.
        StorageService.saveInstallReferrerConsumed();
        unawaited(_resolveAndNavigate(type, slugParts));
      } else if (_pendingType == null && _pendingSlugParts == null && _pendingOuting == null) {
        StorageService.saveInstallReferrerConsumed();
        _pendingType = type;
        _pendingSlugParts = slugParts;
      }
      // else: the pending slot is already occupied by a live App Link caught earlier in this
      // same init() call (or a racing stream event) — defer to it, and deliberately leave the
      // consumed flag unset so this referrer gets an uncontested retry on the next cold start
      // instead of being silently and permanently discarded.
    } catch (_) {
      // Play Services unavailable, no install record, or a plugin-internal failure — leave
      // the consumed flag unset above so this is retried next cold start.
    }
  }

  Future<void> _resolveAndNavigate(String type, List<String> slugParts) async =>
      GlobalLocationGates.afterLock(() => unawaited(_showListing(type, slugParts)));

  Future<void> _showListing(String type, List<String> slugParts) async {
    final config = _deepLinkTypes[type];
    if (config == null) return; // Unknown/future type this build doesn't understand yet.
    if (!TabConfigController.to.isActiveForIndex(config.tabIndex)) return;

    try {
      final res = await ApiService.get('${config.bySlugPath}/${slugParts.join('/')}');
      final data = res['data'];
      if (data is! Map) return;

      if (type == 't') {
        final id = data['id'];
        if (id is! String) return;
        Get.find<AuthController>().openPlace(AppPlace.taxi, detail: true);
        unawaited(Get.toNamed(AppRoutes.taxiDetail, arguments: {'id': id}));
        return;
      }
      if (type != 's') return;

      // Switch to the Stays tab, then push its map so the shared pin is visible.
      Get.find<AuthController>().openPlace(AppPlace.stays, detail: true);
      final lat = (data['latitude'] as num?)?.toDouble();
      final lng = (data['longitude'] as num?)?.toDouble();
      if (lat != null && lng != null) {
        unawaited(_applySearchPin(lat, lng, data['address'] as String?));
      }
      unawaited(StayNavigation.openMap());
    } catch (_) {
      // Unknown/soft-deleted slug (404) or a network failure — nothing to show for a route
      // the user didn't explicitly navigate to inside the app, so fail silently rather than
      // toast on top of whatever screen they land on.
    }
  }

  /// Same searchPinOverride mechanism `LocationController.beginSearchOverride()`
  /// uses for manual location search, so Explore's map is already centered on the shared
  /// listing without the user having to search for it again. Fire-and-forget relative to
  /// navigation above — a failure here must never block opening the listing itself.
  Future<void> _applySearchPin(double lat, double lng, String? address) async {
    if (!Get.isRegistered<LocationController>()) return;
    final loc = Get.find<LocationController>();
    final generation = loc.beginSearchResolve();
    try {
      final ctx = await loc.resolveDistrictAt(lat, lng);
      if (!loc.isCurrentSearchGeneration(generation)) return;
      final nearestCity = ctx.nearestCity;
      if (nearestCity == null) {
        loc.searchResolving.value = false;
        return;
      }
      loc.beginSearchOverride(
        ctx.district,
        nearestCity,
        LatLng(lat, lng),
        address ?? ctx.district.name,
      );
    } catch (_) {
      if (loc.isCurrentSearchGeneration(generation)) loc.searchResolving.value = false;
    }
  }
}
