import '../../../models/user_model.dart';
import '../../buddy/shared/buddy_json.dart';
import '../../buddy/shared/models/person_models.dart';
import '../../explore/models/explore_models.dart' show DistrictRef;
import '../../friends/models/friend_models.dart';
import '../../outings/models/outing_places.dart';
import '../../plan_limits/item_limit_models.dart';
import 'social_formats.dart';
import 'travel_levels.dart';

class SocialPerson {
  const SocialPerson({required this.userId, required this.name, this.username, this.photoUrl, required this.initial, this.homeCity, this.gender = '', this.completedTrips = 0, this.level = 0,
    this.verified = false,
  });

  final String userId;
  final String name;
  final String? username;
  final String? photoUrl;
  final String initial;
  final String? homeCity;
  final String gender;
  final int completedTrips;
  final int level;

  final bool verified;

  TravelLevel get travelLevel => TravelLevels.at(level);

  String get shortName => SocialFormats.shortName(name);

  BuddyPerson get asBuddyPerson => BuddyPerson(userId: userId, name: name, username: username, initial: initial, photoUrl: photoUrl);

  factory SocialPerson.fromJson(Map<String, dynamic> j) {
    final name = BuddyJson.str(j['name']);
    final initial = BuddyJson.str(j['initial']);
    final done = BuddyJson.integer(j['completedTrips']);
    return SocialPerson(
      userId: BuddyJson.str(j['userId']),
      name: name,
      username: BuddyJson.strOrNull(j['username']),
      photoUrl: BuddyJson.photo(j['photoUrl']),
      initial: initial.isNotEmpty ? initial : (name.trim().isEmpty ? '' : name.trim().substring(0, 1).toUpperCase()),
      homeCity: BuddyJson.strOrNull(j['homeCity']),
      gender: BuddyJson.str(j['gender']),
      completedTrips: done,
      level: TravelLevels.parseLevel(j['level'], done),
      verified: BuddyJson.boolean(j['verified']),
    );
  }
}

class LimitUse {
  const LimitUse({required this.limit, required this.used});

  final int limit;
  final int used;

  int get left => used >= limit ? 0 : limit - used;
  bool get reached => used >= limit;

  static const LimitUse none = LimitUse(limit: 0, used: 0);

  factory LimitUse.fromJson(Map<String, dynamic>? j, {int fallbackLimit = 0}) =>
      j == null ? LimitUse(limit: fallbackLimit, used: 0) : LimitUse(limit: BuddyJson.integer(j['limit'], fallbackLimit), used: BuddyJson.integer(j['used']));
}

class ChatUnread {
  const ChatUnread({required this.people, required this.trips, required this.requests, required this.total,
    this.official = 0,
  });

  final int people;
  final int trips;
  final int requests;
  final int total;
  final int official;

  static const ChatUnread zero = ChatUnread(people: 0, trips: 0, requests: 0, total: 0);

  factory ChatUnread.fromJson(Map<String, dynamic>? j) {
    if (j == null) return zero;
    return ChatUnread(
      people: BuddyJson.integer(j['people']),
      trips: BuddyJson.integer(j['trips']),
      requests: BuddyJson.integer(j['requests']),
      total: BuddyJson.integer(j['total']),
      official: BuddyJson.integer(j['official']),
    );
  }
}

class SocialCatalogData {
  const SocialCatalogData({this.interests = const [], this.skills = const [], this.aboutExamples = const [], this.postChips = const []});

  final List<String> interests;
  final List<String> skills;
  final List<String> aboutExamples;
  final List<String> postChips;

  static const SocialCatalogData empty = SocialCatalogData();

  factory SocialCatalogData.fromJson(Map<String, dynamic>? j) {
    if (j == null) return empty;
    return SocialCatalogData(
      interests: BuddyJson.strings(j['interests']),
      skills: BuddyJson.strings(j['skills']),
      aboutExamples: BuddyJson.strings(j['aboutExamples']),
      postChips: BuddyJson.strings(j['postChips']),
    );
  }
}

class MyProfile {
  const MyProfile({
    required this.userId,
    required this.name,
    this.username,
    this.photoUrl,
    required this.initial,
    required this.gender,
    required this.birthMonth,
    required this.birthYear,
    this.homeCity,
    this.homeState,
    this.about = '',
    this.interests = const [],
    this.skills = const [],
    this.isPrivate = false,
    this.messagePolicy = 'Everyone',
    this.notifyMessages = true,
    this.notifyNearbyTrips = true,
    this.nameChangeAllowedAt,
    this.completedTrips = 0,
    this.level = 0,
    this.notifyFriends = true,
    this.notifyPlanUpdates = true,
    this.notifyProfileViews = true,
    this.languages = const [],
  });

