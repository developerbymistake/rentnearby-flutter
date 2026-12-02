import 'dart:async';

import 'package:bakhli/features/outings/create/steps/city_picker_logic.dart';
import 'package:bakhli/features/outings/create/steps/city_step.dart';
import 'package:flutter_test/flutter_test.dart';

import 'search_test_kit.dart';

void main() {
  test('browse: popular Ready cities only, capped; a typed query searches every Ready city', () async {
    final logic = CityPickerLogic(catalog: FakeCatalog(cities), debounce: Duration.zero)..start();
    expect(logic.load, CityPickerLoad.done, reason: 'the local copy answers at once');
    expect(logic.items.map((c) => c.name), ['Nainital', 'Rishikesh'], reason: 'popular first while the field is empty');
    expect(logic.browsing, isTrue);
    logic.search('nai');
    await Future<void>.delayed(Duration.zero);
    expect(logic.items.map((c) => c.name), ['Nainital'], reason: 'a not Ready city is never a place');
    expect(logic.browsing, isFalse);
    logic.search('man');
    await Future<void>.delayed(Duration.zero);
    expect(logic.items.single.name, 'Manali');
    logic.dispose();
  });

  test('no copy yet: loading until the catalog answers, then the rows', () async {
    final cat = SlowCatalog();
    final logic = CityPickerLogic(catalog: cat)..start();
    expect(logic.load, CityPickerLoad.loading);
    expect(logic.items, isEmpty);
    cat.gate.complete();
    await Future<void>.delayed(Duration.zero);
    expect(logic.load, CityPickerLoad.done);
    expect(logic.items, isNotEmpty);
    logic.dispose();
  });

  test('failed load with no copy: failed, and Retry loads again', () async {
    final cat = SlowCatalog(fail: true)..gate.complete();
    final logic = CityPickerLogic(catalog: cat)..start();
    await Future<void>.delayed(Duration.zero);
    expect(logic.load, CityPickerLoad.failed);
    cat
      ..fail = false
      ..gate = (Completer<void>()..complete());
    logic.retry();
    expect(logic.load, CityPickerLoad.loading);
    await Future<void>.delayed(Duration.zero);
    expect(logic.load, CityPickerLoad.done);
    expect(cat.loads, 2);
    logic.dispose();
  });

  test('no match: done with no rows (the no-city card)', () async {
    final logic = CityPickerLogic(catalog: FakeCatalog(cities), debounce: Duration.zero)..start();
    logic.search('zzzz');
    await Future<void>.delayed(Duration.zero);
    expect(logic.items, isEmpty);
    expect(logic.load, CityPickerLoad.done);
    logic.dispose();
  });

  test('typing is debounced: only the last query of a burst is searched', () async {
    final logic = CityPickerLogic(catalog: FakeCatalog(cities), debounce: const Duration(milliseconds: 20))..start();
    await Future<void>.delayed(Duration.zero);
    var notes = 0;
    logic.addListener(() => notes++);
    logic
      ..search('r')
      ..search('ri')
      ..search('ris');
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(notes, 1);
    expect(logic.query, 'ris');
    logic.dispose();
  });

  test('a search after dispose never notifies', () async {
    final logic = CityPickerLogic(catalog: FakeCatalog(cities), debounce: Duration.zero)..start();
    logic.dispose();
    expect(() => logic.search('nai'), returnsNormally);
    await Future<void>.delayed(Duration.zero);
  });

  test('the create step keeps its browse cap', () {
    expect(CityStep.browseMax, CityPickerLogic.defaultBrowseMax);
    expect(CityStep.browseMax, 12);
  });
}
