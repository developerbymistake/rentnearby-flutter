import 'package:get/get.dart';

import '../../../buddy/shared/buddy_result.dart';
import '../../shared/data/follow_api.dart';
import '../../shared/social_models.dart';
import '../../shared/social_strings.dart';
import '../people/people_controller.dart';

typedef PeopleChunk<T> = ({List<T> items, String? cursor, int total});

/// One paged load into a [PeopleList]: first page replaces, `more` appends, stale answers are dropped.
abstract final class PeoplePaging {
  static Future<R?> load<T, R>(
    PeopleList<T> list,
    Future<BuddyResult<R>> Function(String? cursor) fetch,
    PeopleChunk<T> Function(R value) read, {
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
    if (r case BuddyOk<R>(:final value)) {
      final chunk = read(value);
      if (more) {
        list.items.addAll(chunk.items);
      } else {
        list.items.assignAll(chunk.items);
      }
      list.cursor = chunk.cursor;
      list.total.value = chunk.total;
      list.state.value = ListLoad.ready;
      return value;
    }
    if (!more && reset) list.items.clear();
    if (list.items.isEmpty) list.state.value = r is BuddyOffline ? ListLoad.offline : ListLoad.failed;
    return null;
  }

  static PeopleChunk<PersonRow> rows(PeoplePage p) => (items: p.items, cursor: p.nextCursor, total: p.total);

  static String message(BuddyResult<dynamic> r) => switch (r) {
        BuddyRefused(:final message) => message ?? SocialStrings.failed,
        BuddyOffline() => SocialStrings.offline,
        _ => SocialStrings.failed,
      };

  /// Optimistic removal of one row; returns a restore callback for a failed call.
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
