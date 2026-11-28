import 'package:bakhli/features/buddy/shared/widgets/buddy_avatar.dart';
import 'package:bakhli/features/buddy/viewer/models/viewer_models.dart' as vm;
import 'package:bakhli/features/buddy/viewer/widgets/shared_trip_card.dart';
import 'package:bakhli/features/trip/models/trip_joined_person.dart';
import 'package:bakhli/features/trip/models/trip_model.dart';
import 'package:bakhli/features/trip/widgets/hub/hub_trip_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/five_sizes.dart';
import '../../support/real_phone.dart';

const _people = [
  {'userId': 'u1', 'name': 'Neeraj', 'initial': 'N', 'photoUrl': null},
  {'userId': 'u2', 'name': 'Aman', 'initial': 'A', 'photoUrl': '  '},
];

TripSummaryModel _summary({bool public = false, int joined = 0, List<TripJoinedPerson> people = const [], String title = 'Bhimtal trip'}) => TripSummaryModel(
      id: 't1',
      title: title,
      status: 'Planned',
      cityName: 'Bhimtal',
      dayCount: 3,
      spotCount: 4,
      category: 'trip',
      updatedAt: DateTime(2026, 11, 1),
      isPublicPost: public,
      joinedCount: joined,
      joinedPeople: people,
    );

Widget _hub(TripSummaryModel t) => Scaffold(
      body: ListView(children: [HubTripCard(trip: t, onOpen: () {}, onAction: () {}, onDelete: () {})]),
    );

void main() {
  group('trip summary model', () {
    test('older cached data without the new fields reads safe defaults', () {
      final m = TripSummaryModel.fromJson({'id': 't', 'updatedAt': '2026-11-20T00:00:00Z'});
      expect((m.isPublicPost, m.joinedCount, m.joinedPeople.length, m.travellerCount), (false, 0, 0, 1));
    });

    test('reads isPublicPost, joinedCount and joinedPeople', () {
      final m = TripSummaryModel.fromJson({
        'id': 't',
        'isPublicPost': true,
        'joinedCount': 4,
        'joinedPeople': [..._people, 'bad', {'name': 'No id'}],
      });
      expect(m.isPublicPost, isTrue);
      expect(m.joinedCount, 4);
      expect(m.travellerCount, 5);
      expect(m.joinedPeople.map((p) => p.userId), ['u1', 'u2']);
      expect(m.joinedPeople.first.initial, 'N');
      expect(m.joinedPeople.last.photoUrl, isNull);
      expect(m.withMuted(DateTime(2026)).joinedPeople.length, 2);
      expect(m.asCompleted(null).isPublicPost, isTrue);
    });

    test('a negative count reads as zero and a missing initial comes from the name', () {
      final m = TripSummaryModel.fromJson({
        'id': 't',
        'joinedCount': -2,
        'joinedPeople': [
          {'userId': 'u9', 'name': 'priya'},
        ],
      });
      expect(m.joinedCount, 0);
      expect(m.joinedPeople.single.initial, 'P');
    });
  });

  group('shared trip card model', () {
    test('reads joinedCount and joinedPeople from the contract', () {
      final c = vm.SharedTripCard.fromJson({'tripId': 'x', 'ownerName': 'Neeraj K.', 'travellerCount': 9, 'joinedCount': 2, 'joinedPeople': _people});
      expect((c.joinedCount, c.people, c.joinedPeople.length, c.ownerName), (2, 3, 2, 'Neeraj K.'));
    });

    test('without joinedCount it falls back to the traveller count', () {
      expect(vm.SharedTripCard.fromJson({'tripId': 'x', 'travellerCount': 3}).joinedCount, 2);
      expect(vm.SharedTripCard.fromJson({'tripId': 'x'}).joinedCount, 0);
      expect(vm.SharedTripCard.fromJson({'tripId': 'x'}).joinedPeople, isEmpty);
    });
  });

  group('My plans card', () {
    test('tag rule', () {
      expect(HubTripCard.tagOf(_summary(public: true)), 'PUBLIC POST');
      expect(HubTripCard.tagOf(_summary(public: true, joined: 2)), 'PUBLIC POST');
      expect(HubTripCard.tagOf(_summary()), 'ONLY YOU');
      expect(HubTripCard.tagOf(_summary(joined: 1)), isNull);
    });

    testWidgets('public post shows the tag, circles and the traveller count', (t) async {
      final people = TripJoinedPerson.listOf(_people);
      await pumpAtSize(t, _hub(_summary(public: true, joined: 1, people: people.take(1).toList())), phoneSize);
      expect(find.text('PUBLIC POST'), findsOneWidget);
      expect(find.text('2 travellers'), findsOneWidget);
      expect(find.byType(BuddyAvatar), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('a private plan with nobody joined reads ONLY YOU and Only you', (t) async {
      await pumpAtSize(t, _hub(_summary()), phoneSize);
      expect(find.text('ONLY YOU'), findsOneWidget);
      expect(find.text('Only you'), findsOneWidget);
      expect(find.byType(BuddyAvatarStack), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('a private plan with joined people shows circles and no tag', (t) async {
      await pumpAtSize(t, _hub(_summary(joined: 4, people: TripJoinedPerson.listOf(_people))), phoneSize);
      expect(find.byKey(const ValueKey('hub-card-tag')), findsNothing);
      expect(find.text('5 travellers'), findsOneWidget);
      expect(find.byType(BuddyAvatar), findsNWidgets(2));
      expect(find.text('+2'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testFiveSizes('long title with a tag does not overflow', () => _hub(_summary(public: true, title: 'A very long trip title that keeps going past the edge')));
  });

  group('Joined card', () {
    testWidgets('shows JOINED, the owner and the circles with the count', (t) async {
      final card = vm.SharedTripCard.fromJson({
        'tripId': 'x',
        'title': 'Bhimtal trip',
        'ownerName': 'Neeraj K.',
        'startDate': '2026-12-02',
        'endDate': '2026-12-06',
        'joinedCount': 2,
        'joinedPeople': _people,
      });
      await pumpAtSize(t, Scaffold(body: ListView(children: [SharedTripCard(trip: card, onOpen: () {})])), phoneSize);
      expect(find.text('JOINED'), findsOneWidget);
      expect(find.textContaining('by Neeraj K.'), findsOneWidget);
      expect(find.text('3 travellers'), findsOneWidget);
      expect(find.byType(BuddyAvatar), findsNWidgets(2));
      expect(find.text('Viewer'), findsNothing);
      expect(t.takeException(), isNull);
    });
  });
}
