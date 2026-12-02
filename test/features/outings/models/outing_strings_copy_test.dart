import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('UIB-07: V1b says where friends come from', () {
    expect(OutingStrings.noFriendsLine, 'Friends are people you add from a plan or from their profile. You can share the invite link instead.');
  });

  test('UIB-08: the empty Past tab line of X4', () {
    expect(OutingStrings.emptyPastLine, 'Plans and events you finish show up here.');
  });

  test('UIB-09: frame 0b short start-card lines; frame 0 keeps the long ones', () {
    expect(OutingStrings.planCardLineShort, 'Make a plan in a minute.');
    expect(OutingStrings.eventCardLineShort, 'A meetup in your city.');
    expect(OutingStrings.planCardLine, 'Make a plan in a minute and invite your friends.');
    expect(OutingStrings.eventCardLine, 'A meetup in your city. Friends and people nearby can join.');
  });

  test('UIB-10: D1 row labels have no question mark; the create questions keep it', () {
    expect(OutingStrings.seatsRow, 'How many can join');
    expect(OutingStrings.whoRow, 'Who can join');
    expect(OutingStrings.seatsTitle, 'How many can join?');
    expect(OutingStrings.whoTitle, 'Who can join?');
  });
}
