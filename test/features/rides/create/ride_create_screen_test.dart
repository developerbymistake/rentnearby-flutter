import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/events/event_date_time_step.dart';
import 'package:bakhli/features/outings/create/create_strings.dart';
import 'package:bakhli/features/outings/create/outing_created_dialog.dart';
import 'package:bakhli/features/outings/create/steps/about_step.dart';
import 'package:bakhli/features/outings/create/steps/city_step.dart';
import 'package:bakhli/features/outings/create/steps/visibility_step.dart';
import 'package:bakhli/features/outings/create/steps/who_step.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/rides/create/ride_meet_search_sheet.dart';
import 'package:bakhli/features/rides/create/ride_meet_step.dart';
import 'package:bakhli/features/rides/ride_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/five_sizes.dart';
import '../../../support/keyboard_probe.dart';
import '../../../support/real_phone.dart';
import '../../outings/create/create_test_kit.dart';
import '../../outings/data/fake_outing_transport.dart';
import 'ride_test_kit.dart';

Finder _continue() => find.byKey(OnbBottom.buttonKey);

void main() {
  setUp(() {
    Get.reset();
    seedCatalog();
    installRideFakeMap();
  });
  tearDown(() {
    removeRideFakeMap();
    RideMeetSearchSheet.searchOverride = null;
    Get.reset();
  });

  group('every ride frame fits from 320x568 to 800x1280 at text 1.0 and 1.3', () {
    for (final f in rideFrames) {
      testSevenSizes('ride frame ${f.id}', () => f.screen(), check: (tester, size, scale) async {
        await tester.pump(const Duration(milliseconds: 50));
        final cta = f.step == 0 ? _continue() : find.byKey(FlowCta.nextKey);
        expect(cta, findsOneWidget);
        final r = tester.getRect(cta);
        expect(r.bottom, lessThanOrEqualTo(size.height), reason: 'the CTA is on screen');
        expect(r.right, lessThanOrEqualTo(size.width));
        expect(find.text('Roughly'), findsNothing);
        expect(find.text('Exact date'), findsNothing);
        expect(find.textContaining('Add a day'), findsNothing);
        expect(find.textContaining('elmet'), findsNothing, reason: 'no helmet text');
      });
    }
  });

  group('meet step (mock meet_b, OWNER_POINTS 14-16)', () {
    testWidgets('one screen: map, search on top, card with heading, hint, place, landmark *, Continue', (tester) async {
      await pumpPhone(tester, rideFrame('meet_b').screen());
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byKey(RideMeetStep.pageKey), findsOneWidget);
      expect(find.byType(CreateFlowScaffold), findsNothing, reason: 'full-screen map page, as the stay pin page');
      expect(find.text(RideStrings.meetTitle), findsOneWidget);
      expect(find.text(RideStrings.meetSub), findsOneWidget);
      expect(find.text('Tallital Boat Club, Nainital'), findsOneWidget);
      expect(find.text('Nainital district'), findsOneWidget);
      expect(find.text('Tallital Boat Club'), findsOneWidget, reason: 'the search bar shows the picked place');
      expect(find.textContaining(RideStrings.landmark), findsOneWidget);
      expect(find.text('In front of the boat club gate'), findsOneWidget);
      expect(find.byType(OnbProgressBar), findsOneWidget);
      expect(tester.widget<OnbProgressBar>(find.byType(OnbProgressBar)).count, 7);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pump();
      expect(RideFakeMap.maps.last.images, contains(RideMeetStep.pinImage));
      expect(RideFakeMap.maps.last.pins.single.latitude, closeTo(29.38, 1e-9), reason: 'the restored pin is drawn');
    });

    testWidgets('search (Photon, all India) picks the place, the pin flies there; Continue opens Ride destination', (tester) async {
      final queries = <String>[];
      RideMeetSearchSheet.searchOverride = (q, _) async {
        queries.add(q);
        return [boatClub()];
      };
      final f = rideFrame('meet_empty');
      final r = f.rig();
      await pumpPhone(tester, f.screen(r), toastHost: true);
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text(CreateStrings.meetPickFirst), findsOneWidget);
      expect(tester.widget<OnbBottom>(find.byType(OnbBottom)).enabled, isFalse);
      await tester.tap(find.byKey(RideMeetStep.searchKey));
      await tester.pumpAndSettle();
      await tester.enterText(find.descendant(of: find.byKey(RideMeetSearchSheet.fieldKey), matching: find.byType(TextField)), 'tallital boat');
      await tester.pump(RideMeetSearchSheet.debounce);
      await tester.pumpAndSettle();
      expect(queries, ['tallital boat']);
      await tester.tap(find.byKey(RideMeetSearchSheet.rowKey(0)));
      await tester.pumpAndSettle();
      expect(find.text('Tallital Boat Club, Nainital'), findsOneWidget);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pump();
      // The pick came before the style was ready; the kept aim flies after the style loads, one frame later (stay page rule).
      await tester.pump();
      expect(RideFakeMap.maps.last.camera, isNotEmpty, reason: 'the map flies to the place');
      final fly = RideFakeMap.maps.last.camera.last;
      expect(fly.first, 'newLatLngZoom');
      expect((fly[1] as List).first, closeTo(29.38, 1e-9));
      expect((fly[1] as List).last, closeTo(79.46, 1e-9));
      expect(fly[2], RideMeetStep.placeZoom);
      expect(tester.widget<OnbBottom>(find.byType(OnbBottom)).enabled, isFalse, reason: 'landmark still empty');
      await tester.enterText(find.descendant(of: find.byKey(RideMeetStep.landmarkKey), matching: find.byType(TextField)), 'Boat club gate');
      await tester.pump();
      expect(tester.widget<OnbBottom>(find.byType(OnbBottom)).enabled, isTrue);
      await tester.tap(_continue());
      await tester.pumpAndSettle();
      expect(find.text(RideStrings.destinationTitle), findsOneWidget);
      expect(find.text(RideStrings.destinationSub), findsOneWidget);
      expect(find.text(RideStrings.popularDestinations), findsOneWidget);
      expect(find.byKey(CityStep.searchKey), findsOneWidget);
      expect(find.text(RideStrings.searchDestination), findsOneWidget);
    });

    testWidgets('the default Photon call of the sheet has no box (all India)', (tester) async {
      expect(RideMeetSearchSheet.searchOverride, isNull);
      final sheet = const RideMeetSearchSheet();
      expect(sheet.search, isNull, reason: 'the real call is RideMeetSearchSheet.photon(bias) with box: null');
    });

    testWidgets('search errors show the shared offline line with Retry', (tester) async {
      RideMeetSearchSheet.searchOverride = (q, _) async => throw Exception('down');
      await pumpPhone(tester, rideFrame('meet_empty').screen());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byKey(RideMeetStep.searchKey));
      await tester.pumpAndSettle();
      await tester.enterText(find.descendant(of: find.byKey(RideMeetSearchSheet.fieldKey), matching: find.byType(TextField)), 'nainital');
      await tester.pump(RideMeetSearchSheet.debounce);
      await tester.pumpAndSettle();
      expect(find.textContaining('not working right now'), findsOneWidget);
    });

    testWidgets('a phone number in the landmark shows the line and keeps Continue off', (tester) async {
      await pumpPhone(tester, rideFrame('meet_b').screen());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.enterText(find.descendant(of: find.byKey(RideMeetStep.landmarkKey), matching: find.byType(TextField)), 'Call 9876543210');
      await tester.pump();
      expect(find.text('Do not add phone numbers.'), findsOneWidget);
      expect(tester.widget<OnbBottom>(find.byType(OnbBottom)).enabled, isFalse);
    });

    testWidgets('clear empties the place and turns Continue off', (tester) async {
      await pumpPhone(tester, rideFrame('meet_b').screen());
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.widget<OnbBottom>(find.byType(OnbBottom)).enabled, isTrue);
      await tester.tap(find.bySemanticsLabel('Clear search'));
      await tester.pump();
      expect(find.text(CreateStrings.meetPickFirst), findsOneWidget);
      expect(tester.widget<OnbBottom>(find.byType(OnbBottom)).enabled, isFalse);
    });

    for (final (size, scale, stacked) in const [(Size(320, 568), 1.0, true), (Size(360, 800), 1.0, false), (Size(411, 891), 1.0, false), (Size(360, 800), 1.3, true)]) {
      testWidgets('when step: date and time ${stacked ? 'stack' : 'share a row'} at ${sizeLabel(size)} @$scale and the time is never cut', (tester) async {
        await pumpAtSize(tester, rideFrame('when').screen(), size, textScale: scale);
        await tester.pump(const Duration(milliseconds: 50));
        final date = tester.getRect(find.byKey(EventDateTimeStep.dateKey));
        final time = tester.getRect(find.byKey(EventDateTimeStep.timeKey));
        expect(time.top >= date.bottom, stacked);
        final value = find.descendant(of: find.byKey(EventDateTimeStep.timeKey), matching: find.textContaining(':'));
        final p = tester.renderObject<RenderParagraph>(value);
        expect(p.didExceedMaxLines, isFalse);
        expect(p.getMaxIntrinsicWidth(double.infinity), lessThanOrEqualTo(p.size.width + 0.5), reason: 'the time is cut');
        expect(tester.takeException(), isNull);
      });
    }

    for (final (size, scale) in const [(Size(360, 800), 1.0), (Size(411, 891), 1.3)]) {
      testWidgets('keyboard on the landmark: back button and search bar stay visible at ${sizeLabel(size)} @$scale', (tester) async {
        await pumpAtSize(tester, rideFrame('meet_b').screen(), size, textScale: scale);
        await tester.pump(const Duration(milliseconds: 50));
        await tester.showKeyboard(find.descendant(of: find.byKey(RideMeetStep.landmarkKey), matching: find.byType(TextField)));
        await setKeyboardInset(tester, probeInset);
        expect(find.byKey(RideMeetStep.backKey).hitTestable(), findsOneWidget);
        expect(find.byKey(RideMeetStep.searchKey).hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    for (final (size, scale) in createProbeSizes) {
      testWidgets('keyboard on the landmark: field and Continue stay above it at ${sizeLabel(size)} @$scale', (tester) async {
        await pumpAtSize(tester, rideFrame('meet_b').screen(), size, textScale: scale);
        await tester.pump(const Duration(milliseconds: 50));
        final field = find.descendant(of: find.byKey(RideMeetStep.landmarkKey), matching: find.byType(TextField));
        await tester.showKeyboard(field);
        for (final inset in [80.0, 160.0, 240.0, probeInset]) {
          await setKeyboardInset(tester, inset);
          expect(tester.takeException(), isNull, reason: 'inset $inset');
          final top = screenHeight(tester) - inset;
          final cta = tester.getRect(_continue());
          expect(cta.bottom, lessThanOrEqualTo(top + 0.5), reason: 'Continue above the keyboard at $inset');
          final f = tester.getRect(field);
          expect(f.bottom, lessThanOrEqualTo(cta.top + 0.5), reason: 'field above Continue at $inset');
          expect(f.top, greaterThanOrEqualTo(0));
        }
        expect(find.text(RideStrings.meetTitle), findsNothing, reason: 'the heading steps aside while typing');
        await setKeyboardInset(tester, 0);
        expect(find.text(RideStrings.meetTitle), findsOneWidget);
      });
    }

    testWidgets('back on the meet step leaves the flow; the draft stays', (tester) async {
      final f = rideFrame('meet_b');
      final r = f.rig();
      await pumpPhone(tester, Builder(builder: (ctx) => TextButton(onPressed: () => Navigator.of(ctx).push(MaterialPageRoute<void>(builder: (_) => f.screen(r))), child: const Text('open'))));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byKey(RideMeetStep.pageKey), findsOneWidget);
      await tester.tap(find.byKey(RideMeetStep.backKey));
      await tester.pumpAndSettle();
      expect(find.byKey(RideMeetStep.pageKey), findsNothing);
      expect(await r.drafts.read(OutingKind.ride), isNotNull);
    });
  });

  group('the other ride steps use the mock words', () {
    testWidgets('name (frame 2): Name your Bike Ride, riders line, plan suitcase', (tester) async {
      await pumpPhone(tester, rideFrame('2').screen());
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text(RideStrings.createHeader), findsOneWidget);
      expect(find.text(OutingStrings.nameTitle(OutingKind.ride)), findsOneWidget);
      expect(find.text(RideStrings.nameSub), findsOneWidget);
      expect(find.text('Nainital trip'), findsOneWidget);
      final art = find.descendant(of: find.byKey(const ValueKey('q_name')), matching: find.byType(Image));
      expect((tester.widget<Image>(art.first).image as AssetImage).assetName, ListingArt.luggage);
    });

    testWidgets('when: date, time and riders on one page; no quick picks; riders never missing', (tester) async {
      await pumpPhone(tester, rideFrame('when').screen());
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text(RideStrings.whenTitle), findsOneWidget);
      expect(find.text(RideStrings.whenSub), findsOneWidget);
      expect(find.byKey(EventDateTimeStep.dateKey), findsOneWidget);
      expect(find.byKey(EventDateTimeStep.timeKey), findsOneWidget);
      expect(find.text('Dec 7'), findsOneWidget);
      expect(find.text('6:00 PM'), findsOneWidget);
      expect(find.text(RideStrings.riders), findsWidgets);
      expect(find.byType(GlossyCountSlider), findsOneWidget);
      expect(find.text(OutingStrings.people), findsNothing);
      expect(find.text(OutingStrings.today), findsNothing);
      expect(find.text(OutingStrings.thisWeekend), findsNothing);
    });

    testWidgets('who: rider lines; a man tapping Women gets the same error as plan and event', (tester) async {
      await pumpPhone(tester, rideFrame('who').screen(), toastHost: true);
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text(RideStrings.whoSub), findsOneWidget);
      expect(find.text(RideStrings.anyoneSub), findsOneWidget);
      expect(find.text(RideStrings.menSub), findsOneWidget);
      expect(find.text(RideStrings.womenSub), findsOneWidget);
      expect(find.text(OutingStrings.whoInfo(OutingKind.ride)), findsOneWidget);
      await tester.tap(find.byKey(WhoStep.cardKey(JoinGender.women)));
      await pumpToast(tester);
      expect(find.text(OutingStrings.menCannotWomen(OutingKind.ride)), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('a man with Plus still cannot pick Women', (tester) async {
      await pumpPhone(tester, const RideFrame('who_plus', 4, plus: true).screen(), toastHost: true);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byKey(WhoStep.cardKey(JoinGender.women)));
      await pumpToast(tester);
      expect(find.text(OutingStrings.menCannotWomen(OutingKind.ride)), findsOneWidget);
      final women = tester.widget<ChoiceRadioCard>(find.byKey(WhoStep.cardKey(JoinGender.women)));
      expect(women.selected, isFalse);
      expect(women.locked, isTrue);
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('visibility (frame 7): Public Bike Ride preselected, Friends, Private Bike Ride', (tester) async {
      await pumpPhone(tester, rideFrame('7').screen());
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text(RideStrings.visibilitySub), findsOneWidget);
      expect(find.text(RideStrings.publicTitle), findsOneWidget);
      expect(find.text(RideStrings.privateTitle), findsOneWidget);
      final pub = tester.widget<ChoiceRadioCard>(find.byKey(VisibilityStep.cardKey(OutingVisibility.public)));
      expect(pub.selected, isTrue);
    });

    testWidgets('about (frame 8): ride chips, one date, Create Bike Ride; created dialog words (frame 9)', (tester) async {
      final f = rideFrame('8');
      final r = f.rig();
      await pumpPhone(tester, f.screen(r), toastHost: true);
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text(RideStrings.aboutTitle), findsOneWidget);
      expect(find.text(RideStrings.tapToAdd), findsOneWidget);
      expect(find.text(RideStrings.writeChips[0]), findsOneWidget);
      expect(find.text(RideStrings.writeChips[1]), findsOneWidget);
      expect(find.byKey(AboutFooter.chipKey(2)), findsNothing);
      expect(find.text("Going to Nainital, Dec 7, 6:00 PM. 11 seats for friends. Open to anyone. Let's share the ride and the costs."), findsOneWidget);
      expect(find.text(RideStrings.createHeader), findsNWidgets(2), reason: 'header and the CTA');
      await tester.tap(find.byKey(FlowCta.nextKey));
      await tester.pumpAndSettle();
      expect(find.text(RideStrings.created), findsOneWidget);
      expect(find.text(RideStrings.createdLine), findsOneWidget);
      expect(find.text(RideStrings.openMine), findsOneWidget);
      expect(find.byKey(OutingCreatedDialog.inviteKey), findsOneWidget);
      final post = r.server.calls.where((x) => x.method == 'POST' && x.path == OutingPaths.trips).single;
      expect(post.body!['kind'], 'ride');
      expect((post.body!['meet'] as Map)['landmark'], 'In front of the boat club gate');
    });

    testWidgets('a limit refusal opens the limit sheet and keeps the flow', (tester) async {
      final f = rideFrame('8');
      final r = f.rig();
      r.server.when('POST', OutingPaths.trips, (_) => throw refusal(OutingPaths.trips, 409, 'RideLimitReached', sample('error_RideLimitReached.json')['data']));
      await pumpPhone(tester, f.screen(r), toastHost: true);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byKey(FlowCta.nextKey));
      await tester.pumpAndSettle();
      expect(find.text(RideStrings.created), findsNothing);
      expect(find.byType(BottomSheet).evaluate().isNotEmpty || find.byType(Sheet3D).evaluate().isNotEmpty, isTrue, reason: 'the limit sheet');
    });
  });
}
