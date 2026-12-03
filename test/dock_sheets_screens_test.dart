import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/stay/guest/stay_bottom_sheet.dart';
import 'package:bakhli/features/stay/guest/stay_guest_controller.dart';
import 'package:bakhli/features/stay/guest/stay_nearby_list_sheet.dart';
import 'package:bakhli/features/stay/models/stay_nearby_model.dart';
import 'package:bakhli/widgets/nearest_confirm_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

const _bar = Key('bar');

Future<void> _open(WidgetTester t, void Function(BuildContext) open) async {
  t.view.physicalSize = const Size(400, 800);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final nested = Navigator(
    onGenerateRoute: (_) => MaterialPageRoute(
      builder: (_) => Builder(builder: (ctx) => Center(child: ElevatedButton(onPressed: () => open(ctx), child: const Text('open')))),
    ),
  );
  await t.pumpWidget(MaterialApp(
    home: Scaffold(
      extendBody: true,
      body: DockInsetScope(child: nested),
      bottomNavigationBar: const SizedBox(key: _bar, height: 80, child: ColoredBox(color: Colors.green)),
    ),
  ));
  await t.tap(find.text('open'));
  await t.pumpAndSettle();
}

// Sheets cover the tab bar: they end at the screen bottom, with no gap of the bar's height.
const _screenBottom = 800.0;

void _coversBar() => expect(find.byKey(_bar).hitTestable(), findsNothing);

void main() {
  tearDown(Get.reset);

  testWidgets('showDockSheet edit-name style sheet sits at the screen bottom, over the tab bar', (t) async {
    await _open(t, (c) => showDockSheet<void>(
          c,
          backgroundColor: Colors.transparent,
          builder: (_) => const Material(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(height: 120),
              SizedBox(height: 48, child: Text('Save')),
              SizedBox(height: 48, child: Text('Cancel')),
            ]),
          ),
        ));
    expect(t.getBottomLeft(find.text('Cancel')).dy, lessThanOrEqualTo(_screenBottom));
    expect(t.getBottomLeft(find.text('Cancel')).dy, greaterThan(_screenBottom - 48));
    expect(find.text('Save').hitTestable(), findsOneWidget);
    _coversBar();
  });

  testWidgets('nearest confirm covers the tab bar and its buttons work', (t) async {
    await _open(t, (c) => NearestConfirmSheet.show(c, itemLabel: 'stay', onConfirm: () {}));
    expect(t.getBottomLeft(find.text('Not Now')).dy, lessThanOrEqualTo(_screenBottom));
    expect(find.text('Not Now').hitTestable(), findsOneWidget);
    _coversBar();
    await t.tap(find.text('Not Now'));
    await t.pumpAndSettle();
    expect(find.text('Not Now'), findsNothing);
    expect(find.byKey(_bar), findsOneWidget);
  });

  testWidgets('stay pin sheet sits at the screen bottom, over the tab bar', (t) async {
    final stay = StayNearbyModel(id: 's', name: 'Deodar Cottage', latitude: 29.3, longitude: 79.5, minPricePerNight: 3600, distanceKm: 1, isActive: true);
    await _open(t, (c) => StayBottomSheet.show(c, stay));
    final sheet = find.byType(StayBottomSheet);
    expect(sheet, findsOneWidget);
    expect(t.getBottomLeft(sheet).dy, moreOrLessEquals(_screenBottom, epsilon: 0.5));
    _coversBar();
  });

  testWidgets('view list sheet sits at the screen bottom, over the tab bar', (t) async {
    final guest = Get.put(StayGuestController());
    await _open(t, (c) => StayNearbyListSheet.show(c, guest));
    final sheet = find.byType(StayNearbyListSheet);
    expect(sheet, findsOneWidget);
    expect(t.getBottomLeft(sheet).dy, moreOrLessEquals(_screenBottom, epsilon: 0.5));
    _coversBar();
  });
}
