import 'dart:convert';
import 'dart:io';

import 'package:bakhli/features/explore/models/explore_models.dart';
import 'package:bakhli/features/outings/data/outing_errors.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/models/outing_requests.dart';
import 'package:bakhli/features/outings/outing_look.dart';
import 'package:bakhli/features/outings/outing_nav.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/features/outings/outing_rules.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/plan_limits/item_limit_models.dart';
import 'package:bakhli/features/plan_limits/item_limit_strings.dart';
import 'package:bakhli/features/social/shared/social_models.dart';
import 'package:bakhli/features/trip/widgets/hub/hub_art.dart';
import 'package:flutter_test/flutter_test.dart';

const _outings = 'test/contract_samples/outings';
const _explore = 'test/features/explore/kit/samples';

Map<String, dynamic> _read(String path) => jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

Map<String, dynamic> _card({String kind = 'ride', Map<String, dynamic>? extra}) => {
      'tripId': 't1',
      'kind': kind,
      'title': 'Sunrise ride',
      'city': {'key': 210000123, 'name': 'Nainital', 'state': 'Uttarakhand'},
      'when': {'mode': 'at', 'eventAt': '2026-12-12T06:00:00+05:30'},
      'seats': 11,
      'seatsLeft': 10,
      'goingCount': 1,
      'joinGender': 'A',
      'visibility': 'public',
      'owner': {'userId': 'u1', 'name': 'Asha', 'initial': 'A'},
      'myState': 'owner',
      'status': 'upcoming',
      'spot': {'spotId': 's-123', 'name': 'Mukteshwar'},
      ...?extra,
    };