  final String userId;
  final String name;
  final String? username;
  final String? photoUrl;
  final String initial;
  final String gender;
  final int birthMonth;
  final int birthYear;
  final String? homeCity;
  final String? homeState;
  final String about;
  final List<String> interests;
  final List<String> skills;
  final bool isPrivate;
  final String messagePolicy;
  final bool notifyMessages;
  final bool notifyNearbyTrips;
  final DateTime? nameChangeAllowedAt;
  final int completedTrips;
  final int level;
  final bool notifyFriends;
  final bool notifyPlanUpdates;
  final bool notifyProfileViews;

  final List<String> languages;

  TravelLevel get travelLevel => TravelLevels.at(level);

  SocialPerson get person =>
      SocialPerson(userId: userId, name: name, username: username, photoUrl: photoUrl, initial: initial, homeCity: homeCity, completedTrips: completedTrips, level: level);

  bool nameLockedAt(DateTime now) {
    final at = nameChangeAllowedAt;
    return at != null && at.isAfter(now.toUtc());
  }

  MyProfile withNameChangeAllowedAt(DateTime? at) => MyProfile(
        userId: userId,
        name: name,
        username: username,
        photoUrl: photoUrl,
        initial: initial,
        gender: gender,
        birthMonth: birthMonth,
        birthYear: birthYear,
        homeCity: homeCity,
        homeState: homeState,
        about: about,
        interests: interests,
        skills: skills,
        isPrivate: isPrivate,
        messagePolicy: messagePolicy,
        notifyMessages: notifyMessages,
        notifyNearbyTrips: notifyNearbyTrips,
        nameChangeAllowedAt: at,
        completedTrips: completedTrips,
        level: level,
        notifyFriends: notifyFriends,
        notifyPlanUpdates: notifyPlanUpdates,
        notifyProfileViews: notifyProfileViews,
    languages: languages,
  );

  factory MyProfile.fromJson(Map<String, dynamic> j) {
    final c = BuddyJson.map(j['counters']);
    final p = SocialPerson.fromJson(j);
    final done = BuddyJson.integer(j['completedTrips'] ?? c['completedTrips']);
    return MyProfile(
      userId: p.userId,
      name: p.name,
      username: p.username,
      photoUrl: p.photoUrl,
      initial: p.initial,
      gender: BuddyJson.str(j['gender']),
      birthMonth: BuddyJson.integer(j['birthMonth']),
      birthYear: BuddyJson.integer(j['birthYear']),
      homeCity: BuddyJson.strOrNull(j['homeCity']),
      homeState: BuddyJson.strOrNull(j['homeState']),
      about: BuddyJson.str(j['about']),
      interests: BuddyJson.strings(j['interests']),
      skills: BuddyJson.strings(j['skills']),
      isPrivate: BuddyJson.boolean(j['isPrivate']),
      messagePolicy: BuddyJson.str(j['messagePolicy'], 'Everyone'),
      notifyMessages: BuddyJson.boolean(j['notifyMessages'], true),
      notifyNearbyTrips: BuddyJson.boolean(j['notifyNearbyTrips'], true),
      nameChangeAllowedAt: BuddyJson.time(j['nameChangeAllowedAt'] ?? j['nextAllowedAt']),
      completedTrips: done,
      level: TravelLevels.parseLevel(j['level'] ?? c['level'], done),
      notifyFriends: BuddyJson.boolean(j['notifyFriends'], true),
      notifyPlanUpdates: BuddyJson.boolean(j['notifyPlanUpdates'], true),
      notifyProfileViews: BuddyJson.boolean(j['notifyProfileViews'], true),
      languages: BuddyJson.strings(j['languages']),
    );
  }
}

class TravellerProfile {
  const TravellerProfile({
    required this.person,
    this.gender = '',
    this.about = '',
    this.interests = const [],
    this.skills = const [],
    this.canMessage = false,
    this.privateLocked = false,
    this.completedTrips = 0,
    this.level = 0,
    this.friend = FriendState.none,
    this.plus = false,
    this.photos = const [],
    this.verified = false,
    this.languages,
  });

  final SocialPerson person;
  final String gender;
  final String about;
  final List<String> interests;
  final List<String> skills;
  final bool canMessage;
  final bool privateLocked;
  final int completedTrips;
  final int level;
  final FriendState friend;
  final bool plus;
  final List<String> photos;
  final bool verified;

  final List<String>? languages;

  TravelLevel get travelLevel => TravelLevels.at(level);

