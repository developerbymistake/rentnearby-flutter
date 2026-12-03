import 'dart:async';

import 'package:bakhli/config/offline_copy.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/happening/happening_controller.dart';
import 'package:bakhli/features/happening/happening_screen.dart';
import 'package:bakhli/features/happening/happening_strings.dart';
import 'package:bakhli/features/happening/widgets/event_poster_tile.dart';
import 'package:bakhli/features/happening/widgets/happening_skeleton.dart';
import 'package:bakhli/features/happening/widgets/location_off_cards.dart';
import 'package:bakhli/features/happening/widgets/teleport_banner.dart';
import 'package:bakhli/features/explore/widgets/rail_chevron.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/feed/travel_mode_city_sheet.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/people/near/locked_people_block.dart';
import 'package:bakhli/features/people/near/people_near_rail.dart';
import 'package:bakhli/features/people/people_strings.dart';
import 'package:bakhli/features/people/widgets/locked_person_card.dart';
import 'package:bakhli/features/plan_limits/item_limit_strings.dart';
import 'package:bakhli/features/plan_limits/plus_gate.dart';
import 'package:bakhli/features/trip/data/trip_city_catalog.dart';
import 'package:bakhli/features/trip/models/trip_city_model.dart';
import 'package:bakhli/widgets/empty_section_line.dart';
import 'package:bakhli/widgets/location_gate_actions.dart';
import 'package:bakhli/widgets/tab_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../support/buddy_render.dart';
import '../../support/real_phone.dart';
import '../plan_limits/plan_limits_kit.dart' show RecordingActions;
import 'happening_test_kit.dart';

late FakeOutingTransport t;

HappeningController _controller() => HappeningController(repository: OutingRepository.instance, meApi: HapMeApi());

Future<HappeningController> _pump(WidgetTester tester, {Size size = const Size(392, 800), double textScale = 1.0}) async {
  final c = _controller();
  await pumpPhone(tester, HappeningScreen(controller: c), size: size, textScale: textScale);
  await tester.pump();
  await tester.pump();
  return c;
}

