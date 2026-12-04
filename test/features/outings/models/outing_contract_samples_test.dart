import 'dart:convert';
import 'dart:io';

import 'package:bakhli/features/friends/models/friend_models.dart';
import 'package:bakhli/features/outings/models/outing_inbox_models.dart';
import 'package:bakhli/features/outings/models/outing_join_models.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/models/outing_places.dart';
import 'package:bakhli/features/outings/models/outing_requests.dart';
import 'package:bakhli/features/plan_limits/item_limit_models.dart';
import 'package:bakhli/features/social/shared/social_models.dart';
import 'package:flutter_test/flutter_test.dart';

const _dir = 'test/contract_samples/outings';

Map<String, dynamic> _s(String name) => jsonDecode(File('$_dir/$name').readAsStringSync()) as Map<String, dynamic>;

// Every typed RESPONSE sample of build/contract_samples/_index.json has an app parser here (admin feedback is the admin app's).
final Map<String, Object Function(Map<String, dynamic>)> _parsers = {
  'BannedMemberDto': BannedMember.fromJson,
  'DistrictCitiesDto': DistrictCities.fromJson,
  'EventCityDto': EventCityResult.fromJson,
  'FriendItemDto': FriendItem.fromJson,
  'FriendQuotaDto': FriendQuota.fromJson,
  'FriendRequestCreatedDto': FriendRequestCreated.fromJson,
  'FriendStateDto': FriendState.fromJson,
  'OutingPageDto': OutingPage.fromJson,
  'InviteDto': OutingInvite.fromJson,
  'InviteCandidateDto': InviteCandidate.fromJson,
  'InviteLinkDto': InviteLink.fromJson,
  'InvitePreviewDto': InvitePreview.fromJson,
  'JoinRequestRowDto': JoinRequestRow.fromJson,
  'JoinResultDto': JoinResult.fromJson,
  'LimitData': LimitData.fromJson,
  'LockedItemsDto': LockedItems.fromJson,
  'MemberRowDto': MemberRow.fromJson,
  'NearestCityDto': NearestCity.fromJson,
  'NoticeRowDto': NoticeRow.fromJson,
  'OutingCardDto': Outing.parse,
  'OutingPlacesDto': OutingPlaces.fromJson,
  'PersonLiteDto': PersonLite.fromJson,
  'PlanChangedDto': (j) => PlanChanged.fromJson(j)!,
  'ProfileViewsDto': ProfileViews.fromJson,
  'ReceivedFriendRequestDto': ReceivedFriendRequest.fromJson,
  'RequestInboxRowDto': RequestInboxRow.fromJson,
  'SentFriendRequestDto': SentFriendRequest.fromJson,
  'SocialMeDto': SocialMe.fromJson,
  'TravellerProfileDto': TravellerProfile.fromJson,
  'PageDto<OutingCardDto>': (j) => OutingPageOf.fromJson(j, Outing.parse),
};

