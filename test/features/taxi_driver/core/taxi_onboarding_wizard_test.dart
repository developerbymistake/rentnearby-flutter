
import 'package:bakhli/features/owner_core/onboarding/owner_city_search.dart';
import 'package:bakhli/features/outings/create/create_strings.dart';
import 'package:bakhli/features/map_howto/pin_howto.dart';
import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/features/trip/data/trip_city_catalog.dart';
import 'package:bakhli/features/trip/models/trip_city_model.dart';
import 'package:maplibre_gl/maplibre_gl.dart' show LatLng;
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/location_controller.dart';
import 'package:bakhli/design/extra/ext_stay_owner.dart';
import 'package:bakhli/features/taxi_driver/strings/taxi_photo_strings.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_taxi_owner.dart';
import 'package:bakhli/features/owner_core/plan/plan_keys.dart';
import 'package:bakhli/features/taxi/models/taxi_owner_model.dart' hide TaxiRoutePlace;
import 'package:bakhli/features/taxi/models/taxi_vehicle_type_model.dart';
import 'package:bakhli/features/taxi/setup/taxi_review_strings.dart';
import 'package:bakhli/features/taxi/setup/taxi_route_strings.dart';
import 'package:bakhli/features/taxi/setup/taxi_routes_form.dart';
import 'package:bakhli/features/taxi/setup/taxi_setup_controller.dart';
import 'package:bakhli/features/taxi/setup/taxi_vehicle_screen.dart';
import 'package:bakhli/features/taxi/taxi_option_sets.dart';
import 'package:bakhli/features/taxi/taxi_vehicle_types_controller.dart';
import 'package:bakhli/features/taxi_driver/strings/taxi_setup_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/page_keyboard_probe.dart';
import '../../../support/real_phone.dart';
import 'taxi_setup_fixtures.dart';

class _Types extends TaxiVehicleTypesController {
  @override
  // ignore: must_call_super
  void onInit() {
    types.value = const [TaxiVehicleTypeModel(id: 'v3', name: 'Maruti Ertiga', category: 'MUV', defaultSeats: 7, sortOrder: 1)];
  }

  @override
  Future<void> load() async {}
}

class _Wizard extends SetupTaxi {
  _Wizard(super.model, {this.submitFails = 0, this.submitError, this.afterLoad});
  int submitFails;
  final String? submitError;
  final TaxiOwnerModel? afterLoad;
  final calls = <String>[];
  final routePayloads = <List<Map<String, dynamic>>>[];

  @override
  Future<bool> load() async {
    if (submitError != null) {
      calls.add('load');
      if (afterLoad != null) taxi.value = afterLoad;
    }
    return true;
  }

  @override
  Future<bool> saveBasic(Map<String, dynamic> body) async {
    calls.add('basic');
    return true;
  }

  @override
  Future<bool> saveRoutes(List<Map<String, dynamic>> routes, {bool quietLimit = false}) async {
    calls.add('routes');
    routePayloads.add(routes);
    final t = taxi.value!;
    taxi.value = setupTaxi(
      step1: true,
      identity: t.identityDone,
      routes: [for (var i = 0; i < routes.length; i++) setupRoute('s$i', routes[i]['fromName'] as String, routes[i]['toName'] as String, routes[i]['fare'] as int)],
      rate: t.localDayRate,
      km: t.localDayKm,
    );
    return true;
  }

  @override
  Future<bool> saveLocalRate({int? dayRate, int? kmPerDay}) async {
    calls.add('rate');
    final t = taxi.value!;
    taxi.value = setupTaxi(step1: true, identity: t.identityDone, routes: t.routes, rate: dayRate, km: kmPerDay);
    return true;
  }

  @override
  Future<bool> submit() async {
    calls.add('submit');
    if (submitFails > 0) {
      submitFails--;
      lastErrorType = submitError;
      return false;
    }
    return true;
  }
}

const _haldwani = TripCityModel(cityKey: 210108988, name: 'Haldwani', districtName: 'Nainital', stateName: 'Uttarakhand', latitude: 29.22, longitude: 79.51);
const _almora = TripCityModel(cityKey: 210003898, name: 'Almora', districtName: 'Almora', stateName: 'Uttarakhand', latitude: 29.6, longitude: 79.66);

_Wizard _setUp(TaxiOwnerModel? model, {int submitFails = 0, bool canCorrect = false, String? submitError, TaxiOwnerModel? afterLoad}) {
  setUpTaxiSetup(model, canCorrect: canCorrect);
  Get.put<TaxiVehicleTypesController>(_Types());
  Get.put<TripCityCatalog>(TripCityCatalog()..seedForTest(const [_haldwani, _almora]), permanent: true);
  Get.delete<TaxiSetupController>(force: true);
  return Get.put<TaxiSetupController>(_Wizard(model, submitFails: submitFails, submitError: submitError, afterLoad: afterLoad)) as _Wizard;
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 150));
  }
}

Future<void> _open(WidgetTester t) async {
  await t.pumpWidget(const SizedBox.shrink());
  await pumpPhone(t, const TaxiVehicleScreen(onboarding: true), size: const Size(392, 1500), toastHost: true);
  await _settle(t);
}