void main() {
  group('kind', () {
    test('ride parses from the wire and writes back', () {
      expect(ItemKind.parse('ride'), ItemKind.ride);
      expect(ItemKind.ride.wire, 'ride');
      expect(ItemKind.parse('event'), ItemKind.event);
      expect(ItemKind.parse('plan'), ItemKind.plan);
      expect(ItemKind.parse('something'), ItemKind.plan);
    });

    test('a ride is timed like an event and has a destination like a plan', () {
      expect(ItemKind.ride.isTimed, isTrue);
      expect(ItemKind.ride.hasDestination, isTrue);
      expect(ItemKind.event.isTimed, isTrue);
      expect(ItemKind.event.hasDestination, isFalse);
      expect(ItemKind.plan.isTimed, isFalse);
      expect(ItemKind.plan.hasDestination, isTrue);
    });

    test('rules list the ride kind and the meet numbers of the server sample', () {
      final rules = _read('$_outings/outing_rules.json');
      expect(OutingRules.kinds, ['plan', 'event', 'ride']);
      expect(OutingRules.meetNameMin, rules['meetNameMin']);
      expect(OutingRules.meetNameMax, rules['meetNameMax']);
      expect(OutingRules.meetLandmarkMin, rules['meetLandmarkMin']);
      expect(OutingRules.meetLandmarkMax, rules['meetLandmarkMax']);
    });
  });

  group('limits', () {
    test('social me sample carries the ride limit and joined rides', () {
      final me = SocialMe.fromJson(_read('$_outings/social_me.json'));
      final r = me.itemLimits.of(ItemKind.ride);
      expect(r.freeLimit, 1);
      expect(r.paidLimit, 6);
      expect(identical(me.itemLimits.rides, r), isTrue);
      expect(me.counts.joinedRides, 0);
    });

    test('ride locks count in the total; an old answer without rides reads zero', () {
      final l = SeekerItemLimits.fromJson({
        'plans': {'limit': 4, 'used': 1, 'locked': 1},
        'events': {'limit': 2, 'used': 0, 'locked': 0},
        'rides': {'limit': 1, 'used': 3, 'locked': 2, 'freeLimit': 1, 'paidLimit': 6},
        'joinRequests': {'limit': 5, 'used': 0},
        'planState': 'free',
      });
      expect(l.lockedTotal, 3);
      expect(l.reached(ItemKind.ride), isTrue);
      final old = SeekerItemLimits.fromJson({'plans': {'limit': 4, 'used': 0}, 'events': {'limit': 2, 'used': 0}, 'planState': 'free'});
      expect(old.rides.limit, 0);
      expect(old.rides.locked, 0);
    });

    test('locked items read freeRides and a locked ride', () {
      final li = LockedItems.fromJson(_read('$_outings/locked_items.json'));
      expect(li.freeRides, 1);
      final one = LockedItems.fromJson({
        'items': [
          {'tripId': 't', 'kind': 'ride', 'title': 'x', 'when': {}, 'goingCount': 1},
        ],
      });
      expect(one.count(ItemKind.ride), 1);
    });
  });

  group('limit words', () {
    test('ride words', () {
      expect(ItemLimitStrings.word(ItemKind.ride), 'ride');
      expect(ItemLimitStrings.words(ItemKind.ride), 'rides');
      expect(ItemLimitStrings.aWord(ItemKind.ride), 'a ride');
      expect(ItemLimitStrings.aWord(ItemKind.event), 'an event');
      expect(ItemLimitStrings.rowLine(ItemKind.ride, 'Dec 12'), 'Bike Ride · Dec 12');
      expect(ItemLimitStrings.deleted(ItemKind.ride), 'Bike Ride deleted');
    });

    test('plan and event lines read exactly as before', () {
      expect(ItemLimitStrings.lockedBanner(2, 1), '2 plans and 1 event are locked. Subscribe to unlock or delete them.');
      expect(ItemLimitStrings.lockedBanner(1, 0), '1 plan is locked. Subscribe to unlock or delete them.');
      expect(ItemLimitStrings.lockedBanner(0, 2), '2 events are locked. Subscribe to unlock or delete them.');
      expect(ItemLimitStrings.lockedBannerOverLimit(1, 1), '1 plan and 1 event are locked. Delete a plan or an event to unlock one.');
      expect(ItemLimitStrings.lockedBannerOverLimit(0, 1), '1 event is locked. Delete an event to unlock one.');
      expect(ItemLimitStrings.lockedNote(1, 1), '1 plan and 1 event are locked. Delete them or subscribe again to unlock.');
      expect(ItemLimitStrings.afterEnd('Dec 9', 4, 2),
          'After Dec 9 you go back to 4 plans and 2 events. Extra plans and events get locked until you subscribe again or delete them.');
    });

    test('ride counts join the lines', () {
      expect(ItemLimitStrings.lockedBanner(2, 1, 3), '2 plans, 1 event and 3 rides are locked. Subscribe to unlock or delete them.');
      expect(ItemLimitStrings.lockedBanner(0, 0, 1), '1 ride is locked. Subscribe to unlock or delete them.');
      expect(ItemLimitStrings.lockedBannerOverLimit(1, 0, 1), '1 plan and 1 ride are locked. Delete a plan or a ride to unlock one.');
      expect(ItemLimitStrings.lockedNote(0, 0, 2), '2 rides are locked. Delete them or subscribe again to unlock.');
      expect(ItemLimitStrings.afterEnd('Dec 9', 4, 2, 1),
          'After Dec 9 you go back to 4 plans, 2 events and 1 ride. Extra plans, events and rides get locked until you subscribe again or delete them.');
    });
  });

  group('card and page', () {
    test('a ride card keeps its spot and meet name', () {
      final o = Outing.parse(_card(extra: {'meetName': 'Tallital Boat Club'}));
      expect(o.isRide, isTrue);
      expect(o.isTimed, isTrue);
      expect(o.isEvent, isFalse);
      expect(o.meetName, 'Tallital Boat Club');
      expect(o.spot?.name, 'Mukteshwar');
    });

    test('an event card still drops a spot and has no meet name', () {
      final o = Outing.parse(_card(kind: 'event'));
      expect(o.spot, isNull);
      expect(o.meetName, isNull);
    });

    test('a ride page reads its meet block; a page without it has none', () {
      final p = OutingPage.fromJson({
        ..._card(),
        'viewer': {'role': 'owner'},
        'version': 1,
        'meet': {'name': 'Tallital Boat Club', 'detail': 'Nainital district', 'landmark': 'Boat club gate', 'latitude': 29.38, 'longitude': 79.46},
      });
      expect(p.meet?.name, 'Tallital Boat Club');
      expect(p.meet?.detail, 'Nainital district');
      expect(p.meet?.landmark, 'Boat club gate');
      expect(p.meet?.point.latitude, 29.38);
      final plain = OutingPage.fromJson({..._card(kind: 'plan'), 'viewer': {'role': 'owner'}, 'version': 1});
      expect(plain.meet, isNull);
    });

    test('explore home reads rideSquads; the shipped samples carry an empty list', () {
      expect(ExploreHome.fromJson(_read('$_explore/explore_home.json')).rideSquads, isEmpty);
      expect(ExploreHome.fromJson(_read('$_explore/explore_home_empty.json')).isEmpty, isTrue);
      final h = ExploreHome.fromJson({'rideSquads': [_card()]});
      expect(h.rideSquads.single.isRide, isTrue);
      expect(h.isEmpty, isFalse);
    });
  });

  group('create body', () {
    test('a ride body writes exactly the contract members of the server sample', () {
      final s = _read('$_outings/create_ride_request.json');
      final m = s['meet'] as Map<String, dynamic>;
      final at = DateTime.parse(s['eventAt'] as String);
      final body = CreateOutingBody.ride(
        clientTripId: s['clientTripId'] as String,
        title: s['title'] as String,
        about: s['about'] as String,
        seats: s['seats'] as int,
        joinGender: JoinGender.parse(s['joinGender']),
        visibility: OutingVisibility.parse(s['visibility']),
        cityKey: s['cityKey'] as int,
        spotId: s['spotId'] as String,
        eventAt: at,
        meet: MeetPointBody(
          name: m['name'] as String,
          detail: m['detail'] as String,
          landmark: m['landmark'] as String,
          point: GeoPoint(latitude: (m['latitude'] as num).toDouble(), longitude: (m['longitude'] as num).toDouble()),
        ),
      ).toJson();
      expect(body.keys.toSet(), s.keys.toSet());
      expect(DateTime.parse(body['eventAt'] as String).isAtSameMomentAs(at), isTrue);
      expect({...body}..remove('eventAt'), {...s}..remove('eventAt'));
    });

    test('a blank detail and no spot are left out', () {
      final body = CreateOutingBody.ride(
        clientTripId: 'c',
        title: 't',
        about: 'a',
        seats: 3,
        joinGender: JoinGender.anyone,
        visibility: OutingVisibility.public,
        cityKey: 1,
        eventAt: DateTime(2026, 12, 12, 6),
        meet: const MeetPointBody(name: 'n', detail: '  ', landmark: 'gate', point: GeoPoint(latitude: 29, longitude: 79)),
      ).toJson();
      expect(body.containsKey('spotId'), isFalse);
      expect(body.containsKey('when'), isFalse);
      expect(body.containsKey('devicePoint'), isFalse);
      expect((body['meet'] as Map).containsKey('detail'), isFalse);
    });
  });

  group('look, words and routes', () {
    test('ride art is the hub motorcycle; the ride page, sheets and create flow are plan blue (mock 10, 10b, meet_b, 1-9)', () {
      expect(OutingLook.art(OutingKind.ride), HubArt.motorcycle);
      expect(OutingLook.tone(OutingKind.ride), OutingLook.tone(OutingKind.plan));
      expect(OutingLook.ride, OutingLook.plan);
      expect(OutingLook.tone(OutingKind.ride), isNot(OutingLook.tone(OutingKind.event)));
      expect(OutingLook.tagFill(OutingKind.ride), OutingLook.tagFill(OutingKind.plan));
    });

    test('mock words of SPEC section 6', () {
      const k = OutingKind.ride;
      expect(OutingStrings.createHeader(k), 'Create Bike Ride');
      expect(OutingStrings.createCta(k), 'Create Bike Ride');
      expect(OutingStrings.nameTitle(k), 'Name your Bike Ride');
      expect(OutingStrings.nameSub(k), 'Choose a name your riders will recognise');
      expect(OutingStrings.whoSub(k), 'Choose who this Bike Ride is for');
      expect(OutingStrings.anyoneSubOf(k), 'All riders are welcome');
      expect(OutingStrings.menSubOf(k), 'Only male riders');
      expect(OutingStrings.womenSubOf(k), 'Only female riders');
      expect(OutingStrings.menCannotWomen(k), 'Men cannot create a women-only Bike Ride.');
      expect(OutingStrings.visibilitySub(k), 'Control who can find and join your Bike Ride');
      expect(OutingStrings.publicTitle(k), 'Public Bike Ride');
      expect(OutingStrings.privateTitle(k), 'Private Bike Ride');
      expect(OutingStrings.aboutTitle(k), 'Tell riders about it');
      expect(OutingStrings.writeChipsOf(k), ['Where you meet and your pace', 'What to bring']);
      expect(OutingStrings.tapToAdd(k), 'Tap a line to add it to your Bike Ride.');
      expect(OutingStrings.created(k), 'Bike Ride created!');
      expect(OutingStrings.createdLine(k), 'Now invite your friends and ride together.');
      expect(OutingStrings.openMy(k), 'Open my Bike Ride');
      expect(OutingStrings.feedSubtitle, 'Trips, events & bike rides');
      expect(OutingStrings.chipRides, 'Bike Rides');
    });

    test('plan and event words are unchanged', () {
      expect(OutingStrings.createHeader(OutingKind.plan), 'Create plan');
      expect(OutingStrings.createHeader(OutingKind.event), 'Create event');
      expect(OutingStrings.created(OutingKind.event), 'Event created!');
      expect(OutingStrings.created(OutingKind.plan), 'Plan created!');
      expect(OutingStrings.openMy(OutingKind.plan), 'Open my plan');
      expect(OutingStrings.nameTitle(OutingKind.event), 'Name your event');
      expect(OutingStrings.writeChipsOf(OutingKind.plan), OutingStrings.writeChips);
    });

    test('the rides hub route is traveller only', () {
      expect(OutingRouteNames.ridesHub, '/outing-rides-hub');
      expect(OutingRouteNames.all, contains(OutingRouteNames.ridesHub));
      expect(OutingRouteNames.travellerOnly, contains(OutingRouteNames.ridesHub));
      expect(OutingNav.openHub, isNotNull);
    });

    test('ride error types are in the app table', () {
      expect(OutingErrorTypes.contract, containsAll([OutingErrorTypes.rideLimitReached, OutingErrorTypes.taxiNotForRides]));
      final f = OutingFailure.fromRefusal(type: OutingErrorTypes.rideLimitReached, status: 409);
      expect(f, isA<OutingLimitReached>());
    });
  });
}
