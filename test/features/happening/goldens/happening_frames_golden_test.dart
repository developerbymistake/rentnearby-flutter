import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bakhli/config/app_tabs.dart';
import 'package:bakhli/config/offline_copy.dart';
import 'package:bakhli/config/tab_shell.dart';
import 'package:bakhli/config/user_roles.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/tab_config_controller.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/template_nav.dart';
import 'package:bakhli/features/friends/widgets/friend_button.dart';
import 'package:bakhli/features/happening/happening_controller.dart';
import 'package:bakhli/features/happening/happening_screen.dart';
import 'package:bakhli/features/happening/happening_strings.dart';
import 'package:bakhli/features/happening/widgets/event_poster_tile.dart';
import 'package:bakhli/features/happening/widgets/happening_skeleton.dart';
import 'package:bakhli/features/happening/widgets/location_off_cards.dart';
import 'package:bakhli/features/happening/widgets/teleport_banner.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/feed/feed_card.dart';
import 'package:bakhli/features/outings/outing_nav.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/outings/page/outing_page_screen.dart';
import 'package:bakhli/features/people/near/locked_people_block.dart';
import 'package:bakhli/features/people/near/people_near_rail.dart';
import 'package:bakhli/features/people/people_strings.dart';
import 'package:bakhli/features/plan_limits/item_limit_models.dart';
import 'package:bakhli/features/plan_limits/item_limit_strings.dart';
import 'package:bakhli/features/plan_limits/plus_gate.dart';
import 'package:bakhli/features/social/shared/social_live.dart';
import 'package:bakhli/features/social/shared/social_models.dart';
import 'package:bakhli/features/trip/utils/trip_clock.dart';
import 'package:bakhli/services/hub_link.dart';
import 'package:bakhli/widgets/empty_section_line.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import '../../../support/owner_fakes.dart' as shell show FakeAuth, FakeTabs;
import '../../../support/real_phone.dart';
import '../../plan_limits/plan_limits_kit.dart' show RecordingActions, installSeeker, SeekerMe;
import '../../social/shared/social_test_support.dart' show initSocialTestStorage;
import '../happening_test_kit.dart';

// One golden per What's Happening frame (whats_happening_mock.html), rendered from the real widgets; fakes only at the
// repository seam with the contract samples (test/features/explore/kit/samples = build/contract_samples/explore).
// Rendered by the orchestrator with --update-goldens --dart-define=UI_SCALE=approved, then compared with the mock.

const Size _phone = Size(392, 800);
const Size _small = Size(320, 640);
const Size _tablet = Size(800, 1280);

/// 392x800, 320x640 and 320x640 at text 1.3 (every scrolling frame).
const List<(Size, double)> _scrolling = [(_phone, 1.0), (_small, 1.0), (_small, 1.3)];

const String _longPlace = 'Tallital Boat Club and the long lake promenade near Mall Road';
const List<String> _titles = ['Sunset at the boat club', 'Lake clean-up drive', 'Mall Road food walk', 'Snow View sunrise hike', 'Naini Lake kayak meet', 'Tiffin Top picnic'];

String _name(String frame, Size size, double scale) => '${frame}_${size.width.toInt()}x${size.height.toInt()}${scale == 1.0 ? '' : '_t13'}.png';

Object? _noPhotos(Object? v) {
  if (v is Map) {
    return {
      for (final e in v.entries)
        e.key as String: const {'photoUrl', 'cardPhotoUrl', 'imageUrl', 'coverUrl'}.contains(e.key) ? null : _noPhotos(e.value),
    };
  }
  if (v is List) return [for (final x in v) _noPhotos(x)];
  return v;
}

/// A contract sample of `build/contract_samples/explore` without network photos.
Map<String, dynamic> _x(String name) =>
    _noPhotos(jsonDecode(File('test/features/explore/kit/samples/$name').readAsStringSync())) as Map<String, dynamic>;

