import 'dart:convert';
import 'dart:io';

import 'package:bakhli/features/explore/models/explore_models.dart';
import 'package:bakhli/features/explore/next_up/next_up_models.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:flutter_test/flutter_test.dart';

const _dir = 'test/features/explore/kit/samples';

Map<String, dynamic> _s(String name) => jsonDecode(File('$_dir/$name').readAsStringSync()) as Map<String, dynamic>;

// Every typed sample of build/contract_samples/explore/_index.json has an app parser here.
final Map<String, Object Function(Map<String, dynamic>)> _parsers = {
  'PersonCardDto': PersonCard.fromJson,
  'ExploreHomeDto': ExploreHome.fromJson,
  'DestinationsDto': Destination.listOf,
  'PageDto<OutingCardDto>': (j) => OutingPageOf.fromJson(j, Outing.parse),
  'PeopleGoingDto': PeopleGoing.fromJson,
  'HappeningDto': HappeningHome.fromJson,
  'PageDto<PersonCardDto>': (j) => OutingPageOf.fromJson(j, PersonCard.fromJson),
  'NextUpDto': NextUpFeed.fromJson,
};

void main() {
  test('every typed explore sample has a parser and parses', () {
    final typed = Map<String, dynamic>.from(_s('_index.json')['typed'] as Map);
    expect(typed, isNotEmpty);
    for (final e in typed.entries) {
      final type = (e.value as Map)['type'] as String;
      final parse = _parsers[type];
      expect(parse, isNotNull, reason: 'no app parser for $type (${e.key})');
      expect(() => parse!(_s(e.key)), returnsNormally, reason: e.key);
    }
  });

  test('the app copy of the explore samples is byte-identical with build/contract_samples/explore', () {
    const build = 'F:/Dhasu/Buddy_resume/trip_simple/build/contract_samples/explore';
    if (!Directory(build).existsSync()) return;
    for (final f in Directory(build).listSync().whereType<File>()) {
      final name = f.uri.pathSegments.last;
      final app = File('$_dir/$name');
      expect(app.existsSync(), isTrue, reason: 'missing app copy of $name');
      expect(app.readAsBytesSync(), f.readAsBytesSync(), reason: name);
    }
  });

  test('explore home: latestEvents keeps the served order; a missing key is an empty list', () {
    final event = (_s('explore_home.json')['latestEvents'] as List).first as Map<String, dynamic>;
    final h = ExploreHome.fromJson({
      'latestEvents': [
        {...event, 'tripId': 'newest'},
        {...event, 'tripId': 'older'},
      ],
    });
    expect(h.latestEvents.map((o) => o.tripId), ['newest', 'older']);
    expect(h.latestEvents.every((o) => o.isEvent), isTrue);
    expect(h.isEmpty, isFalse);
    expect(ExploreHome.fromJson(const {}).latestEvents, isEmpty);
  });

  test('person card: PersonLite fields plus the portrait photo, which wins over the face thumb', () {
    final c = PersonCard.fromJson(_s('person_card.json'));
    expect(c, isA<PersonLite>());
    expect(c.userId, '11111111-1111-4111-8111-111111111111');
    expect(c.firstName, 'Aman');
    expect(c.plus, isTrue);
    expect(c.activeLine, 'active today');
    expect(c.cardPhotoUrl, contains('w_360,h_504'));
    expect(c.photo, c.cardPhotoUrl);
    final none = PersonCard.fromJson(_s('person_card_no_photo.json'));
    expect(none.cardPhotoUrl, isNull);
    expect(none.photo, isNull);
    expect(none.initial, 'R');
  });

  test('person card falls back to the face thumb when there is no portrait', () {
    final j = Map<String, dynamic>.from(_s('person_card.json'))..remove('cardPhotoUrl');
    final c = PersonCard.fromJson(j);
    expect(c.photo, c.photoUrl);
  });

  test('explore home: four sections; the empty answer hides everything', () {
    final h = ExploreHome.fromJson(_s('explore_home.json'));
    expect(h.travellers.length, 4);
    expect(h.trending.single.title, 'Long weekend in Nainital');
    expect([...h.trending, ...h.upcoming].any((o) => o.isEvent), isFalse);
    expect(h.upcoming.any((o) => o.when is OutingRough), isFalse, reason: 'open-date items are never in Upcoming');
    expect(h.destinations.map((d) => d.activePlans), [12, 3]);
    expect(h.isEmpty, isFalse);
    expect(ExploreHome.fromJson(_s('explore_home_empty.json')).isEmpty, isTrue);
  });

  test('destinations parse, nulls stay null, the tile city keeps key, name, state and cover', () {
    final d = Destination.listOf(_s('destinations.json'));
    expect(d.first.cityKey, 210000001);
    expect(d.first.state, 'Uttarakhand');
    expect(d.last.imageUrl, isNull);
    final tile = d.first.toTileCity();
    expect((tile.cityKey, tile.name, tile.stateName), (210000001, 'Nainital', 'Uttarakhand'));
    expect(tile.cover, d.first.coverUrl);
    expect(d.last.toTileCity().cover, isNull);
  });

  test('mixed feed page: events and plans in one page with a cursor', () {
    final p = OutingPageOf.fromJson(_s('feed_all_page.json'), Outing.parse);
    expect(p.items.map((o) => o.kind), [OutingKind.event, OutingKind.plan, OutingKind.plan]);
    expect(p.hasMore, isTrue);
  });

  test('people going: free = 2 open + a count, open = everyone; dates per person; never a trip id', () {
    final free = PeopleGoing.fromJson(_s('people_going_free.json'));
    expect(free.items.length, 2);
    expect(free.lockedCount, 6);
    expect(free.nextCursor, isNull);
    expect(free.items.first.when, isA<OutingExact>());
    final open = PeopleGoing.fromJson(_s('people_going_open.json'));
    expect(open.items[2].when, isA<OutingRough>());
    expect(open.lockedCount, 0);
    expect(open.items.last.photo, isNull);
    for (final name in ['people_going_free.json', 'people_going_open.json']) {
      for (final row in (_s(name)['items'] as List).cast<Map<String, dynamic>>()) {
        expect(row.containsKey('tripId'), isFalse, reason: name);
      }
    }
  });

  test('happening: open, locked (count only), teleport and no district', () {
    final open = HappeningHome.fromJson(_s('happening_open.json'));
    expect(open.district!.name, 'Nainital');
    expect(open.own, isTrue);
    expect(open.people.isOpen, isTrue);
    expect(open.people.items.length, 3);
    expect(open.people.more, isTrue);
    expect(open.events.items.single.isEvent, isTrue);

    final locked = HappeningHome.fromJson(_s('happening_locked.json'));
    expect(locked.people.state, NearState.locked);
    expect(locked.people.items, isEmpty);
    expect(locked.people.lockedCount, 3);
    final raw = _s('happening_locked.json')['people'] as Map<String, dynamic>;
    expect(raw['items'], isEmpty, reason: 'a locked person never leaves the server');

    final tele = HappeningHome.fromJson(_s('happening_teleport.json'));
    expect(tele.own, isFalse);
    expect(tele.district!.name, 'Kullu');

    final none = HappeningHome.fromJson(_s('happening_no_district.json'));
    expect(none.district, isNull);
    expect(none.people.lockedCount, 0);
    expect(none.events.items, isEmpty);
  });

  test('people near page: cards with a cursor', () {
    final p = OutingPageOf.fromJson(_s('people_near_page.json'), PersonCard.fromJson);
    expect(p.items.length, 4);
    expect(p.hasMore, isTrue);
    expect(p.items.first.cardPhotoUrl, isNotNull);
  });

  test('a missing or unknown near state reads as locked', () {
    expect(NearState.parse(null), NearState.locked);
    expect(NearState.parse('x'), NearState.locked);
    expect(NearState.parse('open'), NearState.open);
  });

  test('query values match the contract', () {
    expect(FeedSort.values.map((s) => s.wire), ['new', 'start', 'popular']);
    expect(PeopleSort.values.map((s) => s.wire), ['active', 'distance']);
    expect(PeopleActive.values.map((s) => s.wire), ['today', 'week', 'month']);
    expect(PeopleGender.values.map((s) => s.wire), ['M', 'F']);
  });
}