  TravellerProfile copyWith({FriendState? friend}) => TravellerProfile(
        person: person,
        gender: gender,
        about: about,
        interests: interests,
        skills: skills,
        canMessage: canMessage,
        privateLocked: privateLocked,
        completedTrips: completedTrips,
        level: level,
        friend: friend ?? this.friend,
        plus: plus,
    photos: photos,
    verified: verified,
    languages: languages,
  );

  factory TravellerProfile.fromJson(Map<String, dynamic> j) {
    final c = BuddyJson.map(j['counters']);
    final r = BuddyJson.map(j['relation']);
    final pj = BuddyJson.mapOrNull(j['person']) ?? j;
    final done = BuddyJson.integer(j['completedTrips'] ?? pj['completedTrips'] ?? c['completedTrips']);
    final level = TravelLevels.parseLevel(j['level'] ?? pj['level'] ?? c['level'], done);
    final p = SocialPerson.fromJson(pj);
    return TravellerProfile(
      person: SocialPerson(
          userId: p.userId, name: p.name, username: p.username, photoUrl: p.photoUrl, initial: p.initial, homeCity: p.homeCity, gender: p.gender, completedTrips: done, level: level,
        verified: p.verified,
      ),
      gender: BuddyJson.str(j['gender']),
      about: BuddyJson.str(j['about']),
      interests: BuddyJson.strings(j['interests']),
      skills: BuddyJson.strings(j['skills']),
      canMessage: BuddyJson.boolean(r['canMessage']),
      privateLocked: BuddyJson.boolean(j['privateLocked'] ?? j['privateProfile']),
      completedTrips: done,
      level: level,
      friend: FriendState.fromJson(BuddyJson.map(j['friend'])),
      plus: BuddyJson.boolean(j['plus']),
      photos: [
        for (final e in (j['photos'] is List ? j['photos'] as List : const []))
          if (e is Map) ?BuddyJson.photo(e['url']),
      ],
      verified: BuddyJson.boolean(j['verified']),
      languages: j['languages'] is List
          ? BuddyJson.strings(j['languages'])
          : null,
    );
  }
}

/// `/social/me.counts`.
class MeCounts {
  const MeCounts({
    this.friends = 0,
    this.friendRequests = 0,
    this.joinRequests = 0,
    this.invites = 0,
    this.chatUnread = ChatUnread.zero,
    this.profileViews = 0,
    this.joinedPlans = 0,
    this.joinedEvents = 0,
    this.joinedRides = 0,
  });

  final int friends;
  final int friendRequests;
  final int joinRequests;
  final int invites;
  final ChatUnread chatUnread;
  final int profileViews;

  /// Open plans and events I joined (not created by me); the Trips tile and My Trips row add them to the created ones.
  final int joinedPlans;
  final int joinedEvents;
  final int joinedRides;

  /// The Requests tile and tab: friend + join + invite rows waiting for me.
  int get requestsTotal => friendRequests + joinRequests + invites;

  static const MeCounts zero = MeCounts();

  MeCounts withChatUnread(ChatUnread u) =>
      MeCounts(
          friends: friends,
          friendRequests: friendRequests,
          joinRequests: joinRequests,
          invites: invites,
          chatUnread: u,
          profileViews: profileViews,
          joinedPlans: joinedPlans,
          joinedEvents: joinedEvents,
          joinedRides: joinedRides);

  MeCounts withFriendRequests(int n) =>
      MeCounts(
          friends: friends,
          friendRequests: n < 0 ? 0 : n,
          joinRequests: joinRequests,
          invites: invites,
          chatUnread: chatUnread,
          profileViews: profileViews,
          joinedPlans: joinedPlans,
          joinedEvents: joinedEvents,
          joinedRides: joinedRides);

  factory MeCounts.fromJson(Map<String, dynamic> j) => MeCounts(
        friends: BuddyJson.integer(j['friends']),
        friendRequests: BuddyJson.integer(j['friendRequests']),
        joinRequests: BuddyJson.integer(j['joinRequests']),
        invites: BuddyJson.integer(j['invites']),
        chatUnread: ChatUnread.fromJson(BuddyJson.mapOrNull(j['chatUnread'])),
        profileViews: BuddyJson.integer(j['profileViews']),
        joinedPlans: BuddyJson.integer(j['joinedPlans']),
        joinedEvents: BuddyJson.integer(j['joinedEvents']),
        joinedRides: BuddyJson.integer(j['joinedRides']),
      );
}

/// `/social/me.plus`: entitled, and whether the crown shows on my profile.
class PlusState {
  const PlusState({this.isPlus = false, this.showBadge = false});

  final bool isPlus;
  final bool showBadge;