Future<void> _openOverMain(WidgetTester t, _Wizard c) async {
  c.mainBelow = true;
  await t.pumpWidget(const SizedBox.shrink());
  await pumpPhone(t, const Text('HOME'), size: const Size(392, 1500), toastHost: true);
  Get.key.currentState!.push(MaterialPageRoute<void>(settings: const RouteSettings(name: AppRoutes.main), builder: (_) => const Text('MAIN')));
  await _settle(t);
  Get.key.currentState!.push(MaterialPageRoute<void>(builder: (_) => const TaxiVehicleScreen(onboarding: true)));
  await _settle(t);
}

Future<void> _close(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 11));
}

Future<void> _tapText(WidgetTester t, String text) async {
  await t.ensureVisible(find.text(text).first);
  await t.pump();
  await t.tap(find.text(text).first, warnIfMissed: false);
  await t.pump(const Duration(milliseconds: 500));
}

const _routeHeading = TaxiSetupStrings.routeTitleOne;
const _rateHeading = TaxiSetupStrings.rateTitle;

Future<void> _tapBack(WidgetTester t) async {
  await t.tap(find.byKey(TaxiWizardKeys.back));
  await _settle(t);
}

Future<void> _next(WidgetTester t) async {
  await _tapText(t, TaxiSetupStrings.next);
  await _settle(t);
}

Future<void> _submitAndAnswer(WidgetTester t, String answer) async {
  await _tapText(t, TaxiSetupStrings.submit);
  await _settle(t);
  expect(find.text(TaxiReviewStrings.confirmTitle), findsOneWidget);
  expect(find.text(TaxiReviewStrings.confirmBody), findsOneWidget);
  await _tapText(t, answer);
  await _settle(t);
}

Future<void> _editCard(WidgetTester t, int index) async {
  final edit = find.text(TaxiReviewStrings.edit).at(index);
  await t.ensureVisible(edit);
  await t.pump();
  await t.tap(edit, warnIfMissed: false);
  await _settle(t);
}

Future<void> _fillAlmora(WidgetTester t) async {
  await _tapText(t, TaxiRouteStrings.chooseCity);
  await settlePhone(t);
  await t.tap(find.text('Almora').last);
  await settlePhone(t);
  await _tapText(t, 'One way');
  await t.enterText(find.byType(EditableText).first, '2400');
  await t.pump();
}

TaxiOwnerModel _ready({int? rate = 2500, int? km = 120}) =>
    setupTaxi(step1: true, identity: true, routes: [setupRoute('r1', 'Haldwani', 'Almora', 2400)], rate: rate, km: km);

