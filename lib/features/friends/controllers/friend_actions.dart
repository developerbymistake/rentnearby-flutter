import 'package:flutter/widgets.dart';

import '../../../config/error_messages.dart';
import '../../../utils/app_toast.dart';
import '../../outings/data/outing_errors.dart';
import '../../social/shared/social_me_controller.dart';
import '../../social/shared/social_strings.dart';
import '../data/friends_api.dart';
import '../friend_state_store.dart';
import '../friends_strings.dart';
import '../models/friend_models.dart';
import '../widgets/friend_limit_sheet.dart';
import 'friend_quota_controller.dart';

/// The friend writes of every screen: optimistic change in [FriendStateStore], rollback on a refusal, one toast.
abstract final class FriendActions {
  static FriendsApi get _api => FriendsApi.instance;

  static FriendStateStore get _store => FriendStateStore.to;

  static Future<bool> send(
    BuildContext context, {
    required String userId,
    required String firstName,
    required String clientRequestId,
    FriendRequestSource source = FriendRequestSource.profile,
    FriendState current = FriendState.none,
  }) async {
    final store = _store;
    if (!store.begin(userId)) return false;
    final before = store.of(userId, current);
    store.set(userId, const FriendState(state: FriendStateKind.requested));
    try {
      final r = await _api.send(userId, clientRequestId: clientRequestId, source: source);
      switch (r) {
        case OutingOk<FriendRequestCreated>(:final value):
          final friends = value.state == FriendStateKind.friends.wire || value.state == 'accepted';
          store.set(userId, FriendState(state: friends ? FriendStateKind.friends : FriendStateKind.requested, requestId: value.requestId));
          if (!friends) FriendQuotaController.to.bumpSent();
          AppToast.success(friends ? FriendsStrings.nowFriends(firstName) : FriendsStrings.requestSent);
          return true;
        case OutingErr<FriendRequestCreated>(:final failure):
          store.set(userId, before);
          if (context.mounted) await refused(context, failure, userId: userId, firstName: firstName);
          return false;
      }
    } finally {
      store.end(userId);
    }
  }

  static Future<bool> withdraw({required String userId, required String requestId}) async {
    final store = _store;
    if (!store.begin(userId)) return false;
    final before = store.of(userId, FriendState(state: FriendStateKind.requested, requestId: requestId));
    store.set(userId, FriendState.none);
    try {
      final r = await _api.cancel(requestId);
      if (r is OutingOk) {
        FriendQuotaController.to.dropWaiting();
        AppToast.success(FriendsStrings.requestWithdrawn);
        return true;
      }
      final failure = r.failureOrNull;
      if (_closed(userId, failure)) {
        FriendQuotaController.to.dropWaiting();
        return true;
      }
      store.set(userId, before);
      _toast(failure, action: ErrorAction.respondRequest);
      return false;
    } finally {
      store.end(userId);
    }
  }

  static Future<bool> accept({required String userId, required String requestId, required String firstName, FriendState? current}) async {
    final store = _store;
    if (!store.begin(userId)) return false;
    final before = store.of(userId, current ?? FriendState(state: FriendStateKind.received, requestId: requestId));
    store.set(userId, const FriendState(state: FriendStateKind.friends));
    try {
      final r = await _api.accept(requestId);
      if (r is OutingOk) {
        _requestsDone();
        AppToast.success(FriendsStrings.nowFriends(firstName));
        return true;
      }
      final failure = r.failureOrNull;
      if (_closed(userId, failure)) {
        _requestsDone();
        return true;
      }
      store.set(userId, before);
      _toast(failure, action: ErrorAction.respondRequest);
      return false;
    } finally {
      store.end(userId);
    }
  }

  static Future<bool> decline({required String userId, required String requestId}) async {
    final store = _store;
    if (!store.begin(userId)) return false;
    final before = store.of(userId, FriendState(state: FriendStateKind.received, requestId: requestId));
    store.set(userId, FriendState.none);
    try {
      final r = await _api.decline(requestId);
      if (r is OutingOk) {
        _requestsDone();
        AppToast.info(FriendsStrings.requestDeclined);
        return true;
      }
      final failure = r.failureOrNull;
      if (_closed(userId, failure)) {
        _requestsDone();
        return true;
      }
      store.set(userId, before);
      _toast(failure, action: ErrorAction.respondRequest);
      return false;
    } finally {
      store.end(userId);
    }
  }

  static Future<bool> remove({required String userId}) async {
    final store = _store;
    if (!store.begin(userId)) return false;
    final before = store.of(userId, const FriendState(state: FriendStateKind.friends));
    store.set(userId, FriendState.none);
    try {
      final r = await _api.remove(userId);
      if (r is OutingOk || r.failureOrNull is OutingNotFound) {
        SocialMeController.maybe?.invalidate();
        AppToast.info(FriendsStrings.removed);
        return true;
      }
      store.set(userId, before);
      _toast(r.failureOrNull);
      return false;
    } finally {
      store.end(userId);
    }
  }

  /// A request that ended elsewhere or is already done: never worded as success.
  static bool _closed(String userId, OutingFailure? f) {
    if (f == null) return false;
    if (f.type == OutingErrorTypes.alreadyFriends) {
      _store.set(userId, const FriendState(state: FriendStateKind.friends));
      AppToast.info(FriendsStrings.alreadyFriends);
      return true;
    }
    if (f is! OutingNotFound && !AppError.of(f).gone) return false;
    _store.set(userId, FriendState.none);
    AppToast.info(ErrorMessages.requestClosed);
    return true;
  }

  static void _requestsDone() {
    final me = SocialMeController.maybe;
    if (me == null) return;
    me.applyFriendRequests(me.counts.friendRequests - 1);
    me.invalidate();
  }

  /// Maps a refused send to the P7 sheet or one toast (FriendLimitSheet for the daily and waiting caps).
  static Future<void> refused(BuildContext context, OutingFailure failure, {required String userId, required String firstName}) async {
    switch (failure) {
      case OutingFriendRefused(:final type, :final data):
        switch (type) {
          case OutingErrorTypes.friendDailyLimit:
            FriendQuotaController.to.applyDailyLimit(data);
            await FriendLimitSheet.showDaily(context, data);
          case OutingErrorTypes.friendWaitingLimit:
            await FriendLimitSheet.showWaiting(context, data);
          case OutingErrorTypes.friendResendCooldown:
            _store.set(userId, FriendState(state: FriendStateKind.cooldown, availableAt: data.availableAt));
            AppToast.info(ErrorMessages.limitLine(failure.waitSeconds));
          case OutingErrorTypes.friendLimit:
            AppToast.error(FriendsStrings.friendCap);
          case OutingErrorTypes.alreadyFriends:
            _store.set(userId, const FriendState(state: FriendStateKind.friends));
            AppToast.info(FriendsStrings.alreadyFriends);
          case OutingErrorTypes.cannotAddNow:
            AppToast.info(FriendsStrings.receiverCap(firstName));
          default:
            _toast(failure);
        }
      case OutingOnHold():
        ErrorMessages.show(failure);
      case OutingNotFound():
        AppToast.error(FriendsStrings.personGone);
      default:
        _toast(failure);
    }
  }

  static void _toast(OutingFailure? f, {ErrorAction action = ErrorAction.general}) {
    if (f == null || f is OutingOffline && !f.slow) {
      AppToast.error(f == null ? SocialStrings.failed : SocialStrings.offline);
      return;
    }
    ErrorMessages.show(f, action: action, fallback: SocialStrings.failed);
  }
}
