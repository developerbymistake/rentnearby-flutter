import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/location_controller.dart';
import 'package:bakhli/controllers/report_controller.dart';
import 'package:bakhli/controllers/tab_config_controller.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/buddy/buddies/widgets/block_dialog.dart';
import 'package:bakhli/features/buddy/expenses/controllers/expense_sheet_controller.dart';
import 'package:bakhli/features/buddy/expenses/expense_strings.dart';
import 'package:bakhli/features/buddy/expenses/widgets/expense_sheet.dart';
import 'package:bakhli/features/buddy/expenses/widgets/share_earlier_sheet.dart';
import 'package:bakhli/features/stay/guest/stay_filter_sort_sheet.dart';
import 'package:bakhli/features/stay/guest/v2/stay_landing_controller_v2.dart';
import 'package:bakhli/features/stay/models/stay_type_model.dart';
import 'package:bakhli/features/owner_core/onboarding/owner_city_search.dart';
import 'package:bakhli/features/stay/stay_types_controller.dart';
import 'package:bakhli/features/taxi/requests/widgets/driver_withdraw_sheet.dart';
import 'package:bakhli/features/taxi/setup/taxi_route_city_sheet.dart';
import 'package:bakhli/features/trip/data/trip_city_catalog.dart';
import 'package:bakhli/features/trip/models/trip_city_model.dart';
import 'package:bakhli/features/trip/models/trip_spot_model.dart';
import 'package:bakhli/features/trip/widgets/trip_city_sheet.dart';
import 'package:bakhli/features/trip/widgets/trip_spot_detail_sheet.dart';
import 'package:bakhli/models/city_model.dart';
import 'package:bakhli/widgets/location_search_sheet.dart';
import 'package:bakhli/widgets/location_switch_sheet.dart';
import 'package:bakhli/widgets/report_listing_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../e2e_journeys/nearby/nearby_support.dart';
import '../features/buddy/expenses/expenses_fixtures.dart';
import '../support/keyboard_probe.dart';
import '../support/page_keyboard_probe.dart';
import '../support/real_phone.dart';

// FIX-4b: every sheet that had its own keyboard height math now opens through the AppSheet host with a fixed panel:
// per keyboard frame the panel keeps its height, never jumps, and its CTA (or search field) stays above the keyboard.

late BuildContext _ctx;

Future<void> _open(WidgetTester t, Size size, Future<Object?> Function(BuildContext) open) async {
  await pumpPhone(
    t,
    Scaffold(
      resizeToAvoidBottomInset: false,
      body: Builder(builder: (c) {
        _ctx = c;
        return const SizedBox.expand();
      }),
    ),
    size: size,
    devicePixelRatio: 1.5,
  );
  open(_ctx);
  await t.pump();
  await t.pump(const Duration(milliseconds: 700));
  await settlePhone(t);
  expect(t.takeException(), isNull);
}

class _Catalog extends TripCityCatalog {
  final list = [
    for (var i = 1; i <= 24; i++)
      TripCityModel(cityKey: i, name: 'City $i', districtName: 'Nainital', stateName: 'Uttarakhand', latitude: 1, longitude: 1, isPopularDestination: i == 1),
  ];
  @override
  void warmFromDisk() {}
  @override
  bool get hasData => true;
  @override
  Future<List<TripCityModel>> load({bool force = false}) async => list;
  @override
  List<TripCityModel> search(String q) => TripCitySearch.filter(list, q);
  @override
  List<TripCityModel> popular({String? stateName}) => list.where((c) => c.isPopularDestination).toList();
}

class _Loc extends JLoc {
  @override
  Future<List<CityModel>> loadCitiesForDistrict(String districtId, {bool forceRefresh = false}) => Future.value([
        for (var i = 0; i < 20; i++) CityModel(id: 'c$i', districtId: districtId, name: 'Town $i', latitude: 29.3, longitude: 79.5),
      ]);

  @override
  Future<List<DistrictModel>> loadAllDistricts({bool forceRefresh = false}) => Future.value([DistrictModel(id: 'nt', name: 'Nainital', stateName: 'Uttarakhand')]);
}

class _Reports extends ReportController {
  @override
  // ignore: must_call_super
  void onInit() {
    reportReasons.value = [ReportReasonModel(id: 'r0', name: 'Wrong price')];
  }

  @override
  Future<void> loadReportReasons() async {}
}

class _Types extends StayTypesController {
  _Types() {
    types.value = const [StayTypeModel(id: 'h', name: 'Homestay', sortOrder: 1)];
  }
}

