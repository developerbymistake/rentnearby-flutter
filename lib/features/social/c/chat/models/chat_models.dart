import '../../../../buddy/shared/buddy_json.dart';
import '../../../../outings/models/outing_models.dart';
import '../../../shared/social_models.dart';

abstract final class RoomKind {
  static const String direct = 'D';
  static const String trip = 'T';
}

abstract final class RoomStatus {
  static const String request = 'Request';
  static const String active = 'Active';
  static const String declined = 'Declined';
}

abstract final class RoomLock {
  static const String none = 'none';
  static const String awaitingReply = 'awaitingReply';
  static const String limit = 'limit';
  static const String left = 'left';
  static const String plus = 'plus';
  static const String ownerOnly = 'ownerOnly';
  // The outing is locked, hidden or ended more than 48 h ago: members read, nobody sends.
  static const String readOnly = 'readOnly';
}

/// Why a Left room is locked for me (ChatRoomDto.lockReason); null or unknown reads as left.
abstract final class RoomLockReason {
  static const String left = 'left';
  static const String removed = 'removed';
  static const String closed = 'closed';
}

abstract final class RoomBucket {
  static const String people = 'people';
  static const String trips = 'trips';
  static const String requests = 'requests';
}

/// Day fact of a Free sender's one Direct text: used >= limit locks Direct rooms until [resetsAt] (00:00 IST).
class FreeDirectText {
  const FreeDirectText({required this.limit, required this.used, required this.resetsAt});

  final int limit;
  final int used;
  final DateTime resetsAt;

  bool get spent => used >= limit;

  static FreeDirectText? fromJson(Map<String, dynamic>? j) {
    if (j == null) return null;
    final at = BuddyJson.time(j['resetsAt']);
    if (at == null) return null;
    return FreeDirectText(limit: BuddyJson.integer(j['limit']), used: BuddyJson.integer(j['used']), resetsAt: at);
  }
}

class RoomTrip {
  const RoomTrip({
    required this.tripId,
    required this.title,
    this.memberCount = 0,
    this.photoUrls = const [],
    this.initials = const [],
    this.cityKey = 0,
    this.isOwner = false,
    this.ownerName = '',
    this.onlyOwnerSends = false,
    this.outingKind = OutingKind.plan,
    this.readOnly = false,
  });

  final String tripId;
  final String title;
  final int memberCount;
  final List<String> photoUrls;
  final List<String> initials;
  final int cityKey;
  final bool isOwner;
  final String ownerName;
  final bool onlyOwnerSends;
  final OutingKind outingKind;
  final bool readOnly;

  RoomTrip copyWith({bool? onlyOwnerSends, String? ownerName, bool? readOnly}) => RoomTrip(
        tripId: tripId,
        title: title,
        memberCount: memberCount,
        photoUrls: photoUrls,
        initials: initials,
        cityKey: cityKey,
        isOwner: isOwner,
        ownerName: ownerName ?? this.ownerName,
        onlyOwnerSends: onlyOwnerSends ?? this.onlyOwnerSends,
        outingKind: outingKind,
        readOnly: readOnly ?? this.readOnly,
      );

  factory RoomTrip.fromJson(Map<String, dynamic> j) => RoomTrip(
        tripId: BuddyJson.str(j['tripId']),
        title: BuddyJson.str(j['title']),
        memberCount: BuddyJson.integer(j['memberCount']),
        photoUrls: BuddyJson.strings(j['photoUrls']),
        initials: BuddyJson.strings(j['memberInitials']),
        cityKey: BuddyJson.integer(j['cityKey']),
        isOwner: BuddyJson.boolean(j['isOwner']),
        ownerName: BuddyJson.str(j['ownerName']),
        onlyOwnerSends: BuddyJson.boolean(j['onlyOwnerSends']),
        outingKind: OutingKind.parse(j['outingKind']),
        readOnly: BuddyJson.boolean(j['readOnly']),
      );
}

class ChatRoomModel {
  const ChatRoomModel({
    required this.roomId,
    required this.kind,
    required this.status,
    this.iStarted = false,
    this.peer,
    this.trip,
    this.subtitle,
    this.peerIsFriend = false,
    this.muted = false,
    this.lastSeq = 0,
    this.lastReadSeq = 0,
    this.peerLastReadSeq,
    this.unread = 0,
    this.lastMessageAt,
    this.preview,
    this.canSend = true,
    this.lock = RoomLock.none,
    this.freeText,
    this.lockReason,
  });

