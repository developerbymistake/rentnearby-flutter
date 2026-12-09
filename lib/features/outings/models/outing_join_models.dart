import '../../buddy/shared/buddy_json.dart';
import '../../friends/models/friend_models.dart';
import 'outing_models.dart';

enum JoinResultState { requested, joined }

/// 202 `{state:"requested", requestId, tripId}` or 200 `{state:"joined", tripId}` (join and redeem).
class JoinResult {
  const JoinResult({required this.state, required this.tripId, this.requestId});

  final JoinResultState state;
  final String tripId;
  final String? requestId;

  bool get joined => state == JoinResultState.joined;

  factory JoinResult.fromJson(Map<String, dynamic> j) => JoinResult(
        state: j['state'] == 'joined' ? JoinResultState.joined : JoinResultState.requested,
        tripId: BuddyJson.str(j['tripId']),
        requestId: BuddyJson.strOrNull(j['requestId']),
      );
}

class JoinRequestRow {
  const JoinRequestRow({required this.requestId, required this.person, this.isFriend = false, this.viaLink = false, this.note, this.createdAt});

  final String requestId;
  final PersonLite person;
  final bool isFriend;
  final bool viaLink;
  final String? note;
  final DateTime? createdAt;

  factory JoinRequestRow.fromJson(Map<String, dynamic> j) {
    final note = BuddyJson.strOrNull(j['note'])?.trim();
    return JoinRequestRow(
      requestId: BuddyJson.str(j['requestId']),
      person: PersonLite.fromJson(BuddyJson.map(j['person'])),
      isFriend: BuddyJson.boolean(j['isFriend']),
      viaLink: BuddyJson.boolean(j['viaLink']),
      note: note == null || note.isEmpty ? null : note,
      createdAt: BuddyJson.time(j['createdAt']),
    );
  }
}

enum MemberRole { admin, member }

/// `MemberRowDto`; a co-member in a block with the viewer arrives as "Traveller" with no id and no photo.
class MemberRow {
  const MemberRow({this.userId, required this.name, this.photoUrl, required this.initial, required this.role, this.joinedVia = '', required this.friend, this.homeCity,
    this.verified = false,
  });

  final String? userId;
  final String name;
  final String? photoUrl;
  final String initial;
  final MemberRole role;
  final String joinedVia;
  final FriendState friend;
  final String? homeCity;
  final bool verified;

  bool get isHidden => userId == null;
  bool get isAdmin => role == MemberRole.admin;

  factory MemberRow.fromJson(Map<String, dynamic> j) {
    final id = BuddyJson.strOrNull(j['userId']);
    return MemberRow(
      userId: id == null || id.isEmpty ? null : id,
      name: BuddyJson.str(j['name']),
      photoUrl: BuddyJson.photo(j['photoUrl']),
      initial: BuddyJson.str(j['initial']),
      role: j['role'] == 'admin' ? MemberRole.admin : MemberRole.member,
      joinedVia: BuddyJson.str(j['joinedVia']),
      friend: FriendState.fromJson(BuddyJson.map(j['friend'])),
      homeCity: BuddyJson.strOrNull(j['homeCity']),
      verified: BuddyJson.boolean(j['verified']),
    );
  }
}

class BannedMember {
  const BannedMember({required this.person, this.removedAt});

  final PersonLite person;
  final DateTime? removedAt;

  factory BannedMember.fromJson(Map<String, dynamic> j) =>
      BannedMember(person: PersonLite.fromJson(BuddyJson.map(j['person'])), removedAt: BuddyJson.time(j['removedAt']));
}

enum InviteCandidateState { none, invited, member, requested, cannot }

class InviteCandidate {
  const InviteCandidate({required this.person, required this.state, this.reason});

  final PersonLite person;
  final InviteCandidateState state;
  final String? reason;

  bool get canInvite => state == InviteCandidateState.none;

  factory InviteCandidate.fromJson(Map<String, dynamic> j) => InviteCandidate(
        person: PersonLite.fromJson(BuddyJson.map(j['person'])),
        state: BuddyJson.pick(j['state'], {for (final s in InviteCandidateState.values) s.name: s}, InviteCandidateState.cannot),
        reason: BuddyJson.strOrNull(j['reason']),
      );
}

class OutingInvite {
  const OutingInvite({required this.memberId, required this.outing, required this.invitedBy, this.createdAt});

  final String memberId;
  final Outing outing;
  final PersonLite invitedBy;
  final DateTime? createdAt;

  factory OutingInvite.fromJson(Map<String, dynamic> j) => OutingInvite(
        memberId: BuddyJson.str(j['memberId']),
        outing: Outing.parse(BuddyJson.map(j['outing'])),
        invitedBy: PersonLite.fromJson(BuddyJson.map(j['invitedBy'])),
        createdAt: BuddyJson.time(j['createdAt']),
      );
}

/// `InviteLinkDto`; `url` is used exactly as sent (copy / share), never composed or logged.
class InviteLink {
  const InviteLink({required this.url, this.expiresAt, this.usesLeft = 0});

  final String url;
  final DateTime? expiresAt;
  final int usesLeft;

  static const int codeShown = 6;

  /// V2 display rule: host and path without "https://", first 6 code characters, then an ellipsis.
  String get display {
    final noScheme = url.replaceFirst(RegExp(r'^https?://'), '');
    final hash = noScheme.indexOf('#');
    if (hash < 0) return noScheme;
    final code = noScheme.substring(hash + 1);
    return '${noScheme.substring(0, hash + 1)}${code.length <= codeShown ? code : code.substring(0, codeShown)}…';
  }

  factory InviteLink.fromJson(Map<String, dynamic> j) =>
      InviteLink(url: BuddyJson.str(j['url']), expiresAt: BuddyJson.time(j['expiresAt']), usesLeft: BuddyJson.integer(j['usesLeft']));
}

class InviteOutcome {
  const InviteOutcome({required this.userId, required this.invited});

  final String userId;
  final bool invited;

  static List<InviteOutcome> listOf(Map<String, dynamic> j) =>
      BuddyJson.list(j['results'], (r) => InviteOutcome(userId: BuddyJson.str(r['userId']), invited: r['outcome'] == 'Invited'));
}

enum RedeemMode { join, request }

class InvitePreview {
  const InvitePreview({required this.outing, required this.canRedeem, required this.redeemMode, this.reason, this.about});

  final Outing outing;
  final bool canRedeem;
  final RedeemMode redeemMode;
  final String? reason;

  /// The Details text of frame V3; null when the server sent none.
  final String? about;

  factory InvitePreview.fromJson(Map<String, dynamic> j) => InvitePreview(
        outing: Outing.parse(BuddyJson.map(j['outing'])),
        canRedeem: BuddyJson.boolean(j['canRedeem']),
        redeemMode: j['redeemMode'] == 'request' ? RedeemMode.request : RedeemMode.join,
        reason: BuddyJson.strOrNull(j['reason']),
        about: BuddyJson.strOrNull(j['about']),
      );
}

/// Code from an invite link: only the URL fragment carries it (`/go/p#<code>`).
abstract final class InviteCode {
  static final RegExp _code = RegExp(r'^[A-Za-z0-9_-]{8,64}$');

  static String? fromUri(Uri uri) {
    if (!uri.path.endsWith('/go/p')) return null;
    final c = uri.fragment.trim();
    return _code.hasMatch(c) ? c : null;
  }
}
