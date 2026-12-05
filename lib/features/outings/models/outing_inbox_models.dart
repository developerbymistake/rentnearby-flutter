import '../../buddy/shared/buddy_json.dart';
import 'outing_models.dart';

enum InboxKind { friend, join, invite }

/// `RequestInboxRowDto` (Notifications > Requests tab).
class RequestInboxRow {
  const RequestInboxRow({required this.kind, required this.id, required this.person, this.tripId, this.tripTitle, this.tripKind, this.note, this.createdAt});

  final InboxKind kind;
  final String id;
  final PersonLite person;
  final String? tripId;
  final String? tripTitle;
  final OutingKind? tripKind;
  final String? note;
  final DateTime? createdAt;

  factory RequestInboxRow.fromJson(Map<String, dynamic> j) => RequestInboxRow(
        kind: BuddyJson.pick(j['kind'], {for (final k in InboxKind.values) k.name: k}, InboxKind.friend),
        id: BuddyJson.str(j['id']),
        person: PersonLite.fromJson(BuddyJson.map(j['person'])),
        tripId: BuddyJson.strOrNull(j['tripId']),
        tripTitle: BuddyJson.strOrNull(j['tripTitle']),
        tripKind: j['tripKind'] == null ? null : OutingKind.parse(j['tripKind']),
        note: BuddyJson.strOrNull(j['note']),
        createdAt: BuddyJson.time(j['createdAt']),
      );
}

enum NoticeTab {
  all('all'),
  requests('requests'),
  plans('plans');

  const NoticeTab(this.wire);

  final String wire;
}

/// `NoticeRowDto`; `tripTitle` is null when the caller can no longer see the outing.
class NoticeRow {
  const NoticeRow({required this.id, required this.kind, this.actor, this.tripId, this.tripTitle, this.tripKind, this.placeName, this.createdAt, this.read = false, this.count});

  final String id;
  final String kind;
  final PersonLite? actor;
  final String? tripId;
  final String? tripTitle;
  final String? tripKind;
  /// `FriendPosted` only: the spot, else the city; null when the outing is not visible.
  final String? placeName;
  final DateTime? createdAt;
  final bool read;
  final int? count;

  bool get outingVisible => tripTitle != null;

  factory NoticeRow.fromJson(Map<String, dynamic> j) {
    final a = BuddyJson.mapOrNull(j['actor']);
    return NoticeRow(
      id: BuddyJson.str(j['id']),
      kind: BuddyJson.str(j['kind']),
      actor: a == null ? null : PersonLite.fromJson(a),
      tripId: BuddyJson.strOrNull(j['tripId']),
      tripTitle: BuddyJson.strOrNull(j['tripTitle']),
      tripKind: BuddyJson.strOrNull(j['tripKind']),
      placeName: BuddyJson.strOrNull(j['placeName']),
      createdAt: BuddyJson.time(j['createdAt']),
      read: BuddyJson.boolean(j['read']),
      count: BuddyJson.intOrNull(j['count']),
    );
  }
}

/// `ProfileViewsDto`: a free caller gets times only; Plus gets the person.
class ProfileViewRow {
  const ProfileViewRow({this.viewedAt, this.person});

  final DateTime? viewedAt;
  final PersonLite? person;

  factory ProfileViewRow.fromJson(Map<String, dynamic> j) {
    final p = BuddyJson.mapOrNull(j['person']);
    return ProfileViewRow(viewedAt: BuddyJson.time(j['viewedAt']), person: p == null ? null : PersonLite.fromJson(p));
  }
}

class ProfileViews {
  const ProfileViews({required this.count, required this.plus, this.items = const [], this.nextCursor});

  final int count;
  final bool plus;
  final List<ProfileViewRow> items;
  final String? nextCursor;

  factory ProfileViews.fromJson(Map<String, dynamic> j) => ProfileViews(
        count: BuddyJson.integer(j['count']),
        plus: BuddyJson.boolean(j['plus']),
        items: BuddyJson.list(j['items'], ProfileViewRow.fromJson),
        nextCursor: BuddyJson.strOrNull(j['nextCursor']),
      );
}