void main() {
  useBuddyRenderScale();

  late RecordingActions actions;

  setUp(() {
    t = FakeOutingTransport();
    useRepo(t);
    OfflineCopy.clear();
    actions = RecordingActions();
    PlusGate.actions = actions;
  });
  tearDown(() {
    OfflineCopy.clear();
    Get.reset();
  });

  testWidgets('H1 Plus user: title, pin + place, Teleport banner, open people rail, Events Near You grid', (tester) async {
    installLoc();
    installMe(nearMe: true, travelMode: true);
    serveHappening(t);
    await _pump(tester);
    expect(find.text(HappeningStrings.title), findsOneWidget);
    expect(find.text('in Nainital'), findsOneWidget);
    expect(find.byKey(TeleportBanner.tapKey), findsOneWidget);
    expect(find.byType(PeopleNearRail), findsOneWidget);
    expect(find.byType(LockedPeopleBlock), findsNothing);
    expect(find.byKey(HappeningScreen.eventsTitleKey), findsOneWidget);
    expect(find.byType(EventPosterTile), findsNWidgets(2));
    final banner = tester.getRect(find.byKey(TeleportBanner.tapKey));
    final rail = tester.getRect(find.byType(PeopleNearRail));
    final events = tester.getRect(find.byKey(HappeningScreen.eventsTitleKey));
    expect(banner.top, lessThan(rail.top));
    expect(rail.top, lessThan(events.top));
    expect(find.byType(EmptySectionLine), findsNothing);
    expect(find.byKey(BlueTabFrame.headerKey), findsOneWidget);
    expect(find.byKey(BlueTabFrame.sheetKey), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('H1b free user: locked block with the count, no rail; events stay', (tester) async {
    installLoc();
    installMe();
    serveHappening(t, own: happeningJson(state: 'locked', locked: 3));
    await _pump(tester);
    expect(find.byType(LockedPeopleBlock), findsOneWidget);
    expect(tester.widget<LockedPeopleBlock>(find.byType(LockedPeopleBlock)).count, 3);
    expect(find.byType(PeopleNearRail), findsNothing);
    expect(find.byType(EventPosterTile), findsWidgets);
  });

  testWidgets('N1 no people: the People heading stays with one line, no chevron; events show', (tester) async {
    installLoc();
    installMe(nearMe: true);
    serveHappening(t, own: happeningJson(people: 0));
    await _pump(tester);
    expect(find.text(PeopleStrings.nearTitle), findsOneWidget);
    expect(find.text(PeopleStrings.noneNear), findsOneWidget);
    expect(find.byType(RailChevron), findsNothing);
    expect(find.byKey(PeopleNearRail.railKey), findsNothing);
    expect(find.byType(EmptySectionLine), findsOneWidget);
    expect(find.byKey(HappeningScreen.eventsTitleKey), findsOneWidget);
  });

  testWidgets('N1 locked with count 0: heading and line, no card, no Get Plus', (tester) async {
    installLoc();
    installMe();
    serveHappening(t, own: happeningJson(state: 'locked', locked: 0));
    await _pump(tester);
    expect(find.text(PeopleStrings.nearTitle), findsOneWidget);
    expect(find.text(PeopleStrings.noneNear), findsOneWidget);
    expect(find.byType(LockedPersonCard), findsNothing);
    expect(find.byKey(LockedPeopleBlock.getPlusKey), findsNothing);
  });

  testWidgets('N2 nothing at all: banner, both headings, one line each, no art or state card', (tester) async {
    installLoc();
    installMe();
    serveHappening(t, own: happeningJson(people: 0, events: 0));
    await _pump(tester);
    expect(find.byKey(TeleportBanner.tapKey), findsOneWidget);
    expect(find.text(PeopleStrings.nearTitle), findsOneWidget);
    expect(find.text(HappeningStrings.events), findsOneWidget);
    expect(find.text(HappeningStrings.noEvents), findsOneWidget);
    expect(find.byType(EmptySectionLine), findsNWidgets(2));
    expect(find.byType(EventPosterTile), findsNothing);
    expect(find.byType(StateCard), findsNothing);
    expect(find.byType(HappeningSkeleton), findsNothing);
  });

  testWidgets('L1 GPS off: panda card + white card + Enable Location, banner visible, no server call', (tester) async {
    installLoc(gps: false);
    installMe();
    serveHappening(t);
    await _pump(tester);
    expect(find.byKey(LocationOffCards.cardsKey), findsOneWidget);
    expect(find.text(HappeningStrings.locPeople), findsOneWidget);
    expect(find.text(HappeningStrings.locTitle), findsOneWidget);
    expect(find.text(HappeningStrings.locLine), findsOneWidget);
    expect(find.text(LocationGateActions.enableLocation), findsOneWidget);
    expect(find.byKey(TeleportBanner.tapKey), findsOneWidget);
    expect(happeningCalls(t), 0);
  });

  testWidgets('L1 permission missing: the button says Open Settings', (tester) async {
    installLoc(permission: false);
    installMe();
    serveHappening(t);
    await _pump(tester);
    expect(find.text(LocationGateActions.openSettings), findsOneWidget);
  });

  testWidgets('L2 area not supported: the real gate strings and Check Again under the banner', (tester) async {
    installLoc(unsupported: true);
    installMe();
    serveHappening(t);
    await _pump(tester);
    expect(find.byKey(HappeningScreen.areaKey), findsOneWidget);
    expect(find.text(LocationGateActions.areaTitle), findsOneWidget);
    expect(find.text(LocationGateActions.checkAgain), findsOneWidget);
    expect(find.byKey(TeleportBanner.tapKey), findsOneWidget);
    expect(happeningCalls(t), 0);
  });

  testWidgets('L2 from the server answer (outside every active district): the area card, no retry line; Check Again asks again', (tester) async {
    final loc = installLoc();
    installMe();
    serveHappening(t);
    final api = HapMeApi(district: null);
    final c = HappeningController(repository: OutingRepository.instance, meApi: api);
    await pumpPhone(tester, HappeningScreen(controller: c));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(HappeningScreen.areaKey), findsOneWidget);
    expect(find.text(LocationGateActions.areaTitle), findsOneWidget);
    expect(find.byKey(HappeningScreen.noAreaKey), findsNothing);
    expect(find.text(HappeningStrings.noAreaYet), findsNothing);
    expect(find.byKey(TeleportBanner.tapKey), findsOneWidget);
    expect(happeningCalls(t), 0);

    api.district = ownDistrict;
    await tester.tap(find.text(LocationGateActions.checkAgain));
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(loc.rechecks, 1);
    expect(api.puts, 2);
    expect(find.byKey(HappeningScreen.areaKey), findsNothing);
    expect(find.text('in Nainital'), findsOneWidget);
    expect(happeningCalls(t), 1);
  });

  testWidgets('409 with GPS on: the location block (pushpin + line), never L1; banner visible', (tester) async {
    installLoc();
    installMe(city: null);
    serveHappening(t, locationRequired: true);
    await _pump(tester);
    expect(find.byKey(HappeningScreen.noAreaKey), findsOneWidget);
    expect(find.text(HappeningStrings.noAreaYet), findsOneWidget);
    expect(find.byKey(LocationOffCards.cardsKey), findsNothing);
    expect(find.byKey(TeleportBanner.tapKey), findsOneWidget);
  });

  testWidgets('S1: the skeleton while the first load runs, no banner', (tester) async {
    installLoc();
    installMe();
    serveHappening(t);
    final gate = Completer<void>();
    t.gate = gate;
    await _pump(tester);
    expect(find.byKey(HappeningSkeleton.skeletonKey), findsOneWidget);
    expect(find.byKey(TeleportBanner.tapKey), findsNothing);
    t.gate = null;
    gate.complete();
    await tester.pump();
    await tester.pump();
    expect(find.byKey(HappeningSkeleton.skeletonKey), findsNothing);
  });

  testWidgets('S4: load error = error card with Retry; Retry loads again', (tester) async {
    installLoc();
    installMe();
    serveHappening(t, failed: true);
    await _pump(tester);
    expect(find.byKey(HappeningScreen.errorKey), findsOneWidget);
    expect(find.text(OutingStrings.failed), findsOneWidget);
    serveHappening(t);
    await tester.tap(find.text(OutingStrings.retry));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(HappeningScreen.errorKey), findsNothing);
    expect(find.byType(EventPosterTile), findsWidgets);
  });

  testWidgets('S3: offline with a saved copy = banner over the saved content', (tester) async {
    installLoc();
    installMe(nearMe: true);
    var off = false;
    t.when('GET', OutingPaths.happening, (_) {
      if (off) throw offlineError(OutingPaths.happening);
      return envelope(happeningJson());
    });
    final c = await _pump(tester);
    off = true;
    unawaited(c.pullRefresh());
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 6));
    await tester.pump();
    expect(find.byKey(HappeningScreen.offlineBannerKey), findsOneWidget);
    expect(find.text(HappeningStrings.offlineSaved), findsOneWidget);
    expect(find.byType(EventPosterTile), findsWidgets);
  });

  testWidgets('T1 free user: the banner opens the Plus sheet with ONE button and the airplane', (tester) async {
    installLoc();
    installMe();
    serveHappening(t);
    await _pump(tester);
    await tester.tap(find.byKey(TeleportBanner.tapKey));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('plus_sheet_travelMode')), findsOneWidget);
    expect(find.text(OutingStrings.travelMode), findsWidgets);
    expect(find.text(ItemLimitStrings.getPlus), findsOneWidget);
    expect(find.text(ItemLimitStrings.notNow), findsNothing);
    expect(find.byWidgetPredicate((w) => w is Art3D && w.asset == ListingArt.airplane), findsWidgets);
    await tester.tap(find.text(ItemLimitStrings.getPlus));
    await tester.pumpAndSettle();
    expect(actions.calls, ['plans']);
  });

  testWidgets('Plus user: the banner opens the city sheet; a picked city teleports (cityKey) and the header follows', (tester) async {
    installLoc();
    installMe(travelMode: true);
    serveHappening(t);
    Get.put<TripCityCatalog>(
      FakeCatalog([TripCityModel.fromJson({'cityKey': 5, 'name': 'Goa', 'stateName': 'Goa', 'latitude': 15.5, 'longitude': 73.8, 'status': 'Ready', 'spotCount': 3})]),
      permanent: true,
    );
    final c = await _pump(tester);
    await tester.tap(find.byKey(TeleportBanner.tapKey));
    await tester.pumpAndSettle();
    expect(find.text(HappeningStrings.travelModeTitle), findsOneWidget);
    await tester.tap(find.byKey(TravelModeCitySheet.rowKey(5)));
    await tester.pumpAndSettle();
    expect(c.teleportCity.value?.key, 5);
    expect(t.calls.last.params?['cityKey'], 5);
    expect(find.text('in Goa'), findsOneWidget);
  });

  testWidgets('teleport that fails: no banner, but Back to my city stays and returns to the own district', (tester) async {
    installLoc();
    installMe(travelMode: true);
    t.when('GET', OutingPaths.happening, (call) {
      if (call.params?['cityKey'] != null) throw refusal(OutingPaths.happening, 500, 'ServerError');
      return envelope(happeningJson());
    });
    final c = await _pump(tester);
    await c.teleport(goa);
    await tester.pump();
    expect(c.view, HappeningView.failed);
    expect(find.byKey(TeleportBanner.tapKey), findsNothing);
    expect(find.byKey(HappeningScreen.backKey), findsOneWidget);
    await tester.tap(find.byKey(HappeningScreen.backKey));
    await tester.pump();
    await tester.pump();
    expect(c.teleportCity.value, isNull);
    expect(find.byKey(HappeningScreen.backKey), findsNothing);
    expect(find.byKey(HappeningScreen.errorKey), findsNothing);
    expect(find.text('in Nainital'), findsOneWidget);
  });

  testWidgets('teleport 403: back to the own district and the Plus sheet opens', (tester) async {
    installLoc();
    installMe(travelMode: true);
    serveHappening(t, teleportRefused: true);
    final c = await _pump(tester);
    await c.teleport(goa);
    await tester.pumpAndSettle();
    expect(c.teleportCity.value, isNull);
    expect(find.byKey(const ValueKey('plus_sheet_travelMode')), findsOneWidget);
    expect(find.text('in Nainital'), findsOneWidget);
  });

  testWidgets('an active teleport with GPS off still shows content; clearing it returns to L1', (tester) async {
    final loc = installLoc();
    installMe(travelMode: true);
    serveHappening(t);
    final c = await _pump(tester);
    await c.teleport(goa);
    await tester.pump();
    loc.gpsEnabled.value = false;
    await tester.pump();
    await tester.pump();
    expect(find.byKey(LocationOffCards.cardsKey), findsNothing);
    expect(find.byType(EventPosterTile), findsWidgets);
    await c.teleport(nainital);
    await tester.pump();
    expect(find.byKey(LocationOffCards.cardsKey), findsOneWidget);
  });

  testWidgets('events grid pages through the district when the end comes near', (tester) async {
    installLoc();
    installMe();
    serveHappening(t, own: happeningJson(events: 6, next: '1'));
    serveEventPages(t, perPage: 4, pages: 2);
    final c = await _pump(tester);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
    await tester.pump();
    await tester.pump();
    final page = t.calls.where((x) => x.path == OutingPaths.feed).toList();
    expect(page, isNotEmpty);
    expect(page.first.params?['districtId'], 'd-own');
    expect(page.first.params?['kind'], 'event');
    expect(c.events.length, 10);
  });

  testWidgets('header place: one line + ellipsis for a long name; no place text when unknown', (tester) async {
    installLoc();
    installMe();
    serveHappening(t, own: happeningJson(districtName: 'Pithoragarh and the very long hill district of the north'));
    await _pump(tester, size: const Size(320, 640), textScale: 1.3);
    final text = find.textContaining('in Pithoragarh');
    expect(text, findsOneWidget);
    final p = tester.renderObject<RenderParagraph>(text);
    expect(p.maxLines, 1);
    expect(p.overflow, TextOverflow.ellipsis);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    Get.reset();
    t = FakeOutingTransport();
    useRepo(t);
    final loc = installLoc(gps: false);
    loc.selectedDistrict.value = null;
    installMe();
    await _pump(tester);
    expect(find.byKey(HappeningScreen.placeKey), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is Text && (w.data ?? '').startsWith('in ')), findsNothing);
  });

  for (final size in const [Size(320, 640), Size(392, 800), Size(800, 1280)]) {
    for (final scale in const [1.0, 1.3]) {
      testWidgets('no overflow at ${size.width.toInt()}x${size.height.toInt()} text $scale (H1, H1b, L1, L2)', (tester) async {
        installLoc();
        installMe(nearMe: true);
        serveHappening(t);
        await _pump(tester, size: size, textScale: scale);
        expect(tester.takeException(), isNull);
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -1500));
        await tester.pump();
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();
        t = FakeOutingTransport();
        useRepo(t);
        installLoc();
        installMe();
        serveHappening(t, own: happeningJson(state: 'locked', locked: 3));
        await _pump(tester, size: size, textScale: scale);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();
        installLoc(gps: false);
        installMe();
        await _pump(tester, size: size, textScale: scale);
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -1500));
        await tester.pump();
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        Get.reset();
        installLoc(unsupported: true);
        installMe();
        await _pump(tester, size: size, textScale: scale);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