void _locBase() {
  final loc = Get.put<LocationController>(_Loc());
  loc.selectedDistrict.value = DistrictModel(id: 'nt', name: 'Nainital', stateName: 'Uttarakhand');
  Get.put<AuthController>(JAuth());
  Get.put<TabConfigController>(JTabs());
}

Finder get _panel3D => find.byKey(Sheet3D.panelKey);
Finder get _field => find.byType(TextField);

const _sizes = [Size(320, 640), Size(360, 800), Size(411, 891)];

String _label(Size s) => '${s.width.toInt()}x${s.height.toInt()}';

void main() {
  setUpAll(loadRealFonts);
  tearDown(() {
    resetExpenseFakes();
    Get.reset();
  });

  for (final size in _sizes) {
    final at = _label(size);

    testWidgets('expense page: header still, Save rides the keyboard, title above it at $at', (t) async {
      registerFakes();
      await _open(t, size, (c) => ExpenseSheet.show(c, ExpenseSheetSetup.fromList(sheetList())));
      ExpenseSheet.debugLast!.blurPad();
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.byKey(ExpenseSheet.titleKey));
      await t.pump();
      await probePageKeyboardFrames(
        t,
        header: find.text(ExpenseStrings.addTitle),
        cta: find.byKey(ExpenseSheet.saveKey),
        field: find.byKey(ExpenseSheet.titleKey),
        inset: probeInset,
      );
      await t.pump(const Duration(seconds: 6));
    });

    testWidgets('share earlier sheet (root navigator): fixed panel, Share above the keyboard at $at', (t) async {
      registerFakes();
      final l = lateList();
      await _open(t, size, (c) => ShareEarlierSheet.show(c, tripId: l.tripId, prompt: l.latePrompt!, travellers: l.travellers));
      await probeKeyboardFrames(t, panel: find.byType(ShareEarlierSheet), cta: find.byKey(ShareEarlierSheet.submitKey));
      await t.pump(const Duration(seconds: 6));
    });

    testWidgets('trip city sheet: height from the closed room, search above the keyboard at $at', (t) async {
      Get.put<TripCityCatalog>(_Catalog(), permanent: true);
      await _open(t, size, (c) => TripCitySheet.pick(c, afterCity: 'City 1', inTrip: {1}));
      await probeKeyboardFrames(t, panel: find.byType(TripCitySheet), cta: _field, field: _field, header: find.text('Add a city'), pinnedTop: true);
    });

    testWidgets('location switch sheet: fixed panel, search above the keyboard at $at', (t) async {
      _locBase();
      await _open(t, size, (c) => LocationSwitchSheet.pick(c));
      await probeKeyboardFrames(t, panel: _panel3D, cta: _field, field: _field, header: find.text('Pick a city'));
    });

    testWidgets('location search sheet: fixed panel, search above the keyboard at $at', (t) async {
      _locBase();
      await _open(t, size, (c) => LocationSearchSheet.show(c, search: (q, token) async => const []));
      await probeKeyboardFrames(t, panel: _panel3D, cta: _field, field: _field, header: find.text('Search location'));
    });

    testWidgets('stay city search sheet: fixed panel, search above the keyboard at $at', (t) async {
      Get.put<TripCityCatalog>(_Catalog(), permanent: true);
      await _open(t, size, (c) => StayCitySearchSheet.pick(c));
      await probeKeyboardFrames(t, panel: _panel3D, cta: _field, field: _field, header: find.text(StayCitySearchStrings.sheetTitle));
    });

    testWidgets('taxi route city sheet: fixed panel, search above the keyboard at $at', (t) async {
      Get.put<TripCityCatalog>(_Catalog(), permanent: true);
      await _open(t, size, (c) => TaxiRouteCitySheet.pick(c, title: 'From'));
      await probeKeyboardFrames(t, panel: _panel3D, cta: _field, field: _field, header: find.text('From'));
    });

    testWidgets('report listing sheet: fixed panel, Submit above the keyboard at $at', (t) async {
      Get.put<ReportController>(_Reports());
      await _open(t, size, (c) async {
        await ReportListingSheet.show(c, listingId: 'x', listingType: 'Stay');
        return null;
      });
      await probeKeyboardFrames(
        t,
        panel: find.byType(ReportListingSheet),
        cta: find.text('Submit'),
        field: _field,
        header: find.text('Report this listing'),
      );
    });

    testWidgets('driver withdraw sheet: hug panel held, Confirm above the keyboard at $at', (t) async {
      await _open(t, size, (c) => DriverWithdrawSheet.show(c, travellerName: 'Aarav', range: '18 to 26 Dec'));
      await probeKeyboardFrames(
        t,
        panel: find.descendant(of: find.byType(DriverWithdrawSheet), matching: find.byType(AppSheetHold)),
        cta: find.byKey(const ValueKey('driver_withdraw_confirm')),
      );
    });

    testWidgets('stay filter sheet: panel keeps its height, Apply above the keyboard at $at', (t) async {
      Get.put<StayTypesController>(_Types());
      await _open(t, size, (c) async {
        await StayFilterSortSheet.show(c, controller: StayLandingControllerV2());
        return null;
      });
      await probeKeyboardFrames(t, panel: _panel3D, cta: find.text('Apply'));
    });

    testWidgets('trip spot detail sheet: frame keeps its height, action above the keyboard at $at', (t) async {
      final spot = TripSpotModel(id: 'a', source: 'osm', name: 'Naini Lake', latitude: 29.38, longitude: 79.45, category: 'lake', visitMinutes: 90);
      await _open(t, size, (c) async {
        await TripSpotDetailSheet.show(c, spot: spot, selected: false, locked: false, onToggle: () {});
        return null;
      });
      await probeKeyboardFrames(
        t,
        panel: find.ancestor(of: find.byType(TripSpotDetailSheet), matching: find.byType(SizedBox)).first,
        cta: find.byType(GradientPillButton),
      );
    });
  }

  testWidgets('trip city sheet keeps one height after the keyboard opened and closed', (t) async {
    Get.put<TripCityCatalog>(_Catalog(), permanent: true);
    await _open(t, const Size(360, 800), (c) => TripCitySheet.pick(c, inTrip: {1}));
    final closed = t.getRect(find.byType(TripCitySheet));
    await t.showKeyboard(_field);
    await setKeyboardInset(t, probeInset);
    expect(t.getSize(find.byType(TripCitySheet)).height, closeTo(closed.height, 0.5));
    await setKeyboardInset(t, 0);
    expect(t.getRect(find.byType(TripCitySheet)), closed);
  });

  testWidgets('location switch sheet height never passes the room above the dock (no gap under the panel)', (t) async {
    _locBase();
    await _open(t, const Size(320, 640), (c) => LocationSwitchSheet.pick(c));
    final panel = t.getRect(_panel3D);
    final sheet = t.getRect(find.byType(LocationSwitchSheet));
    expect(panel.bottom, closeTo(sheet.bottom, 0.5), reason: 'the white panel reaches the bottom of the sheet');
    expect(sheet.bottom, closeTo(640, 0.5));
  });

  for (final size in const [Size(320, 640), Size(360, 800)]) {
    testWidgets('a Dialog3D with a note field sits above the keyboard in every frame at ${_label(size)}', (t) async {
      final note = TextEditingController();
      addTearDown(note.dispose);
      const primary = ValueKey('dialog_primary');
      await _open(
        t,
        size,
        (c) => Dialog3D.show<bool>(
          c,
          builder: (_) => Dialog3D(
            tone: ListingTone.coral,
            art: ListingArt.warning,
            title: 'Report this plan?',
            body: 'Pick a reason. Our team reviews every report.',
            content: ReportNoteField(controller: note),
            primaryKey: primary,
            primaryLabel: 'Report',
            onPrimary: () {},
            secondaryLabel: 'Cancel',
            onSecondary: () {},
          ),
        ),
      );
      final closed = t.getRect(find.byKey(primary));
      final fits = size.height >= 800;
      await t.showKeyboard(find.byType(TextField));
      await animateKeyboardInset(t, from: 0, to: probeInset, onFrame: (kb) {
        if (fits) expect(t.getRect(find.byKey(primary)).bottom, lessThanOrEqualTo(size.height - kb + 0.5), reason: 'the dialog button is above the keyboard (inset $kb)');
      });
      await t.pump(const Duration(milliseconds: 300));
      final field = t.getRect(find.byType(TextField));
      expect(field.top, greaterThanOrEqualTo(-0.5), reason: 'the note field is on screen');
      expect(field.bottom, lessThanOrEqualTo(size.height - probeInset + 0.5), reason: 'the note field is above the keyboard');
      await animateKeyboardInset(t, from: probeInset, to: 0);
      await t.pump(const Duration(milliseconds: 300));
      expect(t.getRect(find.byKey(primary)), closed, reason: 'the dialog is back in the centre');
    });
  }
}