  final String roomId;
  final String kind;
  final String status;
  final bool iStarted;
  final SocialPerson? peer;
  final RoomTrip? trip;
  final String? subtitle;
  final bool peerIsFriend;
  final bool muted;
  final int lastSeq;
  final int lastReadSeq;
  final int? peerLastReadSeq;
  final int unread;
  final DateTime? lastMessageAt;
  final String? preview;
  final bool canSend;
  final String lock;
  final FreeDirectText? freeText;
  final String? lockReason;

  bool get isTrip => kind == RoomKind.trip;
  bool get isRequest => status == RoomStatus.request;
  bool get isIncomingRequest => !isTrip && isRequest && !iStarted;
  String get title => isTrip ? (trip?.title ?? '') : (peer?.name ?? '');

  ChatRoomModel copyWith({
    RoomTrip? trip,
    String? status,
    String? lock,
    String? lockReason,
    bool? canSend,
    int? lastSeq,
    int? lastReadSeq,
    int? peerLastReadSeq,
    int? unread,
    DateTime? lastMessageAt,
    String? preview,
    bool? muted,
  }) =>
      ChatRoomModel(
        roomId: roomId,
        kind: kind,
        status: status ?? this.status,
        iStarted: iStarted,
        peer: peer,
        trip: trip ?? this.trip,
        subtitle: subtitle,
        peerIsFriend: peerIsFriend,
        muted: muted ?? this.muted,
        lastSeq: lastSeq ?? this.lastSeq,
        lastReadSeq: lastReadSeq ?? this.lastReadSeq,
        peerLastReadSeq: peerLastReadSeq ?? this.peerLastReadSeq,
        unread: unread ?? this.unread,
        lastMessageAt: lastMessageAt ?? this.lastMessageAt,
        preview: preview ?? this.preview,
        canSend: canSend ?? this.canSend,
        lock: lock ?? this.lock,
        freeText: freeText,
        lockReason: lockReason ?? this.lockReason,
      );

  ChatRoomModel withLockOf(ChatRoomModel o) => ChatRoomModel(
        roomId: roomId,
        kind: kind,
        status: status,
        iStarted: iStarted,
        peer: peer,
        trip: trip,
        subtitle: subtitle,
        peerIsFriend: peerIsFriend,
        muted: muted,
        lastSeq: lastSeq,
        lastReadSeq: lastReadSeq,
        peerLastReadSeq: peerLastReadSeq,
        unread: unread,
        lastMessageAt: lastMessageAt,
        preview: preview,
        canSend: o.canSend,
        lock: o.lock,
        freeText: freeText,
        lockReason: o.lockReason,
      );

  factory ChatRoomModel.fromJson(Map<String, dynamic> j) {
    final peer = BuddyJson.mapOrNull(j['peer']);
    final trip = BuddyJson.mapOrNull(j['trip']);
    return ChatRoomModel(
      roomId: BuddyJson.str(j['roomId']),
      kind: BuddyJson.str(j['kind'], RoomKind.direct) == RoomKind.trip ? RoomKind.trip : RoomKind.direct,
      status: BuddyJson.str(j['status'], RoomStatus.active),
      iStarted: BuddyJson.boolean(j['iStarted']),
      peer: peer == null ? null : SocialPerson.fromJson(peer),
      trip: trip == null ? null : RoomTrip.fromJson(trip),
      subtitle: BuddyJson.strOrNull(j['subtitle']),
      peerIsFriend: BuddyJson.boolean(j['peerIsFriend']),
      muted: BuddyJson.boolean(j['muted']),
      lastSeq: BuddyJson.integer(j['lastSeq']),
      lastReadSeq: BuddyJson.integer(j['lastReadSeq']),
      peerLastReadSeq: BuddyJson.intOrNull(j['peerLastReadSeq']),
      unread: BuddyJson.integer(j['unread']),
      lastMessageAt: BuddyJson.time(j['lastMessageAt']),
      preview: BuddyJson.strOrNull(j['preview']),
      canSend: BuddyJson.boolean(j['canSend'], true),
      lock: BuddyJson.str(j['lock'], RoomLock.none),
      freeText: FreeDirectText.fromJson(BuddyJson.mapOrNull(j['freeText'])),
      lockReason: BuddyJson.strOrNull(j['lockReason']),
    );
  }
}

class ChatMessageModel {
  const ChatMessageModel({
    required this.seq,
    this.senderId,
    this.senderName,
    required this.text,
    this.masked = false,
    this.system,
    this.createdAt,
    this.expiresAt,
    this.clientMessageId,
    this.sending = false,
    this.failed = false,
  });

