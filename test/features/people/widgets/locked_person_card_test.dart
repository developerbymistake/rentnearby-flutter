import 'package:bakhli/features/people/people_strings.dart';
import 'package:bakhli/features/people/widgets/locked_person_card.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/buddy_render.dart';
import '../../../support/five_sizes.dart';
import '../../../support/real_phone.dart';

void main() {
  useBuddyRenderScale();

  Widget host(Widget card) => Scaffold(body: Align(alignment: Alignment.topLeft, child: card));

  testWidgets('a blurred drawn person, gold lock, grey bars, no name and no network image', (t) async {
    await pumpPhone(t, host(const LockedPersonCard(seed: '0', width: 152, height: 217, radius: 20, lockSize: 52)));
    expect(find.descendant(of: find.byType(ImageFiltered), matching: find.byType(CustomPaint)), findsOneWidget);
    expect(find.byType(ImageFiltered), findsOneWidget);
    expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
    expect(find.byType(Text), findsNothing);
    expect(find.byType(Image), findsNothing);
    expect(find.byType(CachedNetworkImage), findsNothing);
    expect(find.bySemanticsLabel(PeopleStrings.lockedCardLabel), findsOneWidget);
    expect(t.getSize(find.byType(LockedPersonCard)), const Size(152, 217));
  });

  testWidgets('the Profile Views variant carries its time line and label', (t) async {
    await pumpPhone(t, host(const SizedBox(width: 170, height: 250, child: LockedPersonCard(seed: 'view_0', bottomLine: '2h ago', label: 'Someone viewed your profile, 2h ago'))));
    expect(find.text('2h ago'), findsOneWidget);
    expect(find.bySemanticsLabel('Someone viewed your profile, 2h ago'), findsOneWidget);
    expect(t.getSize(find.byType(LockedPersonCard)), const Size(170, 250));
  });

  testWidgets('with onTap the whole card opens it', (t) async {
    var taps = 0;
    await pumpPhone(t, host(LockedPersonCard(seed: '0', width: 152, height: 217, onTap: () => taps++)));
    await t.tap(find.byType(LockedPersonCard));
    expect(taps, 1);
    expect(find.bySemanticsLabel(PeopleStrings.lockedCardLabel), findsOneWidget);
  });

  testSevenSizes('locked rail cards fit', () => host(const Row(children: [
        LockedPersonCard(seed: '0', width: 120, height: 172, radius: 20, lockSize: 52),
        LockedPersonCard(seed: '1', width: 120, height: 172, radius: 20, lockSize: 52),
      ])), sizes: const [Size(320, 640), Size(392, 800)]);
}
