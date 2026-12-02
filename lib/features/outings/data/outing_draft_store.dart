import '../../../services/storage_service.dart';
import '../../buddy/shared/buddy_json.dart';
import '../models/outing_models.dart';
import 'outing_cache.dart';

/// Create-flow draft that survives process death (`outing_draft_v1`, key `userId:kind`). The draft JSON is owned by the
/// create flow (it carries its own `clientTripId`, kept across retries); this store only keeps it per user and kind.
class OutingDraftStore {
  OutingDraftStore({OutingBox? box, String? Function()? currentUser})
      : _box = box ?? GetStorageOutingBox(boxName),
        _currentUser = currentUser ?? (() => StorageService.getUser()?.id);

  static const String boxName = 'outing_draft_v1';
  static const Duration maxAge = Duration(days: 7);

  static OutingDraftStore instance = OutingDraftStore();

  final OutingBox _box;
  final String? Function() _currentUser;

  String? _key(OutingKind kind) {
    final u = _currentUser();
    return u == null || u.isEmpty ? null : '$u:${kind.wire}';
  }

  Future<Map<String, dynamic>?> read(OutingKind kind, {DateTime? now}) async {
    final k = _key(kind);
    if (k == null) return null;
    await _box.init();
    final raw = BuddyJson.mapOrNull(_box.read(k));
    if (raw == null) return null;
    final at = BuddyJson.time(raw['savedAt']);
    if (at == null || (now ?? DateTime.now()).toUtc().difference(at) > maxAge) {
      await _box.remove(k);
      return null;
    }
    return BuddyJson.mapOrNull(raw['draft']);
  }

  Future<void> save(OutingKind kind, Map<String, dynamic> draft, {DateTime? now}) async {
    final k = _key(kind);
    if (k == null) return;
    await _box.init();
    await _box.write(k, {'savedAt': (now ?? DateTime.now()).toUtc().toIso8601String(), 'draft': draft});
  }

  Future<void> clear(OutingKind kind) async {
    final k = _key(kind);
    if (k == null) return;
    await _box.init();
    await _box.remove(k);
  }

  /// Logout / role change: every draft of every user on this phone goes.
  Future<void> wipe() async {
    await _box.init();
    for (final k in _box.keys().toList()) {
      await _box.remove(k);
    }
  }
}
