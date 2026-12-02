import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/edit/outing_edit_screen.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/five_sizes.dart';
import '../../../support/keyboard_probe.dart';
import '../../../support/real_phone.dart';
import '../page/outing_page_test_kit.dart';

late FakeOutingTransport t;
final log = <String>[];
final puts = <Map<String, dynamic>>[];

Widget _screen() => OutingEditScreen(tripId: tripId, repository: OutingRepository.instance);

void _serve({Object? Function(Map<String, dynamic> body)? onPut}) {
  t.when('GET', OutingPaths.trip(tripId), (_) => envelope(pageJson('outing_page_owner.json')));
  t.when('PUT', OutingPaths.trip(tripId), (c) {
    puts.add(c.body!);
    final r = onPut?.call(c.body!);
    return r ?? envelope(pageJson('outing_page_owner.json', {'title': c.body!['title'] ?? 'Nainital with friends', 'version': 4}));
  });
}

/// The app's root toast host (AppToast.overlayKey), so a toast is painted where the app paints it.
Future<void> _pump(WidgetTester tester) async {
  await pumpPhone(tester, _screen(), toastHost: true);
  await tester.pump();
}

/// Runs the toast past its 4 s auto-close and the exit animation, so no timer outlives the test and the next toast
/// gets a fresh holder.
Future<void> _drainToast(WidgetTester tester, String text) async {
  await tester.pump(const Duration(seconds: 4));
  await tester.pump(const Duration(seconds: 1));
  await tester.pump();
  expect(find.text(text), findsNothing, reason: 'the toast closed by itself');
}

Future<void> _rename(WidgetTester tester, String text) async {
  await tester.tap(find.byKey(OutingEditScreen.nameKey));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(OutingEditScreen.nameFieldKey), text);
  await tester.pump();
  await tester.tap(find.byKey(OutingEditScreen.sheetSaveKey));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    log.clear();
    puts.clear();
    t = FakeOutingTransport();
    OutingRepository.instance = repoWith(t);
    stubSeams(log);
  });
  tearDown(Get.reset);

  testWidgets('D1: editable rows with a chevron, City / Who / Plan type locked; Save grey until a change', (tester) async {
    _serve();
    await pumpPhone(tester, _screen());
    await tester.pump();
    for (final k in [OutingEditScreen.nameKey, OutingEditScreen.aboutKey, OutingEditScreen.datesKey, OutingEditScreen.seatsKey, OutingEditScreen.cityKey, OutingEditScreen.whoKey, OutingEditScreen.typeKey]) {
      expect(find.byKey(k), findsOneWidget);
    }
    expect(find.byIcon(Icons.lock_rounded), findsNWidgets(3));
    expect(find.text('Public'), findsOneWidget);
    expect(find.text(OutingStrings.seatsRow), findsOneWidget, reason: 'row labels, not the create questions (UIB-10)');
    expect(find.text(OutingStrings.whoRow), findsOneWidget);
    expect(find.text(OutingStrings.seatsTitle), findsNothing);
    expect(find.text(OutingStrings.whoTitle), findsNothing);
    final save = tester.widget<GradientPillButton>(find.descendant(of: find.byKey(OutingEditScreen.saveKey), matching: find.byType(GradientPillButton)));
    expect(save.enabled, isFalse);
    final about = tester.widgetList<Text>(find.descendant(of: find.byKey(OutingEditScreen.aboutKey), matching: find.byType(Text))).last;
    expect(about.maxLines, 1, reason: 'UIB2-14: the About value is one line with ellipsis, as tall as the other rows');
    expect(about.overflow, TextOverflow.ellipsis);
    expect(tester.getSize(find.byKey(OutingEditScreen.aboutKey)).height, tester.getSize(find.byKey(OutingEditScreen.seatsKey)).height);
  });

  testWidgets('a locked row never opens an editor', (tester) async {
    _serve();
    await _pump(tester);
    await tester.tap(find.byKey(OutingEditScreen.typeKey));
    await tester.pumpAndSettle();
    expect(find.byType(Sheet3D), findsNothing);
    final toast = OutingStrings.typeLocked(OutingKind.plan);
    expect(find.text(toast), findsOneWidget);
    await _drainToast(tester, toast);
  });

  testWidgets('rename, then Save sends the version and only the changed field', (tester) async {
    _serve();
    await _pump(tester);
    await _rename(tester, 'Nainital weekend');
    expect(find.text('Nainital weekend'), findsOneWidget);
    await tester.tap(find.byKey(OutingEditScreen.saveKey));
    await tester.pumpAndSettle();
    expect(puts.single, {'version': 3, 'title': 'Nainital weekend'});
    expect(find.text(OutingStrings.saved), findsOneWidget);
    await _drainToast(tester, OutingStrings.saved);
  });

  testWidgets('SeatsBelowJoined shows the line under the seats row', (tester) async {
    _serve(onPut: (_) => throw refusal(OutingPaths.trip(tripId), 409, 'SeatsBelowJoined', {'joined': 5}));
    await pumpPhone(tester, _screen());
    await tester.pump();
    await _rename(tester, 'Another name');
    await tester.tap(find.byKey(OutingEditScreen.saveKey));
    await tester.pumpAndSettle();
    expect(find.byKey(OutingEditScreen.seatsLineKey), findsOneWidget);
    expect(find.text(OutingStrings.seatsBelowJoined(5)), findsOneWidget);
  });

  testWidgets('a version conflict drops the edits and reloads (ER4)', (tester) async {
    _serve(onPut: (_) => throw refusal(OutingPaths.trip(tripId), 409, 'TripVersionConflict', {'version': 7}));
    await _pump(tester);
    await _rename(tester, 'Changed');
    await tester.tap(find.byKey(OutingEditScreen.saveKey));
    await tester.pumpAndSettle();
    expect(find.text('Changed'), findsNothing);
    expect(t.calls.where((c) => c.method == 'GET').length, greaterThanOrEqualTo(2));
    final toast = OutingStrings.versionConflict(OutingKind.plan);
    expect(find.text(toast), findsOneWidget);
    await _drainToast(tester, toast);
  });

  testWidgets('keyboard (KB1): the name sheet keeps one height and Save stays above the keyboard', (tester) async {
    _serve();
    await pumpPhone(tester, _screen());
    await tester.pump();
    await tester.tap(find.byKey(OutingEditScreen.nameKey));
    await tester.pumpAndSettle();
    await probeKeyboard(
      tester,
      cta: find.byKey(OutingEditScreen.sheetSaveKey),
      field: find.byKey(OutingEditScreen.nameFieldKey),
      sheet: find.byType(Sheet3D),
    );
  });

  testWidgets('keyboard (KB1): the About sheet keeps one height and Save stays above the keyboard', (tester) async {
    _serve();
    await pumpPhone(tester, _screen());
    await tester.pump();
    await tester.tap(find.byKey(OutingEditScreen.aboutKey));
    await tester.pumpAndSettle();
    await probeKeyboard(
      tester,
      cta: find.byKey(OutingEditScreen.sheetSaveKey),
      field: find.byKey(OutingEditScreen.aboutFieldKey),
      sheet: find.byType(Sheet3D),
    );
  });

  group('sizes', () {
    setUp(_serve);
    testSevenSizes('edit plan (D1)', _screen);
  });

  testWidgets('golden D1', (tester) async {
    _serve();
    await pumpAtSize(tester, _screen(), const Size(392, 780));
    await tester.pump();
    await expectLater(find.byKey(phoneRoot), matchesGoldenFile('goldens/D1.png'));
  });
}
