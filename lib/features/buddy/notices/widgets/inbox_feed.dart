import '../../../../models/notification_model.dart';
import '../../../outings/models/outing_inbox_models.dart';
import '../models/notice_models.dart';

sealed class InboxItem {
  const InboxItem();
  DateTime get time;
  String get key;
}

final class OldRowItem extends InboxItem {
  const OldRowItem(this.row);
  final NotificationModel row;

  @override
  DateTime get time => row.createdAt;

  @override
  String get key => 'o:${row.id}';
}

final class NoticeItem extends InboxItem {
  const NoticeItem(this.notice);
  final Notice notice;

  @override
  DateTime get time => InboxFeed.noticeTime(notice);

  @override
  String get key => 'n:${notice.id}';
}

/// A traveller tab row (`NoticeRowDto`, frames N1 / Plans & Events).
final class OutingNoticeItem extends InboxItem {
  const OutingNoticeItem(this.row);
  final NoticeRow row;

  @override
  DateTime get time => row.createdAt ?? InboxFeed._epoch;

  @override
  String get key => 'r:${row.id}';
}

abstract final class InboxFeed {
  static final DateTime _epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

  static DateTime noticeTime(Notice n) => n.updatedAt ?? n.createdAt ?? _epoch;

  /// The traveller All tab: system rows and notice rows, newest first, each list cut where the other still has more pages.
  static List<InboxItem> mergeRows(List<NotificationModel> oldRows, List<NoticeRow> rows, {bool oldHasMore = false, bool rowsHasMore = false}) =>
      _merge([for (final r in oldRows) OldRowItem(r)], [for (final r in rows) OutingNoticeItem(r)], aHasMore: oldHasMore, bHasMore: rowsHasMore);

  static List<InboxItem> _merge(List<InboxItem> a, List<InboxItem> b, {required bool aHasMore, required bool bHasMore}) {
    DateTime? oldestA;
    for (final i in a) {
      if (oldestA == null || i.time.isBefore(oldestA)) oldestA = i.time;
    }
    DateTime? oldestB;
    for (final i in b) {
      if (oldestB == null || i.time.isBefore(oldestB)) oldestB = i.time;
    }
    final left = [for (final i in a) if (!(bHasMore && oldestB != null && i.time.isBefore(oldestB))) i];
    final right = [for (final i in b) if (!(aHasMore && oldestA != null && i.time.isBefore(oldestA))) i];
    final merged = <InboxItem>[];
    var x = 0;
    var y = 0;
    while (x < left.length && y < right.length) {
      merged.add(left[x].time.isBefore(right[y].time) ? right[y++] : left[x++]);
    }
    while (x < left.length) {
      merged.add(left[x++]);
    }
    while (y < right.length) {
      merged.add(right[y++]);
    }
    return merged;
  }

  static List<InboxItem> merge(List<NotificationModel> oldRows, List<Notice> notices, {bool oldHasMore = false, bool noticesHasMore = false}) {
    DateTime? oldestOld;
    for (final r in oldRows) {
      if (oldestOld == null || r.createdAt.isBefore(oldestOld)) oldestOld = r.createdAt;
    }
    DateTime? oldestNotice;
    for (final n in notices) {
      final t = noticeTime(n);
      if (oldestNotice == null || t.isBefore(oldestNotice)) oldestNotice = t;
    }
    final oldItems = <InboxItem>[
      for (final r in oldRows)
        if (!(noticesHasMore && oldestNotice != null && r.createdAt.isBefore(oldestNotice))) OldRowItem(r),
    ];
    final noticeItems = <InboxItem>[
      for (final n in notices)
        if (!(oldHasMore && oldestOld != null && noticeTime(n).isBefore(oldestOld))) NoticeItem(n),
    ];
    final merged = <InboxItem>[];
    var a = 0;
    var b = 0;
    while (a < oldItems.length && b < noticeItems.length) {
      merged.add(oldItems[a].time.isBefore(noticeItems[b].time) ? noticeItems[b++] : oldItems[a++]);
    }
    while (a < oldItems.length) {
      merged.add(oldItems[a++]);
    }
    while (b < noticeItems.length) {
      merged.add(noticeItems[b++]);
    }
    return merged;
  }
}
