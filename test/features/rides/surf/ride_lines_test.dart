import 'package:bakhli/features/explore/home/home_plan_cards.dart';
import 'package:bakhli/features/outings/list/outing_format.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../outings/page/outing_page_test_kit.dart';

const _at = {'mode': 'at', 'eventAt': '2026-12-12T00:30:00Z'};

Outing _ride({String meet = 'Tallital Boat Club near the lake road'}) =>
    Outing.parse({...cardJson('r1', kind: 'ride', title: 'Nainital to Mukteshwar', when: _at), 'meetName': meet});

void main() {
  test('Home Upcoming: a ride puts the start time first, so a long meeting name never hides it', () {
    final o = _ride();
    final time = OutingFormat.time(DateTime.parse('2026-12-12T00:30:00Z'));
    expect(UpcomingTicket.lineOf(o), startsWith('$time · '));
    expect(UpcomingTicket.lineOf(o), endsWith('Tallital Boat Club near the lake road'));
  });

  test('Home Upcoming: an event keeps place first, time last', () {
    final o = Outing.parse(cardJson('e1', kind: 'event', title: 'Lake walk', when: _at));
    final time = OutingFormat.time(DateTime.parse('2026-12-12T00:30:00Z'));
    expect(UpcomingTicket.lineOf(o), endsWith(' · $time'));
  });

  test('facts row: a ride shows the weekday (mock 10.png), an event and a plan keep their text', () {
    final ride = _ride();
    final local = DateTime.parse('2026-12-12T00:30:00Z').toLocal();
    expect(OutingFormat.factWhen(ride), '${OutingFormat.weekday(local)}, ${OutingFormat.when(ride.when)}');
    final event = Outing.parse(cardJson('e1', kind: 'event', title: 'Lake walk', when: _at));
    expect(OutingFormat.factWhen(event), OutingFormat.when(event.when));
    expect(OutingFormat.weekday(DateTime(2026, 12, 12)), 'Sat');
    expect(OutingFormat.weekday(DateTime(2026, 12, 14)), 'Mon');
  });

  test('empty All list names every kind', () {
    expect(OutingStrings.feedEmpty(null), 'No plans, events or bike rides here yet.');
    expect(OutingStrings.joinedEmpty(null), 'You have not joined any plans, events or bike rides yet.');
  });
}
