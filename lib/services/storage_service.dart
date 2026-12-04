import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_storage/get_storage.dart';
import '../config/app_constants.dart';
import '../models/user_model.dart';
import '../features/owner_core/data/owner_cache.dart';
import '../features/map_discovery/data/map_pack_service.dart';
import '../features/trip/utils/spot_gallery_cache.dart';
import '../features/trip/utils/trip_spots_cache.dart';
import '../features/trip/map/trip_marker_images.dart';

class StorageService {
  static const _secureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(),
  );
  static final _box = GetStorage();
  static String? _cachedToken;

  static Future<void> init() async {
    _cachedToken = await _secureStorage.read(key: AppConstants.tokenKey);
    pruneStaleChatStackedLines();
  }

  static String? getToken() => _cachedToken;

  /// Straight from secure storage: a long lived background isolate holds a stale cache.
  static Future<String?> readSessionToken() => _secureStorage.read(key: AppConstants.tokenKey);

  static Future<void> saveToken(String token) async {
    _cachedToken = token;
    await _secureStorage.write(key: AppConstants.tokenKey, value: token);
  }

  static Future<void> clearToken() async {
    _cachedToken = null;
    await _secureStorage.delete(key: AppConstants.tokenKey);
  }

  static UserModel? getUser() {
    final data = _box.read(AppConstants.userKey);
    if (data == null) return null;
    return UserModel.fromJson(jsonDecode(data));
  }

  static void saveUser(UserModel user) =>
      _box.write(AppConstants.userKey, jsonEncode(user.toJson()));

  static void clearUser() => _box.remove(AppConstants.userKey);

  static bool get isLoggedIn => _cachedToken != null;

  static Future<void> clearAll() async {
    try {
      await clearToken();
    } catch (_) {}
    clearUser();
    clearFcmToken();
    clearAllChatStackedLines();
    clearAllTripCaches();
    TripSpotsCache.clear(); SpotGalleryCache.clear();
    clearAllOwnerCaches();
    MapPackService.clearAll().ignore();
    TripMarkerImages.clearDisk().ignore();
  }

  static void clearAllOwnerCaches() => OwnerCache.clearAll();

  static void saveTripCache(String tripId, Map<String, dynamic> json) =>
      _box.write('${AppConstants.tripTodayCacheKeyPrefix}$tripId', jsonEncode(json));

  static Map<String, dynamic>? getTripCache(String tripId) =>
      _readJsonMap('${AppConstants.tripTodayCacheKeyPrefix}$tripId');

  static void saveTripResultCache(String tripId, Map<String, dynamic> json) =>
      _box.write('${AppConstants.tripResultCacheKeyPrefix}$tripId', jsonEncode(json));

  static Map<String, dynamic>? getTripResultCache(String tripId) =>
      _readJsonMap('${AppConstants.tripResultCacheKeyPrefix}$tripId');

  static const String _tripListCachePrefix = 'trip_list_cache_';
  static const String _tripSummaryCachePrefix = 'trip_summary_cache_';
  static const String _tripExpensesCachePrefix = 'trip_expenses_cache:';

  static void saveTripListCache(String state, Map<String, dynamic> json) =>
      _box.write('$_tripListCachePrefix$state', jsonEncode(json));

  static Map<String, dynamic>? getTripListCache(String state) => _readJsonMap('$_tripListCachePrefix$state');

  static void saveTripSummaryCache(String tripId, Map<String, dynamic> json) =>
      _box.write('$_tripSummaryCachePrefix$tripId', jsonEncode(json));

  static Map<String, dynamic>? getTripSummaryCache(String tripId) => _readJsonMap('$_tripSummaryCachePrefix$tripId');

  static const String _tripNewDraftKey = 'trip_new_draft';
  static const String _tripPendingPrefix = 'trip_pending_';
  static const String _tripBarHiddenPrefix = 'trip_bar_hidden_';
  static const String _tripMilestonesPrefix = 'trip_milestones_';

  static void saveTripNewDraft(Map<String, dynamic> json) => _box.write(_tripNewDraftKey, jsonEncode(json));

  static Map<String, dynamic>? getTripNewDraft() => _readJsonMap(_tripNewDraftKey);

  static void clearTripNewDraft() => _box.remove(_tripNewDraftKey);

  static void saveTripPending(String tripId, {required Map<String, dynamic> plan, DateTime? baseUpdatedAt}) =>
      _box.write('$_tripPendingPrefix$tripId', jsonEncode({
        'plan': plan,
        'baseUpdatedAt': ?baseUpdatedAt?.toUtc().toIso8601String(),
      }));

  static ({Map<String, dynamic> plan, DateTime? baseUpdatedAt})? getTripPending(String tripId) {
    final json = _readJsonMap('$_tripPendingPrefix$tripId');
    final plan = json?['plan'];
    if (json == null || plan is! Map) return null;
    final base = json['baseUpdatedAt'];
    return (
      plan: Map<String, dynamic>.from(plan),
      baseUpdatedAt: base is String ? DateTime.tryParse(base) : null,
    );
  }

  static void clearTripPending(String tripId) => _box.remove('$_tripPendingPrefix$tripId');



  static void saveTripBarHidden(String tripId, DateTime hiddenAt, {int? needYou}) => _box.write(
      '$_tripBarHiddenPrefix$tripId', jsonEncode({'at': hiddenAt.toUtc().toIso8601String(), 'needYou': ?needYou}));

  static ({DateTime at, int? needYou})? getTripBarHidden(String tripId) {
    final raw = _box.read<String>('$_tripBarHiddenPrefix$tripId');
    if (raw == null) return null;
    final plain = DateTime.tryParse(raw);
    if (plain != null) return (at: plain.toLocal(), needYou: null);
    try {
      final m = jsonDecode(raw);
      if (m is! Map) return null;
      final at = DateTime.tryParse(m['at']?.toString() ?? '');
      final n = m['needYou'];
      return at == null ? null : (at: at.toLocal(), needYou: n is num ? n.toInt() : null);
    } catch (_) {
      return null;
    }
  }

  static void clearTripBarHidden(String tripId) => _box.remove('$_tripBarHiddenPrefix$tripId');

  static List<String> getTripMilestones(String tripId) {
    final raw = _box.read<String>('$_tripMilestonesPrefix$tripId');
    if (raw == null) return const [];
    try {
      final list = jsonDecode(raw);
      return list is List ? list.whereType<String>().toList() : const [];
    } catch (_) {
      return const [];
    }
  }

  static void addTripMilestone(String tripId, String milestone) {
    final current = getTripMilestones(tripId);
    if (current.contains(milestone)) return;
    _box.write('$_tripMilestonesPrefix$tripId', jsonEncode([...current, milestone]));
  }

  static void clearTripCache(String tripId) {
    _box.remove('${AppConstants.tripTodayCacheKeyPrefix}$tripId');
    _box.remove('${AppConstants.tripResultCacheKeyPrefix}$tripId');
    _box.remove('$_tripSummaryCachePrefix$tripId');
    _box.remove('$_tripPendingPrefix$tripId');
    _box.remove('$_tripBarHiddenPrefix$tripId');
    _box.remove('$_tripMilestonesPrefix$tripId');
  }

  static List<Map<String, dynamic>> getTripProblemQueue() {
    final raw = _box.read<String>(AppConstants.tripProblemQueueKey);
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw);
      if (list is! List) return [];
      return list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (_) {
      return [];
    }
  }

  static void saveTripProblemQueue(List<Map<String, dynamic>> items) {
    if (items.isEmpty) {
      _box.remove(AppConstants.tripProblemQueueKey);
    } else {
      _box.write(AppConstants.tripProblemQueueKey, jsonEncode(items));
    }
  }

  static void clearAllTripCaches() {
    final keys = _box.getKeys().whereType<String>().where((k) =>
        k.startsWith(AppConstants.tripTodayCacheKeyPrefix) ||
        k.startsWith(AppConstants.tripResultCacheKeyPrefix) ||
        k.startsWith(_tripListCachePrefix) ||
        k.startsWith(_tripSummaryCachePrefix) ||
        k.startsWith(_tripPendingPrefix) ||
        k.startsWith(_tripBarHiddenPrefix) ||
        k.startsWith(_tripMilestonesPrefix) ||
        k.startsWith(_tripExpensesCachePrefix));
    for (final k in keys.toList()) {
      _box.remove(k);
    }
    _box.remove(AppConstants.tripProblemQueueKey);
    _box.remove(_tripNewDraftKey);
  }

  static Map<String, dynamic>? _readJsonMap(String key) {
    final raw = _box.read<String>(key);
    if (raw == null) return null;
    try {
      final v = jsonDecode(raw);
      return v is Map ? Map<String, dynamic>.from(v) : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveFcmToken(String token) async =>
      _box.write(AppConstants.fcmTokenKey, token);

  static String? getFcmToken() =>
      _box.read<String>(AppConstants.fcmTokenKey);

  static void clearFcmToken() =>
      _box.remove(AppConstants.fcmTokenKey);

  static void saveNotifPromptDismissedAt() =>
      _box.write(AppConstants.notifPromptDismissedKey, DateTime.now().toIso8601String());

  static DateTime? getNotifPromptDismissedAt() {
    final val = _box.read<String>(AppConstants.notifPromptDismissedKey);
    if (val == null) return null;
    return DateTime.tryParse(val);
  }

  static void clearNotifPromptDismissedAt() =>
      _box.remove(AppConstants.notifPromptDismissedKey);

  static const String _permissionAskCountKey = 'notif_permission_asks';
  static const String _permissionAskedAtKey = 'notif_permission_asked_at';

  static int getPermissionAskCount() => _box.read<int>(_permissionAskCountKey) ?? 0;

  static DateTime? getPermissionAskedAt() => DateTime.tryParse(_box.read<String>(_permissionAskedAtKey) ?? '');

  static void savePermissionAsk(int count, DateTime at) {
    _box.write(_permissionAskCountKey, count);
    _box.write(_permissionAskedAtKey, at.toIso8601String());
  }

  static void saveInstallReferrerConsumed() =>
      _box.write(AppConstants.installReferrerConsumedKey, true);

  static bool getInstallReferrerConsumed() =>
      _box.read<bool>(AppConstants.installReferrerConsumedKey) ?? false;

  // Generic pair keyed by data: tour_registry.dart carries the Trips tour key,
  // the welcome intro uses introCarouselSeenKey.
  static bool getTourSeen(String key) => _box.read<bool>(key) ?? false;

  static void saveTourSeen(String key) => _box.write(key, true);

  static int? getSeenTravelLevel(String userId) => _box.read<int>('travel_level_seen_$userId');

  static void saveSeenTravelLevel(String userId, int level) => _box.write('travel_level_seen_$userId', level);

  static void dropLegacyTourKeys() {
    _box.remove('tour_home_seen_v2');
    _box.remove('tour_stays_seen_v1');
  }

  static Future<void> saveSubscribedDistrictTopic(String topic) async =>
      _box.write(AppConstants.subscribedDistrictTopicKey, topic);

  static String? getSubscribedDistrictTopic() =>
      _box.read<String>(AppConstants.subscribedDistrictTopicKey);

  static void clearSubscribedDistrictTopic() =>
      _box.remove(AppConstants.subscribedDistrictTopicKey);

  // ── District-switch feature: cached reference data ─────────────────────────
  // Caches the *reference* lists (all districts, cities per district) so the
  // location picker opens instantly. Never stores the user's manually-picked
  // browsing district/city — that is in-memory only (see LocationController)
  // and is intentionally never persisted here.

  static Future<void> saveDistrictsCache(List<Map<String, dynamic>> items) async {
    await _box.write(AppConstants.districtsCacheKey, items);
    await _box.write('${AppConstants.districtsCacheKey}_savedAt', DateTime.now().toIso8601String());
  }

  static List<Map<String, dynamic>>? getDistrictsCache() {
    final raw = _box.read<List>(AppConstants.districtsCacheKey);
    return raw?.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  static DateTime? getDistrictsCacheSavedAt() {
    final val = _box.read<String>('${AppConstants.districtsCacheKey}_savedAt');
    return val == null ? null : DateTime.tryParse(val);
  }

  static Future<void> saveCitiesCache(String districtId, List<Map<String, dynamic>> items) async {
    final key = '${AppConstants.citiesCacheKeyPrefix}$districtId';
    await _box.write(key, items);
    await _box.write('${key}_savedAt', DateTime.now().toIso8601String());
  }

  static List<Map<String, dynamic>>? getCitiesCache(String districtId) {
    final raw = _box.read<List>('${AppConstants.citiesCacheKeyPrefix}$districtId');
    return raw?.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  static DateTime? getCitiesCacheSavedAt(String districtId) {
    final val = _box.read<String>('${AppConstants.citiesCacheKeyPrefix}${districtId}_savedAt');
    return val == null ? null : DateTime.tryParse(val);
  }

  // ── Trip city catalog ──────────────────────────────────────────────────────

  static Future<void> saveTripCitiesCache(List<Map<String, dynamic>> items, String version) async {
    await _box.write(AppConstants.tripCitiesCacheKey, items);
    await _box.write(AppConstants.tripCitiesCacheVersionKey, version);
    await _box.write(AppConstants.tripCitiesCacheSavedAtKey, DateTime.now().toIso8601String());
  }

  static Future<void> touchTripCitiesCache() =>
      _box.write(AppConstants.tripCitiesCacheSavedAtKey, DateTime.now().toIso8601String());

  static List<Map<String, dynamic>>? getTripCitiesCache() {
    final raw = _box.read<List>(AppConstants.tripCitiesCacheKey);
    return raw?.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  static String? getTripCitiesCacheVersion() => _box.read<String>(AppConstants.tripCitiesCacheVersionKey);

  static DateTime? getTripCitiesCacheSavedAt() {
    final val = _box.read<String>(AppConstants.tripCitiesCacheSavedAtKey);
    return val == null ? null : DateTime.tryParse(val);
  }

  // ── App-tabs cache — see AppConstants.appTabsCacheKey's doc comment ────────

  static void saveAppTabsCache(List<Map<String, dynamic>> items) =>
      _box.write(AppConstants.appTabsCacheKey, items);

  static List<Map<String, dynamic>>? getAppTabsCache() {
    final raw = _box.read<List>(AppConstants.appTabsCacheKey);
    return raw?.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  // ── App version gate — deliberately not cleared by clearAll() ──────────────

  static void saveAppVersionConfig(Map<String, dynamic> json) =>
      _box.write(AppConstants.appVersionCacheKey, jsonEncode(json));

  static Map<String, dynamic>? getAppVersionConfig() => _readJsonMap(AppConstants.appVersionCacheKey);

  static void clearAppVersionConfig() => _box.remove(AppConstants.appVersionCacheKey);

  static void saveSoftUpdateSnooze(Map<String, dynamic> json) =>
      _box.write(AppConstants.softUpdateSnoozeKey, jsonEncode(json));

  static Map<String, dynamic>? getSoftUpdateSnooze() => _readJsonMap(AppConstants.softUpdateSnoozeKey);

  static void clearSoftUpdateSnooze() => _box.remove(AppConstants.softUpdateSnoozeKey);

  // ── Chat notification stacking ──────────────────────────────────────────
  // See AppConstants.chatStackedLinesKeyPrefix — persists recent messages (text + the time
  // each one arrived) per conversation across separate background-isolate invocations of the
  // FCM handler. Each entry is stored as a {'text': String, 'timestamp': int (epoch ms)} map
  // so MessagingStyleInformation can render every stacked line with its own real timestamp
  // instead of stamping all of them with the notification's current display time.

  static Future<void> saveChatStackedLines(
    String conversationId,
    List<Map<String, dynamic>> messages,
  ) async =>
      _box.write('${AppConstants.chatStackedLinesKeyPrefix}$conversationId', messages);

  static List<Map<String, dynamic>> getChatStackedLines(String conversationId) =>
      _box.read<List>('${AppConstants.chatStackedLinesKeyPrefix}$conversationId')
          ?.map((e) => Map<String, dynamic>.from(e as Map))
          .toList() ?? <Map<String, dynamic>>[];

  static void clearChatStackedLines(String conversationId) =>
      _box.remove('${AppConstants.chatStackedLinesKeyPrefix}$conversationId');

  /// Removes every per-conversation stacked-lines buffer, not just one — called on logout so
  /// these don't accumulate indefinitely across the account's lifetime (they're otherwise only
  /// ever pruned by actually opening that specific conversation) and so a stale buffer can't
  /// leak into a notification shown after a different account logs in on the same device.
  static void clearAllChatStackedLines() {
    // Same unconstrained-`getKeys<T>()`-into-chained-generics hazard documented in detail on
    // pruneStaleChatStackedLines below (AOT-only, invisible in debug) — pin T explicitly and use a
    // plain typed loop instead of piping the bare call into `.where()`.
    final prefix = AppConstants.chatStackedLinesKeyPrefix;
    final Iterable rawKeys = _box.getKeys<Iterable>();
    final List<String> keys = [];
    for (final k in rawKeys) {
      if (k is String && k.startsWith(prefix)) keys.add(k);
    }
    for (final key in keys) {
      _box.remove(key);
    }
  }

  /// Bounds the chat-stacked-lines buffers so a long-lived login session cannot accumulate one entry per
  /// distinct conversation forever for conversations that receive pushes but are never opened (the only
  /// other removal paths are opening that conversation, or logout). Two layers: age (a conversation gone
  /// quiet for a week has nothing useful left to stack) and a hard count cap as a backstop. Called once per
  /// cold start from init() -- this is a slow-accumulation problem across app lifetime, not a within-session
  /// one, so a per-launch sweep is enough.
  static void pruneStaleChatStackedLines() {
    final prefix = AppConstants.chatStackedLinesKeyPrefix;

    // GetStorage's `getKeys<T>()` is `T getKeys<T>() => subject.value.keys as T;` — an unconstrained
    // generic with an internal unsafe cast. Call it with no explicit type argument (as a bare
    // `_box.getKeys()` piped straight into `.where()`) and Dart can't find a concrete T from context,
    // so the whole call — and every `.where()`/`.map()`/`.toList()` chained onto it — resolves via
    // dynamic dispatch instead of a statically-known Iterable<String>. That's invisible in debug/JIT,
    // but AOT release compilation reifies the chain's actual result as List<dynamic> regardless of
    // the closures' own return types, so assigning it to a declared List<String> throws instead of
    // silently coercing. Pinning T explicitly to Iterable up front, then building the list with a
    // plain typed loop instead of chained generics, removes every inference step AOT could get wrong.
    final Iterable rawKeys = _box.getKeys<Iterable>();
    final List<String> keys = [];
    for (final k in rawKeys) {
      if (k is String && k.startsWith(prefix)) keys.add(k);
    }
    final List<MapEntry<String, int>> entries = keys.map((key) {
      final messages = _box.read<List>(key) ?? const [];
      final newest = messages.fold<int>(0, (acc, e) {
        final ts = (Map<String, dynamic>.from(e as Map)['timestamp'] as num?)?.toInt() ?? 0;
        return ts > acc ? ts : acc;
      });
      return MapEntry<String, int>(key, newest);
    }).toList();

    final cutoff = DateTime.now().subtract(AppConstants.chatStackedLinesMaxAge).millisecondsSinceEpoch;
    final stale = entries.where((MapEntry<String, int> e) => e.value < cutoff).map((e) => e.key);
    for (final key in stale) {
      _box.remove(key);
    }

    final remaining = entries.where((MapEntry<String, int> e) => e.value >= cutoff).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (remaining.length > AppConstants.chatStackedLinesMaxConversations) {
      for (final e in remaining.skip(AppConstants.chatStackedLinesMaxConversations)) {
        _box.remove(e.key);
      }
    }
  }
}
