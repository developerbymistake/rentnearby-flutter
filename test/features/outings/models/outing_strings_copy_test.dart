import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