  static const PlusState none = PlusState();

  factory PlusState.fromJson(Map<String, dynamic>? j) =>
      j == null ? none : PlusState(isPlus: BuddyJson.boolean(j['isPlus']), showBadge: BuddyJson.boolean(j['showBadge']));
}

class SocialMe {
  const SocialMe({
    this.profile,
    this.chatUnread = ChatUnread.zero,
    this.catalog = SocialCatalogData.empty,
    this.guidelinesAccepted,
    this.itemLimits = SeekerItemLimits.unknown,
    this.counts = MeCounts.zero,
    this.plus = PlusState.none,
    this.eventCity,
    this.eventDistrict,
    this.serverNow,
    this.photoCount,
    this.faceStatus = 'None',
    this.faceGate,
  });

  final MyProfile? profile;
  final ChatUnread chatUnread;
  final SocialCatalogData catalog;

  /// null = the server did not say (older answer): never block on it, the server enforces.
  final bool? guidelinesAccepted;

  /// `/social/me.limits` in the plans-and-events shape (the one source for the limit gate).
  final SeekerItemLimits itemLimits;
  final MeCounts counts;
  final PlusState plus;
  final EventCityRef? eventCity;

  final DistrictRef? eventDistrict;
  final DateTime? serverNow;

  final int? photoCount;

  final String faceStatus;

  /// null = the server did not say; the gate sheet then relies on a refusal it has seen.
  final bool? faceGate;

  bool get faceVerified => faceStatus == UserModel.faceVerified;

  /// The stored event city and own district of the server; unlike [copyWith], a null district clears it.
  SocialMe withEventPlace(EventCityRef? city, DistrictRef? district) => SocialMe(
        profile: profile,
        chatUnread: chatUnread,
        catalog: catalog,
        guidelinesAccepted: guidelinesAccepted,
        itemLimits: itemLimits,
        counts: counts,
        plus: plus,
        eventCity: city ?? eventCity,
        eventDistrict: district,
        serverNow: serverNow,
        photoCount: photoCount,
        faceStatus: faceStatus,
        faceGate: faceGate,
      );

  SocialMe copyWith({
    MyProfile? profile,
    ChatUnread? chatUnread,
    bool? guidelinesAccepted,
    SeekerItemLimits? itemLimits,
    MeCounts? counts,
    PlusState? plus,
    EventCityRef? eventCity,
    DistrictRef? eventDistrict,
    String? faceStatus,
  }) =>
      SocialMe(
        profile: profile ?? this.profile,
        chatUnread: chatUnread ?? this.chatUnread,
        catalog: catalog,
        guidelinesAccepted: guidelinesAccepted ?? this.guidelinesAccepted,
        itemLimits: itemLimits ?? this.itemLimits,
        counts: counts ?? (chatUnread == null ? this.counts : this.counts.withChatUnread(chatUnread)),
        plus: plus ?? this.plus,
        eventCity: eventCity ?? this.eventCity,
        eventDistrict: eventDistrict ?? this.eventDistrict,
        serverNow: serverNow,
    photoCount: photoCount,
    faceStatus: faceStatus ?? this.faceStatus,
    faceGate: faceGate,
  );

  factory SocialMe.fromJson(Map<String, dynamic> j) {
    final counts = BuddyJson.map(j['counts']);
    final p = BuddyJson.mapOrNull(j['profile']);
    return SocialMe(
      profile: p == null ? null : MyProfile.fromJson(p),
      chatUnread: ChatUnread.fromJson(BuddyJson.mapOrNull(counts['chatUnread'])),
      catalog: SocialCatalogData.fromJson(BuddyJson.mapOrNull(j['catalog'])),
      itemLimits: SeekerItemLimits.fromJson(BuddyJson.mapOrNull(j['limits'])),
      counts: MeCounts.fromJson(counts),
      plus: PlusState.fromJson(BuddyJson.mapOrNull(j['plus'])),
      eventCity: EventCityRef.fromJson(j['eventCity']),
      eventDistrict: DistrictRef.fromJson(j['eventDistrict']),
      serverNow: BuddyJson.time(j['serverNow']),
      photoCount: j['photoCount'] is num
          ? (j['photoCount'] as num).toInt()
          : null,
      faceStatus: BuddyJson.str(j['faceStatus'], 'None'),
      faceGate: j['faceGate'] is bool ? j['faceGate'] as bool : null,
      guidelinesAccepted: j['guidelinesAccepted'] is bool ? j['guidelinesAccepted'] as bool : (p != null && p['guidelinesAccepted'] is bool ? p['guidelinesAccepted'] as bool : null),
    );
  }
}
