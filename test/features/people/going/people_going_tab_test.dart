import 'package:bakhli/config/paging_strings.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/people/going/people_going_controller.dart';
import 'package:bakhli/features/people/going/people_going_tab.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/people/widgets/locked_person_card.dart';
import 'package:bakhli/features/people/widgets/person_portrait_card.dart';
import 'package:bakhli/features/people/people_strings.dart';
import 'package:bakhli/features/explore/search/search_widgets.dart';
import 'package:bakhli/widgets/paged_footer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import '../../../support/real_phone.dart';
import 'people_kit.dart';

void main() {
  useBuddyRenderScale();

  late FakeOutingTransport t;
  late bool on;

  setUp(() {
    t = FakeOutingTransport();
    on = false;
  });

  tearDown(Get.reset);

  PeopleGoingController make() => PeopleGoingController(repository: repoWith(t), switchOn: () => on)..onInit();

  Future<PeopleGoingController> pump(WidgetTester tester, {Size size = const Size(392, 800), double text = 1.0}) async {
    final c = make();
    await pumpPhone(tester, Scaffold(body: PeopleGoingTab(cityKey: 7, cityName: 'Nainital', controller: c)), size: size, textScale: text, toastHost: true);
    await settle(tester);
    return c;
  }

  testWidgets('switch off: 2 open cards then the locked cards, a locked card has no name', (tester) async {
    t.when('GET', OutingPaths.people, (_) => envelope(freePage()));
    await pump(tester, size: const Size(392, 2400));
    expect(find.byType(PersonPortraitCard), findsNWidgets(2));
    expect(find.byType(LockedPersonCard), findsNWidgets(6));
    final locked = find.byKey(PeopleGoingTab.lockedKey(0));
    expect(find.descendant(of: locked, matching: find.byType(Text)), findsNothing);
    expect(find.text('Aman'), findsOneWidget);
    expect(find.text('Dec 18 – Dec 21'), findsNothing, reason: 'no dates on a card');
    expect(find.textContaining('27'), findsNothing, reason: 'no age on a card');
    expect(t.calls.single.params, {'cityKey': 7});
  });

  testWidgets('a tap on a locked card opens the people search Plus sheet', (tester) async {
    t.when('GET', OutingPaths.people, (_) => envelope(freePage()));
    await pump(tester, size: const Size(392, 2400));
    await tester.tap(find.byKey(PeopleGoingTab.lockedKey(0)));
    await settle(tester);
    expect(find.byKey(const ValueKey('plus_sheet_peopleSearch')), findsOneWidget);
  });

  testWidgets('switch on: no locked card', (tester) async {
    on = true;
    t.when('GET', OutingPaths.people, (_) => envelope(x('people_going_open.json')));
    await pump(tester);
    expect(find.byType(LockedPersonCard), findsNothing);
    expect(find.byType(PersonPortraitCard), findsWidgets);
  });

  testWidgets('a purchase flips locked cards to open cards', (tester) async {
    t.when('GET', OutingPaths.people, (_) => envelope(on ? goingPage(6) : goingPage(2, locked: 2)));
    final c = await pump(tester, size: const Size(392, 2400));
    expect(find.byType(LockedPersonCard), findsNWidgets(2));
    expect(find.byType(PersonPortraitCard), findsNWidgets(2));
    on = true;
    c.limitsChanged();
    await settle(tester);
    expect(find.byType(LockedPersonCard), findsNothing);
    expect(find.byType(PersonPortraitCard), findsNWidgets(6));
  });

  testWidgets('empty answer: one card, no art', (tester) async {
    t.when('GET', OutingPaths.people, (_) => envelope(goingPage(0)));
    await pump(tester);
    expect(find.byKey(PeopleGoingTab.emptyKey), findsOneWidget);
    expect(find.byType(SearchEmptyCard), findsOneWidget);
    expect(find.text(PeopleStrings.noneFound), findsOneWidget);
    expect(find.byType(PersonPortraitCard), findsNothing);
    expect(find.byType(LockedPersonCard), findsNothing);
    expect(find.byType(Art3D), findsNothing);
  });

  testWidgets('error with Retry', (tester) async {
    var fail = true;
    t.when('GET', OutingPaths.people, (call) => fail ? throw refusal(call.path, 500, 'X') : envelope(goingPage(2)));
    await pump(tester);
    expect(find.byKey(PeopleGoingTab.errorKey), findsOneWidget);
    fail = false;
    await tester.tap(find.text('Retry'));
    await settle(tester);
    expect(find.byType(PersonPortraitCard), findsNWidgets(2));
  });

  testWidgets('scrolling loads the next page; a failed one shows the retry row, at 320 dp with large text', (tester) async {
    on = true;
    var fail = true;
    t.when('GET', OutingPaths.people, (call) {
      if (call.params!['cursor'] == null) return envelope(goingPage(20, next: 'c2'));
      if (fail) throw refusal(call.path, 500, 'X');
      return envelope(goingPage(5, offset: 20));
    });
    final c = await pump(tester, size: const Size(320, 640), text: 1.3);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -20000));
    await settle(tester);
    expect(c.list.moreFailed.value, isTrue);
    expect(c.items.length, 20);
    await tester.ensureVisible(find.byKey(PagedFooter.retryKey, skipOffstage: false));
    await settle(tester);
    expect(tester.takeException(), isNull);
    fail = false;
    await tester.tap(find.text(PagingStrings.loadMoreFailed));
    await settle(tester);
    expect(c.items.length, 25);
    expect(find.byKey(PagedFooter.retryKey), findsNothing);
  });

  testWidgets('a short first page with a cursor loads on by itself', (tester) async {
    on = true;
    t.when('GET', OutingPaths.people, (call) => envelope(call.params!['cursor'] == null ? goingPage(3, next: 'c2') : goingPage(2, offset: 3)));
    final c = await pump(tester);
    expect(c.items.length, 5);
    expect(t.calls.length, 2);
  });

  for (final (size, text) in [(const Size(320, 640), 1.0), (const Size(320, 640), 1.3), (const Size(392, 800), 1.3), (const Size(800, 1280), 1.0)]) {
    testWidgets('no overflow at ${size.width.toInt()}x${size.height.toInt()} text $text', (tester) async {
      t.when('GET', OutingPaths.people, (_) => envelope({
            ...goingPage(2, locked: 6),
            'items': [
              for (final i in (goingPage(2)['items'] as List)) {...(i as Map<String, dynamic>), 'name': 'Bartholomew-Alexandria Longname'},
            ],
          }));
      await pump(tester, size: size, text: text);
      expect(tester.takeException(), isNull);
      final name = tester.widget<Text>(find.text('Bartholomew-Alexandria').first);
      expect(name.maxLines, 1);
      expect(name.overflow, TextOverflow.ellipsis);
    });
  }
}
