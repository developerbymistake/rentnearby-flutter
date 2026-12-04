import '../utils/jwt_claims.dart';
import 'storage_service.dart';

/// The one check every push passes before anything is shown, rung or refreshed.
abstract final class PushGate {
  static const String uidKey = 'uid';
  static const String keepKey = 'keep';

  // No expiry test: FCM's TTL covers it and a phone with a wrong clock must not lose pushes.
  static bool allows(Map<String, dynamic> data, String? token) {
    final me = JwtClaims.userId(token);
    if (me == null) return data[keepKey]?.toString() == '1';
    return _same(data[uidKey], me);
  }

  /// Reads the session token fresh; a read that fails twice drops the push.
  static Future<bool> check(Map<String, dynamic> data, {Future<String?> Function()? read}) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        return allows(data, await (read ?? StorageService.readSessionToken)());
      } catch (_) {}
    }
    return false;
  }

  /// A tap on a notification drawn for another account goes nowhere.
  static bool tapAllowed(Map<String, dynamic> data, String? token) {
    if ((data[uidKey]?.toString() ?? '').isEmpty) return true;
    final me = JwtClaims.userId(token);
    return me != null && _same(data[uidKey], me);
  }

  static bool _same(Object? uid, String me) => uid != null && uid.toString().toLowerCase() == me.toLowerCase();
}
