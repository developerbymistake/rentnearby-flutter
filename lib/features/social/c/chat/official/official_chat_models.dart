import '../../../../buddy/shared/buddy_json.dart';

class OfficialMessage {
  const OfficialMessage({
    required this.seq,
    required this.body,
    required this.createdAt,
    this.linkUrl,
    this.isWelcome = false,
  });

  final int seq;
  final String body;
  final String? linkUrl;
  final DateTime? createdAt;
  final bool isWelcome;

  factory OfficialMessage.fromJson(Map<String, dynamic> j) => OfficialMessage(
    seq: BuddyJson.integer(j['seq']),
    body: BuddyJson.str(j['body']),
    linkUrl: BuddyJson.strOrNull(j['linkUrl']),
    createdAt: BuddyJson.time(j['createdAt']),
    isWelcome: BuddyJson.boolean(j['isWelcome']),
  );

  /// First non-empty line: the preview of the Chats row.
  String get firstLine {
    for (final l in body.split('\n')) {
      final t = l.trim();
      if (t.isNotEmpty) return t;
    }
    return '';
  }
}

class OfficialPage {
  const OfficialPage({
    required this.items,
    required this.hasMore,
    required this.lastReadSeq,
    required this.muted,
    required this.maxSeq,
  });

  final List<OfficialMessage> items;
  final bool hasMore;
  final int lastReadSeq;
  final bool muted;
  final int? maxSeq;

  factory OfficialPage.fromJson(Map<String, dynamic> j) => OfficialPage(
    items: BuddyJson.list(
      j['items'],
      OfficialMessage.fromJson,
    ).where((m) => m.seq > 0).toList(),
    hasMore: BuddyJson.boolean(j['hasMore']),
    lastReadSeq: BuddyJson.integer(j['lastReadSeq']),
    muted: BuddyJson.boolean(j['muted']),
    maxSeq: BuddyJson.intOrNull(j['maxSeq']),
  );
}
