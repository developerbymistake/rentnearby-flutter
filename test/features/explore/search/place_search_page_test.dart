import 'dart:async';
import 'dart:convert';

import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/features/explore/search/place_index_store.dart';
import 'package:bakhli/features/explore/search/place_search_logic.dart';
import 'package:bakhli/features/explore/search/place_search_page.dart';
import 'package:bakhli/features/explore/search/search_strings.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/trip/models/trip_city_model.dart';
import 'package:bakhli/features/trip/trip_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/keyboard_probe.dart';
import '../../../support/real_phone.dart';
import 'search_test_kit.dart';

/// Pushes the page with a real route slide (like `ExploreNav.openPlace`) and records what it pops.
class _Opener extends StatelessWidget {
  const _Opener(this.page, this.onResult);

  final Widget page;
  final void Function(TripCityModel?) onResult;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () async => onResult(await Navigator.of(context).push<TripCityModel>(MaterialPageRoute(builder: (_) => page))),
            child: const Text('open'),
          ),
        ),
      );
}

Future<void> _open(WidgetTester t, Widget page, {void Function(TripCityModel?)? onResult, Size size = phoneSize, double scale = 1}) async {
  await pumpPhone(t, _Opener(page, onResult ?? (_) {}), size: size, textScale: scale);
  await t.tap(find.text('open'));
  await t.pumpAndSettle();
}

/// The real city ranking (district matches included) over fixed rows.
class TripSearchCatalog extends FakeCatalog {
  TripSearchCatalog(super.cities);

  @override
  List<TripCityModel> search(String q) => TripCitySearch.filter(this.cities, q);
}

EditableText _editable(WidgetTester t) => t.widget<EditableText>(find.descendant(of: find.byKey(PlaceSearchPage.fieldKey), matching: find.byType(EditableText)));

/// Pushes the page untyped (as the GetX route does) and records whatever it pops.
Future<void> _openAny(WidgetTester t, Widget page, void Function(Object?) onResult, {Size size = phoneSize, double scale = 1}) async {
  await pumpPhone(
    t,
    Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () async => onResult(await Navigator.of(context).push<Object?>(MaterialPageRoute(builder: (_) => page))),
            child: const Text('open'),
          ),
        ),
      ),
    ),
    size: size,
    textScale: scale,
  );
  await t.tap(find.text('open'));
  await t.pumpAndSettle();
}

Future<void> _type(WidgetTester t, String text) async {
  await t.enterText(find.byKey(PlaceSearchPage.fieldKey), text);
  await t.pump(const Duration(milliseconds: 350));
  await t.pump();
}

