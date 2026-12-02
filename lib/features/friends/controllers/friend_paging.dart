import 'package:get/get.dart';

import '../../outings/data/outing_errors.dart';
import '../../outings/models/outing_models.dart';
import '../widgets/friend_list_parts.dart';

/// One keyset-paged load into a [PeopleList]: the first page replaces, `more` appends, stale answers are dropped.
abstract final class FriendPaging {
  static Future<OutingPageOf<T>?> load<T>(
    PeopleList<T> list,
    Future<OutingResult<OutingPageOf<T>>> Function(String? cursor) fetch, {
    bool more = false,
    bool reset = false,
  }) async {
    if (more && (!list.hasMore || list.loadingMore.value)) return null;
    final gen = more ? list.gen : ++list.gen;
    if (more) {
      list.loadingMore.value = true;
    } else if (list.items.isEmpty || reset) {
      list.state.value = ListLoad.loading;
    }
    final r = await fetch(more ? list.cursor : null);
    if (gen != list.gen) return null;
    list.loadingMore.value = false;
    if (r case OutingOk<OutingPageOf<T>>(:final value)) {
      if (more) {
        list.items.addAll(value.items);
      } else {
        list.items.assignAll(value.items);
      }
      list.cursor = value.nextCursor;
      list.total.value = value.count ?? list.items.length;
      list.state.value = ListLoad.ready;
      return value;
    }
    if (!more && reset) list.items.clear();
    if (list.items.isEmpty) list.state.value = r.failureOrNull is OutingOffline ? ListLoad.offline : ListLoad.failed;
    return null;
  }

  /// Optimistic removal of one row; returns the restore callback for a failed call.
  static void Function() removeRow<T>(PeopleList<T> list, bool Function(T) match) {
    final i = list.items.indexWhere(match);
    if (i < 0) return () {};
    final row = list.items.removeAt(i);
    list.total.value = list.total.value > 0 ? list.total.value - 1 : 0;
    return () {
      list.items.insert(i.clamp(0, list.items.length), row);
      list.total.value++;
    };
  }
}