void main() {
  final index = jsonDecode(File('$_dir/_index.json').readAsStringSync()) as Map<String, dynamic>;
  final typed = Map<String, dynamic>.from(index['typed'] as Map);

  test('every typed response sample has a parser and parses without throwing', () {
    for (final e in typed.entries) {
      final meta = e.value as Map<String, dynamic>;
      if (meta['role'] != 'response') continue;
      final type = meta['type'] as String;
      if (type.startsWith('PageDto<AdminFeedback')) continue;
      final parse = _parsers[type];
      expect(parse, isNotNull, reason: 'no parser for $type (${e.key})');
      expect(() => parse!(_s(e.key)), returnsNormally, reason: e.key);
    }
  });

  test('a card keeps the visibility, the seat maths and the owner-only lock fields', () {
    final owner = Outing.parse(_s('outing_card_owner_locked.json'));
    expect(owner.visibility, OutingVisibility.public);
    expect(owner.isOwner, isTrue);
    expect(owner.locked, isTrue);
    expect(owner.lockReason, ItemLockReason.plan);
    expect(owner.readOnly, isNull);
    expect(owner.goingCount, 3);
    expect(owner.seatsLeft, 4);
    final over = Outing.parse(_s('outing_card_owner_over_limit.json'));
    expect(over.lockReason, ItemLockReason.overLimit);
    final visitor = Outing.parse(_s('outing_card_visitor_read_only.json'));
    expect(visitor.locked, isNull);
    expect(visitor.isReadOnly, isTrue);
  });

  test('when: exact, rough and event time', () {
    expect(Outing.parse(_s('outing_card_owner.json')).when, isA<OutingExact>());
    final rough = Outing.parse(_s('outing_card_rough.json')).when as OutingRough;
    expect(rough.months, 2);
    expect(rough.windowUntil, DateTime(2027, 2, 2));
    final at = Outing.parse(_s('outing_card_event.json')).when as OutingAt;
    expect(at.eventAt, DateTime.utc(2026, 12, 7, 12, 30));
    expect((Outing.parse(_s('outing_card_owner.json')).when as OutingExact).nights, 2);
  });

  test('friends_outing_page.json: a friend of the owner gets one-tap join (RC-4)', () {
    final p = OutingPage.fromJson(_s('friends_outing_page.json'));
    expect(p.card.visibility, OutingVisibility.friends);
    expect(p.viewer.role, OutingViewerRole.visitor);
    expect(p.viewer.canJoin, isTrue);
    expect(p.viewer.canRequest, isFalse);
    expect(p.member, isNull);
  });

  test('owner page carries the member block; invitee and visitor do not', () {
    final owner = OutingPage.fromJson(_s('outing_page_owner.json'));
    expect(owner.isOwner, isTrue);
    expect(owner.waitingRequests, 2);
    expect(owner.member!.chatRoomId, isNotEmpty);
    expect(owner.shareUrl, startsWith('https://developerbymistake.tech/go/o/'));
    final invitee = OutingPage.fromJson(_s('outing_page_invitee.json'));
    expect(invitee.member, isNull);
    expect(invitee.shareUrl, isNull);
    expect(invitee.viewer.inviteMemberId, isNotNull);
    final ask = OutingPage.fromJson(_s('outing_page_visitor_ask_again.json'));
    expect(ask.viewer.notOpenReason, NotOpenReason.askAgainLater);
    expect(ask.viewer.availableAt, isNotNull);
    final full = OutingPage.fromJson(_s('outing_page_visitor_not_open.json'));
    expect(full.viewer.notOpenReason, NotOpenReason.full);
    final requested = OutingPage.fromJson(_s('outing_page_visitor_requested.json'));
    expect(requested.viewer.canCancelRequest, isTrue);
    expect(requested.card.myState, OutingMyState.requested);
    final event = OutingPage.fromJson(_s('outing_page_event_visitor.json'));
    expect(event.place!.name, 'Tallital Boat Club');
    final done = OutingPage.fromJson(_s('outing_page_completed_member.json'));
    expect(done.card.isCompleted, isTrue);
    expect(done.member!.chatOpenUntil, isNotNull);
  });

  test('UIB3-04: the member block carries expenseCount (owner 4, member 0, completed 2); null when absent', () {
    expect(OutingPage.fromJson(_s('outing_page_owner.json')).member!.expenseCount, 4);
    expect(OutingPage.fromJson(_s('outing_page_member.json')).member!.expenseCount, 0);
    expect(OutingPage.fromJson(_s('outing_page_completed_member.json')).member!.expenseCount, 2);
    final member = Map<String, dynamic>.from(_s('outing_page_member.json')['member'] as Map)..remove('expenseCount');
    expect(OutingMemberBlock.fromJson(member).expenseCount, isNull);
  });

  test('UIB3-05: the invite preview carries about (the V3 Details text); null when absent', () {
    for (final name in ['invite_preview.json', 'invite_preview_cannot.json', 'invite_preview_request_mode.json']) {
      final s = _s(name);
      expect(InvitePreview.fromJson(s).about, s['about'], reason: name);
    }
    expect(InvitePreview.fromJson(_s('invite_preview.json')).about, 'Lake walk, cafe hopping and a slow weekend.');
    final withAbout = {..._s('invite_preview.json'), 'about': 'Lake walk, cafe hopping and a slow weekend.'};
    expect(InvitePreview.fromJson(withAbout).about, 'Lake walk, cafe hopping and a slow weekend.');
    final without = Map<String, dynamic>.from(_s('invite_preview.json'))..remove('about');
    expect(InvitePreview.fromJson(without).about, isNull);
  });

  test('join results: 202 requested and 200 joined', () {
    expect(JoinResult.fromJson(_s('join_result_requested.json')).joined, isFalse);
    expect(JoinResult.fromJson(_s('join_result_requested.json')).requestId, isNotNull);
    expect(JoinResult.fromJson(_s('join_result_joined.json')).joined, isTrue);
    expect(JoinResult.fromJson(_s('redeem_requested.json')).joined, isFalse);
  });

  test('member rows: a blocked co-member has no id and no photo', () {
    final b = MemberRow.fromJson(_s('member_row_blocked.json'));
    expect(b.isHidden, isTrue);
    expect(b.photoUrl, isNull);
    expect(MemberRow.fromJson(_s('member_row_admin.json')).isAdmin, isTrue);
    expect(MemberRow.fromJson(_s('member_row.json')).friend.isFriend, isTrue);
  });

  test('invite link display shows the host and 6 code characters, never the full code', () {
    final link = InviteLink.fromJson(_s('invite_link.json'));
    expect(link.display, 'developerbymistake.tech/go/p#3f2b8c\u2026');
    expect(link.usesLeft, 6);
    expect(InviteCode.fromUri(Uri.parse(link.url)), '3f2b8c1e6a7d4e0f9b1c2d3e4f5a6b7c');
    expect(InviteCode.fromUri(Uri.parse('https://developerbymistake.tech/go/o/abc#x')), isNull);
  });

  test('social_me.json: limits, counts, plus, event city and server time', () {
    final me = SocialMe.fromJson(_s('social_me.json'));
    expect(me.itemLimits.plans.limit, 4);
    expect(me.itemLimits.plans.used, 2);
    expect(me.itemLimits.events.paidLimit, 6);
    expect(me.itemLimits.joinRequests.limit, 3);
    expect(me.itemLimits.reached(ItemKind.plan), isFalse);
    expect(me.counts.friends, 12);
    expect(me.counts.friendRequests, 2);
    expect(me.counts.chatUnread.total, 4);
    expect(me.counts.requestsTotal, 3);
    expect(me.plus.isPlus, isFalse);
    expect(me.plus.showBadge, isTrue);
    expect(me.eventCity!.name, 'Nainital');
    expect(me.serverNow, DateTime.utc(2026, 12, 2, 6, 15));
    expect(me.profile!.notifyPlanUpdates, isTrue);
    expect(me.profile!.gender, 'Female');
  });

  test('V-SUB-07: limits parse nearMe and womenOnlyOpen; missing means false', () {
    final sample = SeekerItemLimits.fromJson(Map<String, dynamic>.from(_s('social_me.json')['limits'] as Map));
    expect(sample.nearMe, isFalse);
    expect(sample.womenOnlyOpen, isFalse);
    final on = SeekerItemLimits.fromJson({..._s('social_me.json')['limits'] as Map<String, dynamic>, 'nearMe': true, 'womenOnlyOpen': true});
    expect(on.nearMe, isTrue);
    expect(on.womenOnlyOpen, isTrue);
    final missing = SeekerItemLimits.fromJson({'plans': {'limit': 4, 'used': 0}, 'planState': 'Free'});
    expect(missing.nearMe, isFalse);
    expect(missing.womenOnlyOpen, isFalse);
  });

  test('V-SUB-07: the app sample copy is byte-identical with build/contract_samples', () {
    const build = 'F:/Dhasu/Buddy_resume/trip_simple/build/contract_samples';
    if (!Directory(build).existsSync()) return;
    for (final f in Directory(build).listSync().whereType<File>()) {
      final name = f.uri.pathSegments.last;
      final app = File('$_dir/$name');
      expect(app.existsSync(), isTrue, reason: 'missing app copy of $name');
      expect(app.readAsBytesSync(), f.readAsBytesSync(), reason: name);
    }
  });

  test('traveller profile in the flat friend shape', () {
    final t = TravellerProfile.fromJson(_s('traveller_profile_private.json'));
    expect(t.person.name, 'Kabir Joshi');
    expect(t.privateLocked, isTrue);
    expect(t.friend.state, FriendStateKind.requested);
    expect(TravellerProfile.fromJson(_s('traveller_profile.json')).plus, isTrue);
  });

  test('limit data of a cancelled Plus keeps endsAt and the plan state', () {
    final d = LimitData.fromJson(_s('limit_data_event_cancelled.json'));
    expect(d.kind, ItemKind.event);
    expect(d.reached, isTrue);
    expect(d.endsAt, isNotNull);
    expect(d.planStateWire, 'Cancelled');
  });

  test('profile views: free gets times only, Plus gets people', () {
    expect(ProfileViews.fromJson(_s('profile_views_free.json')).items.first.person, isNull);
    expect(ProfileViews.fromJson(_s('profile_views_plus.json')).items.first.person!.firstName, 'Aman');
  });

  test('a notice whose outing is no longer visible has no title', () {
    expect(NoticeRow.fromJson(_s('notice_row_not_visible.json')).outingVisible, isFalse);
    expect(RequestInboxRow.fromJson(_s('request_inbox_row_invite.json')).tripKind, ItemKind.event);
  });

  group('request bodies equal the samples (no extra member, no isPublic)', () {
    final now = DateTime(2026, 12, 2);
    test('create plan exact', () {
      final body = CreateOutingBody.plan(
        clientTripId: 'ffffffff-ffff-4fff-8fff-ffffffffffff',
        title: 'Nainital with friends',
        about: 'Lake walk, cafe hopping and a slow weekend.',
        seats: 6,
        joinGender: JoinGender.anyone,
        visibility: OutingVisibility.public,
        cityKey: 210000001,
        when: OutingExact(start: DateTime(2026, 12, 12), end: DateTime(2026, 12, 14)),
      ).toJson();
      expect(body, _s('create_plan_exact_request.json'));
      expect(body.containsKey('isPublic'), isFalse);
      expect(now.isBefore(DateTime(2026, 12, 12)), isTrue);
    });

    test('create plan rough', () {
      final body = CreateOutingBody.plan(
        clientTripId: 'ffffffff-ffff-4fff-8fff-ffffffffffff',
        title: 'Spiti in spring',
        about: '',
        seats: 3,
        joinGender: JoinGender.women,
        visibility: OutingVisibility.friends,
        cityKey: 210000003,
        when: const OutingRough(months: 2),
      ).toJson();
      expect(body, _s('create_plan_rough_request.json'));
    });

    test('create event has the same members (eventAt with an offset)', () {
      final sample = _s('create_event_request.json');
      final body = CreateOutingBody.event(
        clientTripId: sample['clientTripId'] as String,
        title: sample['title'] as String,
        about: sample['about'] as String,
        seats: 10,
        joinGender: JoinGender.anyone,
        visibility: OutingVisibility.private,
        eventAt: DateTime.parse(sample['eventAt'] as String),
        cityKey: sample['cityKey'] as int,
        devicePoint: const GeoPoint(latitude: 29.3919, longitude: 79.4542),
      ).toJson();
      expect(body.keys.toSet(), sample.keys.toSet());
      expect(DateTime.parse(body['eventAt'] as String).toUtc(), DateTime.parse(sample['eventAt'] as String).toUtc());
      expect(RegExp(r'[+-]\d\d:\d\d$').hasMatch(body['eventAt'] as String), isTrue);
      expect(body['devicePoint'], sample['devicePoint']);
    });

    test('district cities keep every catalog city, with or without spots', () {
      final d = DistrictCities.fromJson(_s('district_cities.json'));
      expect(d.found, isTrue);
      expect(d.items.map((c) => c.name), ['Nainital', 'Haldwani']);
      expect(d.items.last.isReady, isFalse);
      expect(DistrictCities.fromJson(const {'items': <Object>[]}).found, isFalse);
    });

    test('update, travel, places', () {
      final event = _s('update_event_request.json');
      expect(UpdateOutingBody(version: 2, eventAt: DateTime.parse(event['eventAt'] as String)).toJson().keys.toSet(), event.keys.toSet());
      expect(const UpdateOutingBody(version: 3, title: 'Nainital long weekend', about: 'Now with a boat ride.', seats: 8).toJson(), _s('update_trip_request.json'));
      expect(TravelBody(version: 3, adults: 2, children: 1, when: OutingExact(start: DateTime(2026, 12, 12), end: DateTime(2026, 12, 14))).toJson(),
          _s('travel_exact_request.json'));
      expect(const TravelBody(version: 3, adults: 2, children: 0, when: OutingRough(months: 3)).toJson(), _s('travel_rough_request.json'));
      expect(const TravelBody(version: 2, adults: 4, children: 0).toJson(), _s('travel_event_request.json'));
      expect(const PutPlacesBody(version: 4, places: [(spotId: 'naini-lake', day: 1), (spotId: 'snow-view', day: null)]).toJson(), _s('put_places_request.json'));
    });
  });
}