/// The sample answer with [n] events (copies of the sample event; the first keeps its trip id, the second has a long place).
Map<String, dynamic> _withEvents(Map<String, dynamic> j, int n) {
  final ev = j['events'] as Map<String, dynamic>;
  final first = (ev['items'] as List).first as Map<String, dynamic>;
  return {
    ...j,
    'events': {
      ...ev,
      'items': [
        for (var i = 0; i < n; i++)
          {
            ...first,
            if (i > 0) 'tripId': 'bbbbbbbb-bbbb-4bbb-8bbb-00000000000$i',
            'title': _titles[i % _titles.length],
            if (i == 1) 'placeName': _longPlace,
          },
      ],
    },
  };
}

Map<String, dynamic> _open() => _withEvents(_x('happening_open.json'), 6);

Map<String, dynamic> _locked() => _withEvents(_x('happening_locked.json'), 6);

Map<String, dynamic> _noPeople() {
  final j = _open();
  return {...j, 'people': {'state': 'open', 'items': const [], 'lockedCount': 0, 'more': false}};
}

Map<String, dynamic> _bannerOnly() {
  final j = _noPeople();
  return {...j, 'events': {'items': const [], 'nextCursor': null}};
}

String get _sampleEventId => ((_x('happening_open.json')['events'] as Map)['items'] as List).first['tripId'] as String;

late FakeOutingTransport t;

void _serve(Map<String, dynamic> body) => t.when('GET', OutingPaths.happening, (_) => envelope(body));

Future<HappeningController> _pump(WidgetTester tester, {Size size = _phone, double scale = 1.0, List<GetPage<dynamic>>? pages, Widget Function(Widget screen)? host}) async {
  final c = HappeningController(repository: OutingRepository.instance, meApi: HapMeApi());
  final screen = HappeningScreen(controller: c);
  await tester.pumpWidget(const SizedBox.shrink());
  await pumpPhone(tester, host == null ? screen : host(screen), size: size, textScale: scale, toastHost: true, pages: pages);
  await settlePhone(tester);
  await settlePhone(tester);
  return c;
}

Future<void> _shot(WidgetTester tester, String frame, Size size, double scale) async {
  expect(tester.takeException(), isNull, reason: '$frame overflow');
  await expectLater(find.byKey(phoneRoot), matchesGoldenFile(_name(frame, size, scale)));
}

/// Unmounts and runs out retry, toast and cache timers.
Future<void> _end(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 30));
}

void _oneLineEllipsis(WidgetTester tester, Finder text) {
  expect(text, findsOneWidget);
  final p = tester.renderObject<RenderParagraph>(text);
  expect(p.maxLines, 1);
  expect(p.overflow, TextOverflow.ellipsis);
}

/// No people: the heading stays with its one line, no rail and no locked block.
void _emptyPeopleSection() {
  expect(find.text(PeopleStrings.nearTitle), findsOneWidget);
  expect(find.text(PeopleStrings.noneNear), findsOneWidget);
  expect(find.byKey(PeopleNearRail.railKey), findsNothing);
  expect(find.byType(LockedPeopleBlock), findsNothing);
}

/// The open rail: name only, no age, no button, no friend control.
void _railNameOnly() {
  final rail = find.byKey(PeopleNearRail.railKey);
  expect(rail, findsOneWidget);
  for (final age in const ['31', '27', '25']) {
    expect(find.descendant(of: rail, matching: find.textContaining(RegExp('\\b$age\\b'))), findsNothing, reason: 'age $age on a card');
  }
  expect(find.descendant(of: rail, matching: find.byType(GradientPillButton)), findsNothing);
  expect(find.byType(FriendButton), findsNothing);
}

void _placeLineOneLine(WidgetTester tester) => _oneLineEllipsis(tester, find.descendant(of: find.byKey(HappeningScreen.placeKey), matching: find.textContaining('in ')));

