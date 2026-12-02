import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// FIX-4b: no sheet keeps its own keyboard height math; the AppSheet host is the only place that reads the keyboard.

const _migrated = [
  'lib/features/buddy/expenses/widgets/expense_sheet.dart',
  'lib/features/buddy/expenses/widgets/share_earlier_sheet.dart',
  'lib/features/trip/widgets/trip_city_sheet.dart',
  'lib/features/trip/widgets/trip_spot_detail_sheet.dart',
  'lib/features/taxi/requests/widgets/driver_withdraw_sheet.dart',
  'lib/features/taxi/setup/taxi_route_city_sheet.dart',
  'lib/features/owner_core/onboarding/owner_city_search.dart',
  'lib/features/stay/guest/stay_filter_sort_sheet.dart',
  'lib/widgets/location_switch_sheet.dart',
  'lib/widgets/location_search_sheet.dart',
  'lib/widgets/report_listing_sheet.dart',
];

String _code(String line) {
  final i = line.indexOf('//');
  return i < 0 ? line : line.substring(0, i);
}

List<String> _lines(String path) => File(path).readAsLinesSync().map(_code).toList();

void main() {
  test('the migrated sheets read no keyboard inset and keep no frozen baseline', () {
    final bad = RegExp(r'viewInsets|removeViewInsets|_baseHeight|_baseTopPadding|SheetInsets\.lift');
    final offenders = <String>[
      for (final p in _migrated)
        for (final (i, l) in _lines(p).indexed)
          if (bad.hasMatch(l)) '$p:${i + 1}',
    ];
    expect(offenders, isEmpty, reason: 'sheet heights come from the keyboard-closed room; the AppSheet host takes the keyboard');
  });

  test('no feature sheet uses the live keyboard lift', () {
    final offenders = <String>[
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart')))
        if (!f.path.replaceAll('\\', '/').startsWith('lib/design/'))
          for (final (i, l) in f.readAsLinesSync().indexed)
            if (_code(l).contains('SheetInsets.lift')) '${f.path}:${i + 1}',
    ];
    expect(offenders, isEmpty);
  });

  test('every fixed-height migrated sheet takes the keyboard inside its panel', () {
    for (final p in [
      'lib/features/buddy/expenses/widgets/expense_sheet.dart',
      'lib/features/buddy/expenses/widgets/share_earlier_sheet.dart',
      'lib/features/trip/widgets/trip_city_sheet.dart',
      'lib/features/trip/widgets/trip_spot_detail_sheet.dart',
      'lib/features/taxi/requests/widgets/driver_withdraw_sheet.dart',
      'lib/widgets/report_listing_sheet.dart',
    ]) {
      expect(File(p).readAsStringSync(), contains('const AppSheetSpacer()'), reason: p);
    }
  });

  test('a Dialog3D with a field is centred above the keyboard', () {
    final src = File('lib/design/extra/dialog_3d.dart').readAsStringSync();
    expect(src, contains('pageBuilder: (ctx, _, _) => DialogKeyboardRoom(child: builder(ctx))'));
  });
}