void main() {
  tearDown(tearDownTaxiSetup);

  test('the wizard has seven steps (Taxi photos is step 2) and the last one is Review', () {
    expect(TaxiWizardStep.onboardingFlow, hasLength(7));
    expect(TaxiWizardStep.onboardingFlow[1], TaxiWizardStep.photos);
    expect(TaxiWizardStep.onboardingFlow.last, TaxiWizardStep.review);
    expect(TaxiWizardStep.editFlow, [TaxiWizardStep.vehicle, TaxiWizardStep.driver, TaxiWizardStep.base]);
  });

  test('Review lines follow mock P7: name · licence added, phone when no name, arrow route', () {
    expect(TaxiReviewStrings.stepLine, 'Step 6 of 6 · Check everything, then send');
    expect(TaxiReviewStrings.driverLine(lead: 'Ramesh', licence: true), 'Ramesh · licence added');
    expect(TaxiReviewStrings.driverLine(lead: 'Ramesh', licence: false), 'Ramesh');
    expect(TaxiReviewStrings.driverLine(lead: '+91 9876511223', licence: true), '+91 9876511223 · licence added');
    expect(TaxiReviewStrings.driverLine(lead: null, licence: true), 'Licence added');
    expect(TaxiReviewStrings.driverLine(lead: ' ', licence: false), '');
    expect(TaxiReviewStrings.routeLine('Haldwani', 'Nainital'), 'Haldwani → Nainital');
  });

  test('onboarding route form is capped at the free plan value', () {
    final c = _setUp(setupTaxi(step1: true, identity: true));
    final form = TaxiRoutesFormController(onboarding: true)..seed(c.taxi.value);
    expect(form.max, PlanKeys.freeSeed[PlanKey.routes]);
    expect(form.max, 1);
    expect(form.formOpen, isTrue);
    form.dispose();
    expect(TaxiRoutesFormController(onboarding: false).max, 10);
  });

  test('onboarding: a saved route opens filled in the form, never as a list row, and validate keeps its key', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    final route = setupRoute('r1', 'Haldwani', 'Almora', 2400);
    final c = _setUp(setupTaxi(step1: true, identity: true, routes: [route]));
    final form = TaxiRoutesFormController(onboarding: true)..seed(c.taxi.value);
    expect(form.routes, isEmpty);
    expect(form.formOpen, isTrue);
    expect(form.to?.name, 'Almora');
    expect(form.fareCtrl.text, '2400');
    expect(form.tripType, 'OneWay');
    expect(form.validate(), isTrue);
    expect(form.payload(), hasLength(1));
    expect(form.payload().toString(), TaxiRoutesFormController.keyOf([route]));
    form.openSingle();
    expect(form.formOpen, isTrue);
    expect(form.routes, isEmpty);
    expect(form.to?.name, 'Almora');
    form.dispose();

    final manage = TaxiRoutesFormController(onboarding: false)..seed(c.taxi.value);
    expect(manage.routes, hasLength(1), reason: 'Manage routes keeps its list');
    expect(manage.formOpen, isTrue);
    expect(manage.to, isNull);
    manage.dispose();
  });

  test('onboarding: an empty form fails validate and stays open', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    final c = _setUp(setupTaxi(step1: true, identity: true));
    final form = TaxiRoutesFormController(onboarding: true)..seed(c.taxi.value);
    expect(form.validate(), isFalse);
    expect(form.formOpen, isTrue);
    expect(form.routes, isEmpty);
    expect(form.ring, TaxiRouteRing.to);
    form.dispose();
  });

  testWidgets('a resumed draft opens on the Route page: one form, Next, no list, meter or add row', (t) async {
    _setUp(setupTaxi(step1: true, identity: true));
    await _open(t);
    expect(find.text(_routeHeading), findsOneWidget);
    expect(find.text(TaxiSetupStrings.addOneRoute), findsOneWidget);
    expect(find.byKey(const ValueKey('routes_meter_chip')), findsNothing);
    expect(find.byKey(const ValueKey('routes_add_locked')), findsNothing);
    expect(find.byKey(const ValueKey('routes_footer_meter')), findsNothing);
    expect(find.text('Add another route'), findsNothing);
    expect(find.text('Add route'), findsNothing);
    expect(find.textContaining('on Free'), findsNothing);
    expect(find.textContaining('Plus'), findsNothing);
    expect(find.textContaining('Upgrade'), findsNothing);
    expect(find.byType(TaxiRouteCard3D), findsNothing);
    expect(find.text(TaxiSetupStrings.routeNumber(1)), findsNothing, reason: 'mock TD5: no card title, one flat form');
    expect(find.text(TaxiSetupStrings.next), findsOneWidget);
    expect(find.text(TaxiSetupStrings.save), findsNothing);
    await _close(t);
  });

  testWidgets('Next saves the one route and moves on; Back shows the same form filled; an unchanged route is not sent again', (t) async {
    final c = _setUp(setupTaxi(step1: true, identity: true));
    await _open(t);
    await _fillAlmora(t);
    await _next(t);
    expect(c.calls, ['routes']);
    expect(c.routePayloads.single, hasLength(1));
    expect(find.text(_rateHeading), findsOneWidget);

    await _tapBack(t);
    await _settle(t);
    expect(find.text(_routeHeading), findsOneWidget);
    expect(find.byType(TaxiRouteCard3D), findsNothing, reason: 'no list row in onboarding');
    expect(find.text('Almora'), findsOneWidget);
    expect(find.text('2400'), findsOneWidget);
    expect(find.text(TaxiSetupStrings.next), findsOneWidget);

    await _next(t);
    expect(c.calls, ['routes'], reason: 'unchanged route is not sent again');
    expect(find.text(_rateHeading), findsOneWidget);
    await _close(t);
  });

  testWidgets('a saved route reopens filled with no Edit or Delete row', (t) async {
    final c = _setUp(_ready());
    await _open(t);
    expect(find.text(_rateHeading), findsOneWidget);
    await t.binding.handlePopRoute();
    await _settle(t);
    expect(find.text(_routeHeading), findsOneWidget);
    expect(find.byType(TaxiRouteCard3D), findsNothing);
    expect(find.byIcon(Icons.edit_rounded), findsNothing);
    expect(find.text('Almora'), findsOneWidget);
    expect(find.text('2400'), findsOneWidget);
    await _next(t);
    expect(c.calls, isEmpty);
    expect(find.text(_rateHeading), findsOneWidget);
    await _close(t);
  });

  testWidgets('the Rate page shows Next; Next saves the rate and opens Review with the five cards', (t) async {
    final c = _setUp(_ready(rate: null, km: null));
    await _open(t);
    expect(find.text(_rateHeading), findsOneWidget);
    expect(find.text(TaxiSetupStrings.submit), findsNothing);
    await t.enterText(find.byType(EditableText).at(0), '2500');
    await t.enterText(find.byType(EditableText).at(1), '120');
    await t.pump();
    await _next(t);
    expect(c.calls, ['rate']);
    expect(find.text(TaxiReviewStrings.sub), findsOneWidget);
    expect(find.text(TaxiSetupStrings.submit), findsOneWidget);
    for (final step in [TaxiWizardStep.vehicle, TaxiWizardStep.photos, TaxiWizardStep.driver, TaxiWizardStep.base, TaxiWizardStep.route, TaxiWizardStep.rate]) {
      expect(find.byKey(TaxiWizardKeys.reviewRow(step)), findsOneWidget);
    }
    expect(find.byType(SummaryRow3D), findsNothing, reason: 'mock TD7: text only rows');
    expect(find.text(TaxiReviewStrings.edit), findsNWidgets(6));
    expect(find.text('No photos yet'), findsOneWidget);
    expect(find.text('Maruti Ertiga'), findsNWidgets(2), reason: 'review head and Vehicle row');
    expect(find.text('6 seats · UK 04 TA 2231'), findsOneWidget);
    expect(find.text('Pradeep Kumar · licence added'), findsOneWidget);
    expect(find.text(TaxiReviewStrings.sub), findsOneWidget);
    expect(find.text('Haldwani, Nainital'), findsOneWidget);
    expect(find.text('Haldwani → Almora · ₹2,400'), findsOneWidget);
    expect(find.text('₹2,500 · 120 km a day'), findsOneWidget);
    await _close(t);
  });

  testWidgets('a bad rate stays on the Rate page', (t) async {
    final c = _setUp(_ready(rate: null, km: null));
    await _open(t);
    await _next(t);
    expect(c.calls, isEmpty);
    expect(find.text(_rateHeading), findsOneWidget);
    await _close(t);
  });

  testWidgets('Submit asks first: Not now sends nothing, Send submits and lands on Home', (t) async {
    final c = _setUp(_ready());
    await _openOverMain(t, c);
    await _next(t);
    expect(find.text(TaxiReviewStrings.sub), findsOneWidget);
    await _submitAndAnswer(t, TaxiReviewStrings.notNow);
    expect(c.calls, isEmpty);
    expect(find.text(TaxiReviewStrings.confirmTitle), findsNothing);
    expect(find.text(TaxiReviewStrings.sub), findsOneWidget);
    await _submitAndAnswer(t, TaxiReviewStrings.send);
    expect(c.calls, ['submit']);
    expect(find.text('MAIN'), findsOneWidget);
    await _close(t);
  });

  testWidgets('a failed submit stays on Review and a retry submits again', (t) async {
    final c = _setUp(_ready(rate: null, km: null), submitFails: 1);
    await _openOverMain(t, c);
    expect(find.text(_rateHeading), findsOneWidget);
    await t.enterText(find.byType(EditableText).at(0), '2500');
    await t.enterText(find.byType(EditableText).at(1), '120');
    await t.pump();
    await _next(t);
    await _submitAndAnswer(t, TaxiReviewStrings.send);
    expect(c.calls, ['rate', 'submit']);
    expect(find.text(TaxiReviewStrings.sub), findsOneWidget);
    await _submitAndAnswer(t, TaxiReviewStrings.send);
    expect(c.calls, ['rate', 'submit', 'submit']);
    expect(find.text('MAIN'), findsOneWidget);
    await _close(t);
  });

  testWidgets('Edit Route opens the Route page and its Next saves and comes straight back to Review', (t) async {
    final c = _setUp(_ready());
    await _open(t);
    await _next(t);
    expect(find.text(TaxiReviewStrings.sub), findsOneWidget);
    await _editCard(t, 4);
    expect(find.text(_routeHeading), findsOneWidget);
    expect(find.text('Almora'), findsOneWidget);
    await t.enterText(find.byType(EditableText).first, '2600');
    await t.pump();
    await _next(t);
    expect(c.calls, ['routes']);
    expect(c.routePayloads.single.single['fare'], 2600);
    expect(find.text(TaxiReviewStrings.sub), findsOneWidget);
    expect(find.text('Haldwani → Almora · ₹2,600'), findsOneWidget);
    await _close(t);
  });

  testWidgets('Edit Day rate: Next saves the new rate and returns to Review', (t) async {
    final c = _setUp(_ready());
    await _open(t);
    await _next(t);
    await _editCard(t, 5);
    expect(find.text(_rateHeading), findsOneWidget);
    await t.enterText(find.byType(EditableText).at(0), '3000');
    await t.pump();
    await _next(t);
    expect(c.calls, ['rate']);
    expect(find.text(TaxiReviewStrings.sub), findsOneWidget);
    expect(find.text('₹3,000 · 120 km a day'), findsOneWidget);
    await _close(t);
  });

  testWidgets('Edit Driver with nothing changed: Next goes straight back to Review without saving', (t) async {
    final c = _setUp(_ready());
    await _open(t);
    await _next(t);
    await _editCard(t, 2);
    expect(find.text(TaxiSetupStrings.driverHeading), findsOneWidget);
    await _next(t);
    expect(find.text(TaxiReviewStrings.sub), findsOneWidget);
    expect(c.calls, isEmpty);
    await _close(t);
  });

  testWidgets('Back from an edit goes back to Review: on page 1 no menu, and a changed route is dropped', (t) async {
    final c = _setUp(_ready());
    await _open(t);
    await _next(t);
    await _editCard(t, 0);
    expect(find.text(TaxiSetupStrings.vehicleHeading), findsOneWidget);
    expect(find.byIcon(Icons.more_vert_rounded), findsNothing);
    expect(find.byKey(TaxiWizardKeys.back), findsOneWidget);
    await t.binding.handlePopRoute();
    await _settle(t);
    expect(find.text(TaxiReviewStrings.sub), findsOneWidget);

    await _editCard(t, 4);
    await t.enterText(find.byType(EditableText).first, '2900');
    await t.pump();
    await _tapBack(t);
    await _settle(t);
    expect(find.text(TaxiReviewStrings.sub), findsOneWidget);
    expect(find.text('Haldwani → Almora · ₹2,400'), findsOneWidget);
    await _editCard(t, 4);
    expect(find.text('2400'), findsOneWidget);
    expect(c.calls, isEmpty);
    await _close(t);
  });

  testWidgets('Back from Review goes to the Rate page', (t) async {
    _setUp(_ready());
    await _open(t);
    await _next(t);
    expect(find.text(TaxiReviewStrings.sub), findsOneWidget);
    await _tapBack(t);
    await _settle(t);
    expect(find.text(_rateHeading), findsOneWidget);
    await _close(t);
  });

  testWidgets('Back from the Rate page goes to the Route page and the typed rate survives', (t) async {
    final c = _setUp(setupTaxi(step1: true, identity: true, routes: [setupRoute('r1', 'Haldwani', 'Almora', 2400)]));
    await _open(t);
    await t.enterText(find.byType(EditableText).at(0), '3100');
    await t.pump();
    await t.binding.handlePopRoute();
    await _settle(t);
    expect(find.text(_routeHeading), findsOneWidget);
    await _next(t);
    expect(find.text(_rateHeading), findsOneWidget);
    expect(find.text('3100'), findsOneWidget);
    expect(c.calls, isEmpty);
    await _close(t);
  });

  testWidgets('page 1 of a gated draft shows the menu button and Back stays put without the one-time correction', (t) async {
    _setUp(null);
    await _open(t);
    expect(find.text(TaxiSetupStrings.vehicleHeading), findsOneWidget);
    expect(find.byIcon(Icons.more_vert_rounded), findsOneWidget);
    expect(find.byIcon(Icons.chevron_left_rounded), findsNothing);
    await t.binding.handlePopRoute();
    await _settle(t);
    expect(find.text(TaxiSetupStrings.vehicleHeading), findsOneWidget);
    await _close(t);
  });

  testWidgets('a retried Submit that answers TaxiLocked reloads and leaves the wizard once the taxi is under review', (t) async {
    final route = [setupRoute('r1', 'Haldwani', 'Almora', 2400)];
    final c = _setUp(
      _ready(),
      submitFails: 1,
      submitError: 'TaxiLocked',
      afterLoad: setupTaxi(status: TaxiStatus.pendingReview, step1: true, identity: true, routes: route, rate: 2500, km: 120),
    );
    await _openOverMain(t, c);
    expect(find.text(_rateHeading), findsOneWidget);
    await _next(t);
    await _submitAndAnswer(t, TaxiReviewStrings.send);
    expect(c.calls, ['submit', 'load']);
    expect((Get.find<AuthController>() as SetupAuth).refreshes, 1);
    expect(find.text('MAIN'), findsOneWidget);
    await _close(t);
  });

  testWidgets('a TaxiLocked Submit on a taxi that is not under review stays on Review', (t) async {
    final c = _setUp(_ready(), submitFails: 1, submitError: 'TaxiLocked');
    await _open(t);
    await _next(t);
    await _submitAndAnswer(t, TaxiReviewStrings.send);
    expect(c.calls, ['submit', 'load']);
    expect((Get.find<AuthController>() as SetupAuth).refreshes, 0);
    expect(find.text(TaxiReviewStrings.sub), findsOneWidget);
    await _close(t);
  });

  testWidgets('keyboard per frame on Vehicle (320x568 @1.3): header and steps fixed, the footer rides the keyboard, caret visible', (t) async {
    DS.applyApproved();
    addTearDown(DS.debugReset);
    _setUp(null);
    await t.pumpWidget(const SizedBox.shrink());
    await pumpPhone(t, const TaxiVehicleScreen(onboarding: true), size: pageProbeSize, textScale: pageProbeTextScale, toastHost: true);
    await _settle(t);
    final cta = find.byKey(OnbBottom.buttonKey);
    final field = find.byType(TextField).first;
    await t.ensureVisible(field);
    await t.pump();
    await probePageKeyboardFrames(t, header: find.byKey(TaxiWizardKeys.menu), stepBar: find.byType(OnbProgressBar), cta: cta, field: field);
    await _close(t);
  });

  for (final probe in [('Route fare', false, 0), ('Day rate', true, 0), ('Km per day', true, 1)]) {
    testWidgets('keyboard per frame on ${probe.$1} (320x568 @1.3): bar fixed, caret visible above the button', (t) async {
      DS.applyApproved();
      addTearDown(DS.debugReset);
      _setUp(probe.$2 ? _ready() : setupTaxi(step1: true, identity: true));
      await t.pumpWidget(const SizedBox.shrink());
      await pumpPhone(t, const TaxiVehicleScreen(onboarding: true), size: pageProbeSize, textScale: pageProbeTextScale, toastHost: true);
      await _settle(t);
      final field = find.byType(TextField).at(probe.$3);
      await t.ensureVisible(field);
      await t.pump();
      await probePageKeyboardFrames(t, header: find.byKey(TaxiWizardKeys.back), stepBar: find.byType(OnbProgressBar), cta: find.byKey(OnbBottom.buttonKey), field: field);
      expect(t.takeException(), isNull);
      await _close(t);
    });
  }

  group('ON-X taxi wizard frames (onboarding mock TD2..TD7)', () {
    const photo1 = TaxiPhotoItem(id: 'p1', url: 'https://res.cloudinary.com/x/p1.jpg');
    const photo2 = TaxiPhotoItem(id: 'p2', url: 'https://res.cloudinary.com/x/p2.jpg');
    TaxiOwnerModel vehicleDone({List<TaxiPhotoItem> photos = const []}) =>
        setupTaxi(step1: true, identity: false, plateUrl: 'https://res.cloudinary.com/x/plate.jpg', displayPhotos: photos);

    testWidgets('TD2 Vehicle: seven segment bar on step 1, no taxi photo block, Next opens Taxi photos', (t) async {
      _setUp(vehicleDone());
      await _open(t);
      expect(find.text(TaxiSetupStrings.vehicleHeading), findsOneWidget);
      final bar = t.widget<OnbProgressBar>(find.byType(OnbProgressBar));
      expect(bar.count, 7);
      expect(bar.index, 0);
      expect(find.text(TaxiPhotoStrings.displayTitle), findsNothing);
      expect(find.byKey(TaxiWizardKeys.menu), findsOneWidget);
      await _next(t);
      expect(find.text(TaxiPhotoStrings.photosTitle), findsOneWidget);
      expect(t.widget<OnbProgressBar>(find.byType(OnbProgressBar)).index, 1);
      await _close(t);
    });

    testWidgets('TDP1 Taxi photos empty: label, quiet Skip, 0 of 4, drop zone; Skip opens Driver details', (t) async {
      _setUp(vehicleDone());
      await _open(t);
      await _next(t);
      for (final s in [TaxiPhotoStrings.photosTitle, TaxiPhotoStrings.photosSub, TaxiPhotoStrings.photosLabel, TaxiSetupStrings.skip, TaxiPhotoStrings.cover, TaxiPhotoStrings.cameraOrGallery]) {
        expect(find.text(s), findsOneWidget, reason: s);
      }
      expect(find.bySemanticsLabel(RegExp('${TaxiPhotoStrings.addTaxiPhotos}, ${TaxiPhotoStrings.cameraOrGallery}')), findsWidgets);
      expect(TaxiOptionSets.maxPhotos, 4);
      expect(find.text('0 of 4'), findsOneWidget);
      expect(find.byKey(TaxiWizardKeys.photosDrop), findsOneWidget);
      await t.tap(find.byKey(TaxiWizardKeys.photosSkip));
      await _settle(t);
      expect(find.text(TaxiSetupStrings.driverHeading), findsOneWidget);
      await _close(t);
    });

    testWidgets('TDP2 Taxi photos saved: first is the Cover, remove on each, Add tile, N of 4; remove updates the meter', (t) async {
      final c = _setUp(vehicleDone(photos: const [photo1, photo2]));
      await _open(t);
      await _next(t);
      expect(find.byType(PhotoTile3D), findsNWidgets(2));
      expect(find.text(TaxiPhotoStrings.cover), findsOneWidget);
      expect(find.byTooltip(TaxiPhotoStrings.removePhoto), findsNWidgets(2));
      expect(find.byKey(TaxiWizardKeys.photosAdd), findsOneWidget);
      expect(find.text('2 of 4'), findsOneWidget);
      await t.tap(find.byTooltip(TaxiPhotoStrings.removePhoto).first);
      await _settle(t);
      expect(find.text('1 of 4'), findsOneWidget);
      expect(find.text(TaxiPhotoStrings.cover), findsOneWidget, reason: 'the next photo becomes the cover');
      expect(c.calls, isEmpty, reason: 'nothing is saved before the base save point');
      await _close(t);
    });

    testWidgets('TDP3 Taxi photos at the limit: 4 of 4, no Add tile, the first is still the Cover', (t) async {
      const full = [
        photo1,
        photo2,
        TaxiPhotoItem(id: 'p3', url: 'https://res.cloudinary.com/x/p3.jpg'),
        TaxiPhotoItem(id: 'p4', url: 'https://res.cloudinary.com/x/p4.jpg'),
      ];
      _setUp(vehicleDone(photos: full));
      await _open(t);
      await _next(t);
      expect(find.byType(PhotoTile3D), findsNWidgets(4));
      expect(find.text('4 of 4'), findsOneWidget);
      expect(find.byKey(TaxiWizardKeys.photosAdd), findsNothing);
      expect(find.text(TaxiPhotoStrings.cover), findsOneWidget);
      expect(TaxiPhotoStrings.upTo(TaxiOptionSets.maxPhotos), 'You can add up to 4 photos.');
      await _close(t);
    });

    testWidgets('TD3 Driver details: short helpers from the mock, toggle on, Next validates the licence', (t) async {
      _setUp(vehicleDone());
      await _open(t);
      await _next(t);
      await t.tap(find.byKey(TaxiWizardKeys.photosSkip));
      await _settle(t);
      for (final s in [TaxiSetupStrings.driverHeading, TaxiSetupStrings.driverSub, TaxiSetupStrings.dlShortHelp, TaxiSetupStrings.keptShort, 'Same as my login number', TaxiSetupStrings.contactNote]) {
        expect(find.text(s), findsWidgets, reason: s);
      }
      for (final s in [TaxiSetupStrings.licenceNumber, TaxiSetupStrings.dateOfBirth, TaxiSetupStrings.phone, 'WhatsApp Number']) {
        expect(find.text('$s *'), findsOneWidget, reason: '$s is required');
      }
      expect(find.byType(FormSectionCard), findsNothing);
      await _next(t);
      expect(find.text(TaxiSetupStrings.driverHeading), findsOneWidget, reason: 'licence required');
      await _close(t);
    });

    testWidgets('TD4g Base with no GPS: full-screen map step, wait text, confirm card, no 500 m claim', (t) async {
      _setUp(_ready(), canCorrect: false);
      Get.find<LocationController>().userLocation.value = null;
      await _open(t);
      await _next(t);
      await _editCard(t, 3);
      expect(find.byKey(TaxiWizardKeys.baseCard), findsOneWidget);
      expect(find.text(TaxiSetupStrings.baseHeading), findsOneWidget);
      expect(find.text(TaxiSetupStrings.gettingLocation), findsOneWidget);
      expect(find.text(TaxiSetupStrings.waitingGps), findsOneWidget);
      expect(find.text(TaxiSetupStrings.confirmLocation), findsOneWidget);
      expect(find.text('Search city or place'), findsOneWidget);
      expect(find.textContaining('500 m'), findsNothing);
      expect(find.byType(OnbProgressBar), findsOneWidget);
      expect(t.widget<OnbProgressBar>(find.byType(OnbProgressBar)).index, 3);
      await _close(t);
    });

    testWidgets('Base search picks an Atlas city like the stay pin and puts the pin there', (t) async {
      _setUp(_ready(), canCorrect: false);
      Get.delete<TripCityCatalog>(force: true);
      Get.put<TripCityCatalog>(
          TripCityCatalog()..seedForTest(const [TripCityModel(cityKey: 1, name: 'Mukhani', stateName: 'Uttarakhand', latitude: 29.2180, longitude: 79.5185)]),
          permanent: true);
      addTearDown(() => Get.delete<TripCityCatalog>(force: true));
      await _open(t);
      await _next(t);
      await _editCard(t, 3);
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(seconds: 1)); // the "saved" toasts cover the bar
      }
      await t.tap(find.byType(StayCitySearchBar));
      await _settle(t);
      await t.enterText(find.descendant(of: find.byType(StayCitySearchSheet), matching: find.byType(TextField)), 'Mukhani');
      await t.pump(const Duration(milliseconds: 600));
      await _settle(t);
      await t.tap(find.descendant(of: find.byType(SheetListRow), matching: find.text('Mukhani')));
      await _settle(t);
      final dynamic state = t.state(find.byType(TaxiVehicleScreen));
      expect((state.selectedLocation as LatLng).latitude, closeTo(29.2180, 1e-6));
      expect((state.selectedLocation as LatLng).longitude, closeTo(79.5185, 1e-6));
      expect(find.text('Mukhani'), findsOneWidget);
      await _close(t);
    });

    testWidgets('TD7 Review lists Taxi photos with the count', (t) async {
      _setUp(setupTaxi(step1: true, identity: true, routes: [setupRoute('r1', 'Haldwani', 'Almora', 2400)], rate: 2500, km: 120, displayPhotos: const [photo1, photo2]));
      await _open(t);
      await _next(t);
      expect(find.text(TaxiReviewStrings.photos), findsOneWidget);
      expect(find.text('2 photos · first is the cover'), findsOneWidget);
      await _editCard(t, 1);
      expect(find.text(TaxiPhotoStrings.photosTitle), findsOneWidget);
      await _close(t);
    });

    for (final frame in ['TD2', 'TDP1', 'TDP2', 'TD3', 'TD4g', 'TD5', 'TD6', 'TD7']) {
      testWidgets('golden $frame at 360x800', (t) async {
        const fromReady = {'TD4g', 'TD5', 'TD6', 'TD7'};
        _setUp(fromReady.contains(frame) ? _ready() : vehicleDone(photos: frame == 'TDP2' ? const [photo1, photo2] : const []));
        if (frame == 'TD4g') Get.find<LocationController>().userLocation.value = null;
        await t.pumpWidget(const SizedBox.shrink());
        await pumpPhone(t, const TaxiVehicleScreen(onboarding: true), size: const Size(360, 800), toastHost: true);
        await _settle(t);
        if (frame == 'TDP1' || frame == 'TDP2' || frame == 'TD3') await _next(t);
        if (frame == 'TD3') {
          await t.tap(find.byKey(TaxiWizardKeys.photosSkip));
          await _settle(t);
        }
        if (frame == 'TD5') {
          await _tapBack(t);
          await _settle(t);
        }
        if (frame == 'TD7' || frame == 'TD4g') await _next(t);
        if (frame == 'TD4g') await _editCard(t, 3);
        await expectLater(find.byType(TaxiVehicleScreen), matchesGoldenFile('goldens/onboarding_$frame.png'));
        await _close(t);
      });
    }

    for (final frame in ['TD2', 'TDP1', 'TD3']) {
      testWidgets('$frame at 320x568 text 1.3: no overflow', (t) async {
        DS.applyApproved();
        addTearDown(DS.debugReset);
        _setUp(vehicleDone(photos: frame == 'TDP1' ? const [photo1, photo2] : const []));
        await t.pumpWidget(const SizedBox.shrink());
        await pumpPhone(t, const TaxiVehicleScreen(onboarding: true), size: pageProbeSize, textScale: pageProbeTextScale, toastHost: true);
        await _settle(t);
        if (frame != 'TD2') await _next(t);
        if (frame == 'TD3') {
          await t.tap(find.byKey(TaxiWizardKeys.photosSkip));
          await _settle(t);
        }
        expect(t.takeException(), isNull);
        await _close(t);
      });
    }

    for (final frame in ['TD4g', 'TD5', 'TD6', 'TD7']) {
      testWidgets('$frame at 320x568 text 1.3: no overflow', (t) async {
        DS.applyApproved();
        addTearDown(DS.debugReset);
        _setUp(_ready());
        if (frame == 'TD4g') Get.find<LocationController>().userLocation.value = null;
        await t.pumpWidget(const SizedBox.shrink());
        await pumpPhone(t, const TaxiVehicleScreen(onboarding: true), size: pageProbeSize, textScale: pageProbeTextScale, toastHost: true);
        await _settle(t);
        if (frame == 'TD5') await _tapBack(t);
        if (frame == 'TD7' || frame == 'TD4g') await _next(t);
        if (frame == 'TD4g') await _editCard(t, 3);
        await _settle(t);
        final key = {'TD4g': TaxiSetupStrings.baseHeading, 'TD5': _routeHeading, 'TD6': _rateHeading, 'TD7': TaxiReviewStrings.sub}[frame]!;
        expect(find.text(key), findsOneWidget);
        expect(t.takeException(), isNull);
        await _close(t);
      });
    }

    testWidgets('keyboard per frame on Driver details (320x568 @1.3): bar fixed, only the CTA rides, caret visible', (t) async {
      DS.applyApproved();
      addTearDown(DS.debugReset);
      _setUp(vehicleDone());
      await t.pumpWidget(const SizedBox.shrink());
      await pumpPhone(t, const TaxiVehicleScreen(onboarding: true), size: pageProbeSize, textScale: pageProbeTextScale, toastHost: true);
      await _settle(t);
      await _next(t);
      await t.tap(find.byKey(TaxiWizardKeys.photosSkip));
      await _settle(t);
      final field = find.byType(TextField).first;
      await t.ensureVisible(field);
      await t.pump();
      await probePageKeyboardFrames(t, header: find.byKey(TaxiWizardKeys.back), stepBar: find.byType(OnbProgressBar), cta: find.byKey(OnbBottom.buttonKey), field: field);
      await _close(t);
    });
  });

  testWidgets('edit map page: no how-to box', (t) async {
    PinHowToHost.disabled = false;
    addTearDown(() => PinHowToHost.disabled = true);
    _setUp(setupTaxi(status: TaxiStatus.approved, step1: true, identity: true, everApproved: true, plateUrl: 'https://x/plate.jpg'));
    await t.pumpWidget(const SizedBox.shrink());
    await pumpPhone(t, const TaxiVehicleScreen(), size: const Size(392, 1500), toastHost: true);
    await _settle(t);
    for (var i = 0; i < 2; i++) {
      await _next(t);
    }
    expect(find.byType(StayCitySearchBar), findsOneWidget, reason: 'on the map page');
    expect(find.byType(PinHowTo), findsNothing);
    await _close(t);
  });

  testWidgets('signup map page: the how-to box opens; Back closes the box only, then leaves the step', (t) async {
    PinHowToHost.disabled = false;
    addTearDown(() => PinHowToHost.disabled = true);
    _setUp(_ready());
    await _open(t);
    for (var i = 0; i < 8 && find.byType(PinHowTo).evaluate().isEmpty; i++) {
      await t.binding.handlePopRoute();
      await _settle(t);
    }
    expect(find.text(PinHowTo.title), findsOneWidget);
    expect(find.text(CreateStrings.howtoTaxi), findsOneWidget);
    await t.binding.handlePopRoute();
    await _settle(t);
    expect(find.text(PinHowTo.title), findsNothing);
    expect(find.byType(StayCitySearchBar), findsOneWidget, reason: 'still on the map page');
    await t.binding.handlePopRoute();
    await _settle(t);
    expect(find.byType(StayCitySearchBar), findsNothing);
    await _close(t);
  });
}