  final int seq;
  final String? senderId;
  final String? senderName;
  final String text;
  final bool masked;
  final String? system;
  final DateTime? createdAt;
  final DateTime? expiresAt;
  final String? clientMessageId;
  final bool sending;
  final bool failed;

  static const String joined = 'joined';
  static const String left = 'left';
  static const String sendMode = 'sendmode';

  bool get isSystem => system != null;
  bool get isLocal => seq <= 0;

  ChatMessageModel copyWith({bool? sending, bool? failed}) => ChatMessageModel(
        seq: seq,
        senderId: senderId,
        senderName: senderName,
        text: text,
        masked: masked,
        system: system,
        createdAt: createdAt,
        expiresAt: expiresAt,
        clientMessageId: clientMessageId,
        sending: sending ?? this.sending,
        failed: failed ?? this.failed,
      );

  factory ChatMessageModel.fromJson(Map<String, dynamic> j) {
    final system = BuddyJson.strOrNull(j['system']);
    return ChatMessageModel(
      seq: BuddyJson.integer(j['seq']),
      senderId: BuddyJson.strOrNull(j['senderId']),
      senderName: BuddyJson.strOrNull(j['senderName']),
      text: BuddyJson.str(j['text']),
      masked: BuddyJson.boolean(j['masked']),
      system: system == joined || system == left || system == sendMode ? system : null,
      createdAt: BuddyJson.time(j['createdAt']),
      expiresAt: BuddyJson.time(j['expiresAt']),
      clientMessageId: BuddyJson.strOrNull(j['clientMessageId']),
    );
  }
}

class RoomsPage {
  const RoomsPage({required this.items, this.nextCursor, this.unread = ChatUnread.zero, this.raw});

  final List<ChatRoomModel> items;
  final List<Map<String, dynamic>>? raw;
  final String? nextCursor;
  final ChatUnread unread;

  factory RoomsPage.fromJson(Map<String, dynamic> j) => RoomsPage(
        items: BuddyJson.list(j['items'], ChatRoomModel.fromJson),
        nextCursor: BuddyJson.strOrNull(j['nextCursor']),
        unread: ChatUnread.fromJson(BuddyJson.mapOrNull(j['unread'])),
        raw: j['items'] is List ? [for (final m in j['items'] as List) if (m is Map<String, dynamic>) m] : null,
      );
}

class ChatPreflight {
  const ChatPreflight({this.room, required this.peer, this.canMessage = false, this.lock = RoomLock.none, this.newChats = LimitUse.none, this.isFree = false, this.freeText});

  final ChatRoomModel? room;
  final SocialPerson peer;
  final bool canMessage;
  final String lock;
  final LimitUse newChats;
  final bool isFree;
  final FreeDirectText? freeText;

  factory ChatPreflight.fromJson(Map<String, dynamic> j) {
    final room = BuddyJson.mapOrNull(j['room']);
    return ChatPreflight(
      room: room == null ? null : ChatRoomModel.fromJson(room),
      peer: SocialPerson.fromJson(BuddyJson.map(j['peer'])),
      canMessage: BuddyJson.boolean(j['canMessage']),
      lock: BuddyJson.str(j['lock'], RoomLock.none),
      newChats: LimitUse.fromJson(BuddyJson.mapOrNull(j['newChats'])),
      isFree: BuddyJson.boolean(j['isFree']),
      freeText: FreeDirectText.fromJson(BuddyJson.mapOrNull(j['freeText'])),
    );
  }
}

class StartedChat {
  const StartedChat({required this.room, required this.message});

  final ChatRoomModel room;
  final ChatMessageModel message;

  factory StartedChat.fromJson(Map<String, dynamic> j) => StartedChat(
        room: ChatRoomModel.fromJson(BuddyJson.map(j['room'])),
        message: ChatMessageModel.fromJson(BuddyJson.map(j['message'])),
      );
}

class MessagesPage {
  const MessagesPage({required this.items, this.lastSeq = 0, this.peerLastReadSeq, this.serverNow});

  final List<ChatMessageModel> items;
  final int lastSeq;
  final int? peerLastReadSeq;
  final DateTime? serverNow;

  factory MessagesPage.fromJson(Map<String, dynamic> j) => MessagesPage(
        items: BuddyJson.list(j['items'], ChatMessageModel.fromJson),
        lastSeq: BuddyJson.integer(j['lastSeq']),
        peerLastReadSeq: BuddyJson.intOrNull(j['peerLastReadSeq']),
        serverNow: BuddyJson.time(j['serverNow']),
      );
}