void main() {
  setUp(() => PlaceIndexStore.instance = memoryIndex());
  tearDown(Get.reset);

  testWidgets('typing gives one list without headings; a not Ready city hides its places; no request per key', (t) async {
    var asked = 0;
    final store = PlaceIndexStore(
      box: MemoryOutingBox(),
      fetch: (_) async {
        asked++;
        return PlaceIndexAnswer(status: 200, bytes: utf8.encode(jsonEncode({'version': 'v1', 'spots': spotRows})), etag: '"v1"');
      },
    );
    await _open(t, PlaceSearchPage(catalog: FakeCatalog(cities), index: store));
    await _type(t, 'na');
    await _type(t, 'nai');
    await _type(t, 'nain');
    expect(find.text('Cities'), findsNothing);
    expect(find.text('Places'), findsNothing);
    expect(find.byKey(PlaceSearchPage.spotKey(nainital.cityKey, 'Naini Lake')), findsOneWidget);
    expect(find.text('Nainital · Uttarakhand'), findsNWidgets(2));
    expect(find.byKey(PlaceSearchPage.spotKey(closed.cityKey, 'Nain Cave')), findsNothing);
    expect(asked, 1, reason: 'the index is asked once, never per key');
  });

  testWidgets('one letter looks up no place; no match at all shows only the "Nothing found" card', (t) async {
    await _open(t, PlaceSearchPage(catalog: FakeCatalog(cities), index: memoryIndex(spots: spotRows)));
    await _type(t, 'n');
    expect(find.byKey(PlaceSearchPage.spotKey(nainital.cityKey, 'Naini Lake')), findsNothing);
    await _type(t, 'lake');
    expect(find.byKey(PlaceSearchPage.spotKey(nainital.cityKey, 'Naini Lake')), findsOneWidget);
    expect(find.text(OutingStrings.noCityTitle), findsNothing);
    await _type(t, 'manali');
    expect(find.byKey(PlaceSearchPage.rowKey(manali.cityKey)), findsOneWidget);
    await _type(t, 'zzzz');
    expect(find.byKey(PlaceSearchPage.noMatchKey), findsOneWidget);
  });

  testWidgets('"kinnaur": the place named so sits above the cities that only lie in that district', (t) async {
    const kalpa = TripCityModel(cityKey: 230000001, name: 'Kalpa', stateName: 'Himachal Pradesh', districtName: 'Kinnaur', latitude: 31.5, longitude: 78.2);
    await _open(t, PlaceSearchPage(catalog: TripSearchCatalog(const [kalpa]), index: memoryIndex(spots: const [['Kinnaur Kailash', 230000001, 'mountain']])));
    await _type(t, 'kinnaur');
    final spot = t.getTopLeft(find.byKey(PlaceSearchPage.spotKey(kalpa.cityKey, 'Kinnaur Kailash')));
    final city = t.getTopLeft(find.byKey(PlaceSearchPage.rowKey(kalpa.cityKey)));
    expect(spot.dy, lessThan(city.dy));
  });

  testWidgets('a tap on a place pops its city as a SpotPick; a tap on a city still pops the city', (t) async {
    Object? got;
    await _openAny(t, PlaceSearchPage(catalog: FakeCatalog(cities), index: memoryIndex(spots: spotRows)), (r) => got = r);
    await _type(t, 'naini');
    await t.tap(find.byKey(PlaceSearchPage.spotKey(nainital.cityKey, 'Naini Lake')));
    await t.pumpAndSettle();
    expect(got, isA<SpotPick>());
    expect((got! as SpotPick).city.cityKey, nainital.cityKey);
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await _type(t, 'naini');
    await t.tap(find.byKey(PlaceSearchPage.rowKey(nainital.cityKey)));
    await t.pumpAndSettle();
    expect(got, isA<TripCityModel>());
  });

  testWidgets('the index failed with no copy: cities show, a line says so with Retry (320, large text)', (t) async {
    final store = memoryIndex(fail: true);
    await _open(t, PlaceSearchPage(catalog: FakeCatalog(cities), index: store), size: const Size(320, 640), scale: 1.3);
    await _type(t, 'nai');
    expect(find.byKey(PlaceSearchPage.rowKey(nainital.cityKey)), findsOneWidget);
    expect(find.text(SearchStrings.placesFailed), findsOneWidget);
    expect(find.text(OutingStrings.retry), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('S3: empty field shows the popular cities; typing searches the local catalog (no request)', (t) async {
    await _open(t, PlaceSearchPage(catalog: FakeCatalog(cities)));
    expect(find.text(SearchStrings.searchPlaces), findsOneWidget);
    expect(find.text(OutingStrings.popular), findsOneWidget);
    expect(find.byKey(PlaceSearchPage.rowKey(nainital.cityKey)), findsOneWidget);
    expect(find.byKey(PlaceSearchPage.rowKey(manali.cityKey)), findsNothing, reason: 'not popular, not shown while browsing');
    await t.enterText(find.byKey(PlaceSearchPage.fieldKey), 'man');
    await t.pump(const Duration(milliseconds: 350));
    expect(find.byKey(PlaceSearchPage.rowKey(manali.cityKey)), findsOneWidget);
    expect(find.text('Himachal Pradesh'), findsOneWidget, reason: 'grey state line under the name');
    expect(find.text(OutingStrings.popular), findsNothing);
  });

  testWidgets('a not Ready city never shows; no city and no place shows the "Nothing found" card', (t) async {
    await _open(t, PlaceSearchPage(catalog: FakeCatalog(cities)));
    await t.enterText(find.byKey(PlaceSearchPage.fieldKey), 'nainag');
    await t.pump(const Duration(milliseconds: 350));
    expect(find.byKey(PlaceSearchPage.rowKey(closed.cityKey)), findsNothing);
    expect(find.byKey(PlaceSearchPage.noMatchKey), findsOneWidget);
    expect(find.text(SearchStrings.nothingFoundTitle), findsOneWidget);
    expect(find.text(SearchStrings.nothingFoundLine), findsOneWidget);
    expect(find.text(OutingStrings.noCityTitle), findsNothing);
  });

  testWidgets('loading rows until the catalog answers; failed card with Retry', (t) async {
    final cat = SlowCatalog(fail: true);
    await pumpPhone(t, _Opener(PlaceSearchPage(catalog: cat), (_) {}));
    await t.tap(find.text('open'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byKey(PlaceSearchPage.loadingKey), findsOneWidget);
    cat.gate.complete();
    await t.pump();
    await t.pump();
    expect(find.byKey(PlaceSearchPage.failedKey), findsOneWidget);
    expect(find.text(TripStrings.citiesFailed), findsOneWidget);
    cat
      ..fail = false
      ..gate = (Completer<void>()..complete());
    await t.tap(find.text(OutingStrings.retry));
    await t.pump();
    await t.pump();
    expect(find.byKey(PlaceSearchPage.rowKey(nainital.cityKey)), findsOneWidget);
    expect(cat.loads, 2);
  });

  testWidgets('a tap on a row pops with that catalog city', (t) async {
    TripCityModel? got;
    await _open(t, PlaceSearchPage(catalog: FakeCatalog(cities)), onResult: (c) => got = c);
    await t.tap(find.byKey(PlaceSearchPage.rowKey(rishikesh.cityKey)));
    await t.pumpAndSettle();
    expect(got?.cityKey, rishikesh.cityKey);
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('focus only after the route slide; X clears and keeps the focus; back closes the keyboard first', (t) async {
    await pumpPhone(t, _Opener(PlaceSearchPage(catalog: FakeCatalog(cities)), (_) {}));
    await t.tap(find.text('open'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    expect(_editable(t).focusNode.hasFocus, isFalse, reason: 'no focus while the page slides in');
    await t.pumpAndSettle();
    expect(_editable(t).focusNode.hasFocus, isTrue);
    await t.enterText(find.byKey(PlaceSearchPage.fieldKey), 'nai');
    await t.tap(find.byKey(PlaceSearchPage.clearKey));
    await t.pump();
    expect(_editable(t).controller.text, isEmpty);
    expect(_editable(t).focusNode.hasFocus, isTrue);
    await t.tap(find.byKey(PlaceSearchPage.backKey));
    await t.pump();
    expect(_editable(t).focusNode.hasFocus, isFalse, reason: 'the first back only closes the keyboard');
    expect(find.byKey(PlaceSearchPage.headerKey), findsOneWidget);
    await t.tap(find.byKey(PlaceSearchPage.backKey));
    await t.pumpAndSettle();
    expect(find.byKey(PlaceSearchPage.headerKey), findsNothing);
  });

  testWidgets('the field has the search action, the no-emoji rule and the page never resizes', (t) async {
    await _open(t, PlaceSearchPage(catalog: FakeCatalog(cities)));
    final e = _editable(t);
    expect(e.textInputAction, TextInputAction.search);
    expect(e.inputFormatters, isNotEmpty);
    await t.enterText(find.byKey(PlaceSearchPage.fieldKey), 'Nai😀');
    await t.pump();
    expect(_editable(t).controller.text, 'Nai');
    final scaffold = t.widget<Scaffold>(find.ancestor(of: find.byKey(PlaceSearchPage.headerKey), matching: find.byType(Scaffold)));
    expect(scaffold.resizeToAvoidBottomInset, isFalse);
  });

  for (final (size, scale) in [(const Size(320, 640), 1.3), (const Size(392, 800), 1.0)]) {
    testWidgets('keyboard at ${size.width.toInt()}x${size.height.toInt()} text $scale: header and field stay, the last row sits above the inset', (t) async {
      final many = [for (var i = 0; i < 20; i++) TripCityModel(cityKey: 300000000 + i, name: 'Town $i', stateName: 'Uttarakhand', latitude: 30, longitude: 79, isPopularDestination: true)];
      await _open(t, PlaceSearchPage(catalog: FakeCatalog(many)), size: size, scale: scale);
      final header = t.getRect(find.byKey(PlaceSearchPage.headerKey));
      final field = t.getRect(find.byKey(PlaceSearchPage.fieldKey));
      await setKeyboardInset(t, probeInset);
      expect(t.getRect(find.byKey(PlaceSearchPage.headerKey)), header);
      expect(t.getRect(find.byKey(PlaceSearchPage.fieldKey)), field);
      await t.drag(find.byKey(PlaceSearchPage.listKey), const Offset(0, -6000));
      await t.pumpAndSettle();
      final last = t.getRect(find.byKey(PlaceSearchPage.rowKey(300000011)));
      expect(last.bottom, lessThanOrEqualTo(size.height - probeInset + 0.5), reason: 'the last row scrolls above the keyboard');
      expect(t.takeException(), isNull);
      await setKeyboardInset(t, 0);
    });
  }
}