/// Teleport sheet / Get Plus limits for a plan state.
SeekerItemLimits _limits({required String state, required bool canUpgrade}) => SeekerItemLimits(
      plans: const KindLimit(limit: 4, used: 0),
      events: const KindLimit(limit: 2, used: 0),
      joinRequests: const KindLimit(limit: 3, used: 0),
      planStateWire: state,
      canUpgrade: canUpgrade,
    );

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);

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

  group('H1 (switch on: Teleport banner, People Near You rail, Events Near You rail)', () {
    for (final (size, scale) in [..._scrolling, (_tablet, 1.0)]) {
      testWidgets('H1 at ${_name('H1', size, scale)}', (tester) async {
        installLoc();
        installMe(nearMe: true, travelMode: true);
        _serve(_open());
        await _pump(tester, size: size, scale: scale);
        expect(find.byKey(TeleportBanner.tapKey), findsOneWidget);
        expect(find.byType(PeopleNearRail), findsOneWidget);
        expect(find.byType(LockedPeopleBlock), findsNothing);
        expect(find.byKey(HappeningScreen.eventsTitleKey), findsOneWidget);
        expect(find.text('in Nainital'), findsOneWidget);
        _placeLineOneLine(tester);
        _railNameOnly();
        expect(find.byType(EmptySectionLine), findsNothing);
        await _shot(tester, 'H1', size, scale);
        await _end(tester);
      });
    }

    testWidgets('H1 scrolled (H2 merged: the events rail) at 392x800', (tester) async {
      installLoc();
      installMe(nearMe: true, travelMode: true);
      _serve(_open());
      await _pump(tester);
      await tester.ensureVisible(find.byKey(HappeningScreen.eventsTitleKey));
      await settlePhone(tester);
      expect(find.byType(EventPosterTile), findsWidgets);
      final tile = find.ancestor(of: find.byKey(EventPosterTile.keyOf('bbbbbbbb-bbbb-4bbb-8bbb-000000000001')), matching: find.byType(EventPosterTile));
      expect(tile, findsOneWidget);
      final shown = FeedCard.placeOf(tester.widget<EventPosterTile>(tile).outing).trim();
      expect(shown, _longPlace, reason: 'the event place name reaches the poster tile');
      _oneLineEllipsis(tester, find.descendant(of: tile, matching: find.text(shown)));
      expect(find.byType(FriendButton), findsNothing);
      await _shot(tester, 'H1_scrolled', _phone, 1.0);
      await _end(tester);
    });
  });

  group('H1b (switch off: locked block with 3 cards)', () {
    for (final (size, scale) in _scrolling) {
      testWidgets('H1b at ${_name('H1b', size, scale)}', (tester) async {
        installLoc();
        installMe();
        _serve(_locked());
        await _pump(tester, size: size, scale: scale);
        expect(find.byType(LockedPeopleBlock), findsOneWidget);
        expect(find.byType(PeopleNearRail), findsNothing);
        for (var i = 0; i < 3; i++) {
          final card = find.byKey(LockedPeopleBlock.cardKey(i));
          expect(card, findsOneWidget);
          expect(find.descendant(of: card, matching: find.byType(Text)), findsNothing, reason: 'locked card $i carries a name');
        }
        expect(find.byKey(LockedPeopleBlock.cardKey(3)), findsNothing);
        expect(find.byType(FriendButton), findsNothing);
        expect(find.byType(EmptySectionLine), findsNothing);
        await _shot(tester, 'H1b', size, scale);
        await tester.tap(find.byKey(LockedPeopleBlock.cardKey(0)), warnIfMissed: false);
        await settlePhone(tester);
        expect(find.byKey(const ValueKey('plus_sheet_nearMe')), findsOneWidget, reason: 'a locked card opens the Plus sheet');
        await _end(tester);
      });
    }
  });

  testWidgets('H3 bottom bar inside the shell: Home | Nearby | Trips | Chats | Profile, Nearby selected, no badge', (tester) async {
    Get.testMode = true;
    Get.put<TabConfigController>(shell.FakeTabs());
    final auth = shell.FakeAuth();
    Get.put<AuthController>(auth);
    auth.signIn(role: UserRoleKeys.seeker);
    installLoc();
    installMe(nearMe: true, travelMode: true);
    _serve(_open());
    final slots = TabSlots.bar(TabShell.slots(ShellKind.seeker));
    await _pump(
      tester,
      host: (screen) => Scaffold(
        extendBody: true,
        body: screen,
        bottomNavigationBar: TemplateBottomBar(
          items: [
            for (final s in slots)
              TemplateNavItem(index: s.index, image: s.image, label: s.label, center: s.center, activeColor: s.activeColor, badge: s.badge?.call(), badgeColor: s.badgeColor),
          ],
          selectedIndex: AppTabs.happening,
          onTap: (_) {},
          bottomInset: 0,
        ),
      ),
    );
    expect(slots.map((s) => s.label), ['Home', 'Nearby', 'Trips', 'Chats', 'Profile']);
    final xs = [for (final l in const ['Home', 'Nearby', 'Trips', 'Chats', 'Profile']) tester.getCenter(find.text(l).last).dx];
    for (var i = 1; i < xs.length; i++) {
      expect(xs[i], greaterThan(xs[i - 1]));
    }
    expect(find.byKey(const ValueKey('nav_badge')), findsNothing);
    await _shot(tester, 'H3', _phone, 1.0);
    await _end(tester);
  });

  testWidgets('E1 event page opened from a tile', (tester) async {
    final log = <String>[];
    HubLink.instance = FakeHub();
    stubSeams(log);
    TripClock.clockUtc = () => DateTime.utc(2026, 12, 2, 6);
    addTearDown(() {
      TripClock.resetClock();
      SocialLive.forgetTrip(_sampleEventId);
    });
    installLoc();
    installMe(nearMe: true, travelMode: true);
    _serve(_open());
    final id = _sampleEventId;
    t.when('GET', OutingPaths.trip(id), (_) => envelope(pageJson('outing_page_event_visitor.json', {'tripId': id})));
    t.when('GET', OutingPaths.places(id), (_) => envelope(pageJson('outing_places.json')));
    await _pump(tester, pages: [
      GetPage(name: OutingRouteNames.page, page: () => OutingPageScreen(tripId: OutingNav.tripIdOf()!, mapBuilder: fakeMap)),
    ]);
    await tester.ensureVisible(find.byKey(EventPosterTile.keyOf(id)));
    await settlePhone(tester);
    await tester.tap(find.byKey(EventPosterTile.keyOf(id)));
    await settlePhone(tester);
    await settlePhone(tester);
    expect(find.byType(OutingPageScreen), findsOneWidget);
    await _shot(tester, 'E1', _phone, 1.0);
    await _end(tester);
  });

  testWidgets('T1 Teleport sheet with ONE button (free user)', (tester) async {
    installLoc();
    installMe();
    _serve(_open());
    await _pump(tester);
    await tester.tap(find.byKey(TeleportBanner.tapKey));
    await settlePhone(tester);
    await settlePhone(tester);
    expect(find.byKey(const ValueKey('plus_sheet_travelMode')), findsOneWidget);
    expect(find.text(ItemLimitStrings.getPlus), findsOneWidget);
    for (final other in const [ItemLimitStrings.notNow, ItemLimitStrings.ok, ItemLimitStrings.close]) {
      expect(find.text(other), findsNothing);
    }
    expect(find.byWidgetPredicate((w) => w is Art3D && w.asset == ListingArt.airplane), findsWidgets);
    await _shot(tester, 'T1', _phone, 1.0);
    await _end(tester);
  });

  group('L1 (location off)', () {
    for (final (size, scale) in _scrolling) {
      testWidgets('L1 at ${_name('L1', size, scale)}', (tester) async {
        installLoc(gps: false);
        installMe();
        _serve(_open());
        await _pump(tester, size: size, scale: scale);
        expect(find.byKey(LocationOffCards.cardsKey), findsOneWidget);
        expect(find.byKey(TeleportBanner.tapKey), findsOneWidget);
        expect(happeningCalls(t), 0);
        await _shot(tester, 'L1', size, scale);
        await _end(tester);
      });
    }
  });

  testWidgets('L2 district not supported', (tester) async {
    installLoc(unsupported: true);
    installMe();
    _serve(_open());
    await _pump(tester);
    expect(find.byKey(HappeningScreen.areaKey), findsOneWidget);
    expect(happeningCalls(t), 0);
    await _shot(tester, 'L2', _phone, 1.0);
    await _end(tester);
  });

  testWidgets('H-409 location block (GPS on, no event city; Z25, no mock frame)', (tester) async {
    installLoc();
    installMe(city: null);
    t.when('GET', OutingPaths.happening, (c) => throw refusal(c.path, 409, 'LocationRequired', _x('error_LocationRequired.json')['data']));
    await _pump(tester);
    expect(find.byKey(HappeningScreen.noAreaKey), findsOneWidget);
    expect(find.text(HappeningStrings.noAreaYet), findsOneWidget);
    expect(find.byKey(LocationOffCards.cardsKey), findsNothing);
    await _shot(tester, 'H-409', _phone, 1.0);
    await _end(tester);
  });

  testWidgets('S1 skeleton', (tester) async {
    installLoc();
    installMe();
    _serve(_open());
    final gate = Completer<void>();
    t.gate = gate;
    await _pump(tester);
    expect(find.byKey(HappeningSkeleton.skeletonKey), findsOneWidget);
    await _shot(tester, 'S1', _phone, 1.0);
    t.gate = null;
    gate.complete();
    await _end(tester);
  });

  group('N1 (no people, events shown)', () {
    for (final (size, scale) in _scrolling) {
      testWidgets('N1 at ${_name('N1', size, scale)}', (tester) async {
        installLoc();
        installMe(nearMe: true);
        _serve(_noPeople());
        await _pump(tester, size: size, scale: scale);
        _emptyPeopleSection();
        expect(find.byKey(HappeningScreen.eventsTitleKey), findsOneWidget);
        await _shot(tester, 'N1', size, scale);
        await _end(tester);
      });
    }
  });

  testWidgets('N2 nothing at all: events heading with its line, no taxi or stay section', (tester) async {
    installLoc();
    installMe();
    _serve(_bannerOnly());
    hapRails.taxis = [];
    hapRails.stays = [];
    await _pump(tester);
    _emptyPeopleSection();
    expect(find.byKey(TeleportBanner.tapKey), findsOneWidget);
    expect(find.text(HappeningStrings.events), findsOneWidget);
    expect(find.text(HappeningStrings.noEvents), findsOneWidget);
    expect(find.byType(EventPosterTile), findsNothing);
    expect(find.byType(StateCard), findsNothing);
    expect(find.text(HappeningStrings.taxis), findsNothing);
    expect(find.text(HappeningStrings.stays), findsNothing);
    await _shot(tester, 'N2', _phone, 1.0);
    await _end(tester);
  });

  group('S3 (offline banner over the saved copy)', () {
    for (final (size, scale) in _scrolling) {
      testWidgets('S3 at ${_name('S3', size, scale)}', (tester) async {
        installLoc();
        installMe(nearMe: true);
        var off = false;
        t.when('GET', OutingPaths.happening, (_) {
          if (off) throw offlineError(OutingPaths.happening);
          return envelope(_open());
        });
        final c = await _pump(tester, size: size, scale: scale);
        off = true;
        unawaited(c.pullRefresh());
        await tester.pump(const Duration(seconds: 3));
        await tester.pump(const Duration(seconds: 6));
        await settlePhone(tester);
        expect(find.byKey(HappeningScreen.offlineBannerKey), findsOneWidget);
        expect(find.text(HappeningStrings.offlineSaved), findsOneWidget);
        expect(find.byType(EventPosterTile), findsWidgets);
        await _shot(tester, 'S3', size, scale);
        await _end(tester);
      });
    }
  });

  testWidgets('S4 error', (tester) async {
    installLoc();
    installMe();
    t.when('GET', OutingPaths.happening, (c) => throw refusal(c.path, 500, 'ServerError'));
    await _pump(tester);
    expect(find.byKey(HappeningScreen.errorKey), findsOneWidget);
    expect(find.text(OutingStrings.retry), findsOneWidget);
    await _shot(tester, 'S4', _phone, 1.0);
    await _end(tester);
  });

  group('plan states: Teleport tap and the people Get Plus render the existing PlusView variants', () {
    Future<void> setUpState(String state, {required bool canUpgrade, bool paused = false}) async {
      installLoc();
      final me = installMe();
      me.me.value = SocialMe(itemLimits: _limits(state: state, canUpgrade: canUpgrade), eventCity: nainital);
      if (paused) installSeeker(SeekerMe.onHold(paused: true));
      _serve(_locked());
    }

    /// The sheet body keeps the caller's line and, when held, the reason (fix payment / resume); no reason otherwise.
    void expectBody(WidgetTester tester, Finder sheet, String line, String? reason) {
      final body = find.descendant(of: sheet, matching: find.byKey(const ValueKey('plan_sheet_body')));
      expect(body, findsOneWidget);
      final text = tester.widget<Text>(body).data!;
      expect(text, contains(line));
      for (final r in const [ItemLimitStrings.fixToUse, ItemLimitStrings.resumeToUse]) {
        expect(text.contains(r), r == reason, reason: 'body "$text" and reason "$r"');
      }
    }

    for (final (label, state, canUpgrade, paused, primary, secondary, reason) in [
      ('canUpgrade false', 'Free', false, false, ItemLimitStrings.ok, null, null),
      ('held (payment failed)', 'OnHold', false, false, ItemLimitStrings.fixPayment, ItemLimitStrings.notNow, ItemLimitStrings.fixToUse),
      ('paused', 'OnHold', false, true, ItemLimitStrings.resumeInPlay, ItemLimitStrings.notNow, ItemLimitStrings.resumeToUse),
    ]) {
      testWidgets('Teleport tap, $label', (tester) async {
        await setUpState(state, canUpgrade: canUpgrade, paused: paused);
        await _pump(tester);
        await tester.tap(find.byKey(TeleportBanner.tapKey));
        await settlePhone(tester);
        await settlePhone(tester);
        final sheet = find.byKey(const ValueKey('plus_sheet_travelMode'));
        expect(sheet, findsOneWidget);
        expect(find.descendant(of: sheet, matching: find.text(primary)), findsOneWidget);
        expect(find.descendant(of: sheet, matching: find.text(ItemLimitStrings.getPlus)), findsNothing);
        expectBody(tester, sheet, HappeningStrings.travelModePlus, reason);
        if (secondary == null) {
          expect(find.descendant(of: sheet, matching: find.text(ItemLimitStrings.notNow)), findsNothing);
        } else {
          expect(find.descendant(of: sheet, matching: find.text(secondary)), findsOneWidget);
        }
        await tester.tap(find.descendant(of: sheet, matching: find.text(primary)));
        await settlePhone(tester);
        expect(actions.calls, primary == ItemLimitStrings.ok ? isEmpty : ['play']);
        await _end(tester);
      });

      testWidgets('people Get Plus, $label', (tester) async {
        await setUpState(state, canUpgrade: canUpgrade, paused: paused);
        await _pump(tester);
        await tester.tap(find.byKey(LockedPeopleBlock.getPlusKey));
        await settlePhone(tester);
        await settlePhone(tester);
        final sheet = find.byKey(const ValueKey('plus_sheet_nearMe'));
        expect(sheet, findsOneWidget);
        expect(find.descendant(of: sheet, matching: find.text(primary)), findsOneWidget);
        expect(find.descendant(of: sheet, matching: find.text(ItemLimitStrings.getPlus)), findsNothing);
        expectBody(tester, sheet, PeopleStrings.nearLockedLine, reason);
        await _end(tester);
      });
    }
  });
}
