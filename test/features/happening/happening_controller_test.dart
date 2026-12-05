import 'dart:async';

import 'package:bakhli/config/app_tabs.dart';
import 'package:bakhli/config/offline_copy.dart';
import 'package:bakhli/controllers/tab_config_controller.dart';
import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/explore/models/explore_models.dart';
import 'package:bakhli/features/happening/happening_controller.dart';
import 'package:bakhli/features/happening/nearby_rails.dart';
import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/models/outing_places.dart';
import 'package:bakhli/features/plan_limits/item_limit_models.dart';
import 'package:bakhli/features/social/shared/data/social_me_api.dart';
import 'package:bakhli/models/city_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'happening_test_kit.dart';

late FakeOutingTransport t;

HappeningController _make({SocialMeApi? api, DateTime Function()? clock}) =>
    Get.put(HappeningController(repository: OutingRepository.instance, meApi: api ?? HapMeApi(), clock: clock));

void main() {
  setUp(() {
    t = FakeOutingTransport();
    useRepo(t);
    OfflineCopy.clear();
  });
  tearDown(() {
    OfflineCopy.clear();
    Get.reset();
  });

  testWidgets('no call before the first visit; open syncs the event city once, then loads the own district', (tester) async {
    installLoc();
    installMe(nearMe: true);
    serveHappening(t);
    final api = HapMeApi();
    final c = _make(api: api);
    await tester.pump();
    expect(t.calls, isEmpty);
    expect(api.puts, 0);
    await c.open();
    await c.open();
    expect(api.puts, 1);
    expect(happeningCalls(t), 1);
    expect(t.calls.single.params?['cityKey'], isNull);
    expect(c.load.value, HappeningLoad.ready);
    expect(c.view, HappeningView.content);
    expect(c.district.value?.name, 'Nainital');
    expect(c.events.length, 2);
    expect(c.people.value.items.length, 3);
    expect(c.placeName, 'Nainital');
  });

  testWidgets('L1: GPS off or no permission = location off, no server call', (tester) async {
    installLoc(gps: false);
    installMe();
    serveHappening(t);
    final api = HapMeApi();
    final c = _make(api: api);
    await c.open();
    expect(c.view, HappeningView.locationOff);
    expect(happeningCalls(t), 0);
    expect(api.puts, 0);
    Get.reset();

    installLoc(permission: false);
    installMe();
    final c2 = _make();
    await c2.open();
    expect(c2.view, HappeningView.locationOff);
    expect(happeningCalls(t), 0);
  });

  testWidgets('L1 -> GPS on: the worker syncs and loads', (tester) async {
    final loc = installLoc(gps: false);
    installMe();
    serveHappening(t);
    final api = HapMeApi();
    final c = _make(api: api);
    await c.open();
    loc.gpsEnabled.value = true;
    await tester.pump();
    await tester.pump();
    expect(api.puts, 1);
    expect(happeningCalls(t), 1);
    expect(c.view, HappeningView.content);
  });

  testWidgets('L2: district not supported = unsupported, no server call', (tester) async {
    installLoc(unsupported: true);
    installMe();
    serveHappening(t);
    final c = _make();
    await c.open();
    expect(c.view, HappeningView.unsupported);
    expect(c.load.value, HappeningLoad.unsupported);
    expect(happeningCalls(t), 0);
  });

  testWidgets('a failed sync + 409 LocationRequired = the location block (never L1); pull-to-refresh syncs again and loads', (tester) async {
    installLoc();
    installMe(city: null);
    var required = true;
    t.when('GET', OutingPaths.happening, (_) {
      if (required) throw refusal(OutingPaths.happening, 409, 'LocationRequired');
      return envelope(happeningJson());
    });
    final api = HapMeApi(city: null, fail: true);
    final c = _make(api: api);
    await c.open();
    expect(c.load.value, HappeningLoad.locationRequired);
    expect(c.view, HappeningView.noArea);
    expect(c.outside.value, isFalse);
    expect(c.showTeleport, isTrue);
    api.fail = false;
    required = false;
    await c.pullRefresh();
    expect(api.puts, 2);
    expect(happeningCalls(t), 2);
    expect(c.view, HappeningView.content);
    expect(c.placeName, 'Nainital');
  });

  testWidgets('a failed sync is tried again at the next reload trigger, a good one is not repeated', (tester) async {
    final loc = installLoc();
    installMe();
    serveHappening(t);
    final api = HapMeApi(fail: true);
    final c = _make(api: api);
    await c.open();
    expect(api.puts, 1);
    expect(c.view, HappeningView.content);
    api.fail = false;
    loc.gpsEnabled.value = false;
    await tester.pump();
    loc.gpsEnabled.value = true;
    await tester.pump();
    await tester.pump();
    expect(api.puts, 2);
    loc.gpsEnabled.value = false;
    await tester.pump();
    loc.gpsEnabled.value = true;
    await tester.pump();
    await tester.pump();
    expect(api.puts, 2);
  });

  testWidgets('own district = the server answer: far from every catalog city but inside a district still loads', (tester) async {
    installLoc();
    installMe(city: null);
    serveHappening(t);
    final api = HapMeApi(city: null);
    final c = _make(api: api);
    await c.open();
    expect(c.outside.value, isFalse);
    expect(c.view, HappeningView.content);
    expect(c.district.value?.id, 'd-own');
    expect(c.placeName, 'Nainital');
    expect(c.ownCity, isNull);
  });

  testWidgets('header and body name the same district: the server district wins over the GPS district', (tester) async {
    final loc = installLoc();
    loc.selectedDistrict.value = DistrictModel(id: 'd-gps', name: 'Almora', isActive: true);
    installMe();
    serveHappening(t);
    final c = _make();
    expect(c.placeName, 'Almora');
    await c.open();
    expect(c.district.value?.name, 'Nainital');
    expect(c.placeName, 'Nainital');
    Get.reset();

    t = FakeOutingTransport();
    useRepo(t);
    final loc2 = installLoc();
    loc2.selectedDistrict.value = DistrictModel(id: 'd-gps', name: 'Almora', isActive: true);
    installMe();
    serveHappening(t, failed: true);
    final c2 = _make();
    await c2.open();
    expect(c2.view, HappeningView.failed);
    expect(c2.placeName, 'Nainital');
  });

  testWidgets('server says outside every active district = L2 unsupported, no home call, never the retry line', (tester) async {
    installLoc();
    installMe();
    serveHappening(t, locationRequired: true);
    final api = HapMeApi(district: null);
    final c = _make(api: api);
    await c.open();
    expect(c.outside.value, isTrue);
    expect(c.view, HappeningView.unsupported);
    expect(c.load.value, HappeningLoad.unsupported);
    expect(c.placeName, isNull);
    expect(c.showTeleport, isTrue);
    expect(happeningCalls(t), 0);
  });

  testWidgets('outside -> back inside: pull-to-refresh asks the server again and loads the own district', (tester) async {
    installLoc();
    installMe();
    serveHappening(t);
    final api = HapMeApi(district: null);
    final c = _make(api: api);
    await c.open();
    expect(c.view, HappeningView.unsupported);
    await c.pullRefresh();
    expect(api.puts, 2);
    expect(c.view, HappeningView.unsupported);
    api.district = ownDistrict;
    await c.pullRefresh();
    expect(api.puts, 3);
    expect(c.outside.value, isFalse);
    expect(c.view, HappeningView.content);
    expect(c.placeName, 'Nainital');
  });

  testWidgets('a GPS district change asks the server again; the header follows the new server district', (tester) async {
    final loc = installLoc();
    installMe();
    var name = 'Nainital';
    t.when('GET', OutingPaths.happening, (_) => envelope(happeningJson(districtId: 'd-$name', districtName: name)));
    final api = HapMeApi();
    final c = _make(api: api);
    await c.open();
    expect(api.puts, 1);
    name = 'Almora';
    api.district = const DistrictRef(id: 'd-Almora', name: 'Almora');
    loc.selectedDistrict.value = DistrictModel(id: 'd-Almora', name: 'Almora', isActive: true);
    await tester.pump();
    await tester.pump();
    expect(api.puts, 2);
    expect(c.district.value?.name, 'Almora');
    expect(c.placeName, 'Almora');
  });

  testWidgets('sync seq guard: an older event city answer that lands after a newer one is dropped', (tester) async {
    final loc = installLoc();
    installMe();
    t.when('GET', OutingPaths.happening, (_) => envelope(happeningJson(districtId: 'd-Almora', districtName: 'Almora')));
    final api = _OrderedMeApi();
    final c = _make(api: api);
    unawaited(c.open());
    await tester.pump();
    expect(api.pending.length, 1);
    loc.selectedDistrict.value = DistrictModel(id: 'd-Almora', name: 'Almora', isActive: true);
    await tester.pump();
    await tester.pump();
    expect(api.pending.length, 2);
    api.answer(1, const DistrictRef(id: 'd-Almora', name: 'Almora'));
    await tester.pump();
    await tester.pump();
    expect(c.outside.value, isFalse);
    api.answer(0, null);
    await tester.pump();
    await tester.pump();
    expect(c.outside.value, isFalse);
    expect(c.areaUnsupported, isFalse);
    expect(c.view, HappeningView.content);
    expect(c.placeName, 'Almora');
  });

  testWidgets('an active teleport is not blocked by the outside answer; clearing it returns to L2', (tester) async {
    installLoc();
    installMe(travelMode: true);
    serveHappening(t);
    final c = _make(api: HapMeApi(district: null));
    await c.open();
    expect(c.view, HappeningView.unsupported);
    await c.teleport(goa);
    expect(c.view, HappeningView.content);
    expect(c.placeName, 'Goa');
    await c.teleport(nainital);
    expect(c.view, HappeningView.unsupported);
  });

  test('EventCityResult reads district and inDistrict; an answer without them is outside', () {
    final inside = EventCityResult.fromJson({
      'available': true,
      'withinGuard': false,
      'inDistrict': true,
      'district': {'id': 'd-own', 'name': 'Nainital'},
    });
    expect(inside.inDistrict, isTrue);
    expect(inside.district?.id, 'd-own');
    expect(inside.district?.name, 'Nainital');
    expect(inside.eventCity, isNull);
    final outside = EventCityResult.fromJson({'available': true, 'withinGuard': false, 'inDistrict': false});
    expect(outside.inDistrict, isFalse);
    expect(outside.district, isNull);
  });

  testWidgets('failed load with nothing shown = failed; offline with nothing = offline; neither is content', (tester) async {
    installLoc();
    installMe();
    serveHappening(t, failed: true);
    final c = _make();
    await c.open();
    expect(c.view, HappeningView.failed);
    expect(c.showTeleport, isFalse);
    Get.reset();

    t = FakeOutingTransport();
    useRepo(t);
    installLoc();
    installMe();
    serveHappening(t, offline: true);
    final c2 = _make();
    unawaited(c2.open());
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 6));
    await tester.pump();
    expect(c2.load.value, HappeningLoad.offline);
    expect(c2.view, HappeningView.offline);
    expect(OfflineCopy.has(AppTabs.happening), isFalse);
  });

  testWidgets('offline with a saved copy keeps the content, shows the banner and keeps OfflineCopy on', (tester) async {
    installLoc();
    installMe(nearMe: true);
    var off = false;
    t.when('GET', OutingPaths.happening, (c) {
      if (off) throw offlineError(OutingPaths.happening);
      return envelope(happeningJson());
    });
    final c = _make();
    await c.open();
    expect(OfflineCopy.has(AppTabs.happening), isTrue);
    off = true;
    unawaited(c.pullRefresh());
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 6));
    await tester.pump();
    expect(c.load.value, HappeningLoad.offline);
    expect(c.view, HappeningView.content);
    expect(c.showOfflineBanner, isTrue);
    expect(c.events, isNotEmpty);
    expect(OfflineCopy.has(AppTabs.happening), isTrue);
  });

  testWidgets('an empty answer (N2) clears OfflineCopy; onClose turns it off', (tester) async {
    installLoc();
    installMe();
    var empty = false;
    t.when('GET', OutingPaths.happening, (_) => envelope(empty ? happeningJson(people: 0, events: 0) : happeningJson()));
    final c = _make();
    await c.open();
    expect(OfflineCopy.has(AppTabs.happening), isTrue);
    empty = true;
    await c.pullRefresh();
    expect(c.hasCopy, isFalse);
    expect(OfflineCopy.has(AppTabs.happening), isFalse);
    empty = false;
    await c.pullRefresh();
    expect(OfflineCopy.has(AppTabs.happening), isTrue);
    Get.delete<HappeningController>();
    expect(OfflineCopy.has(AppTabs.happening), isFalse);
  });

  testWidgets('teleport: another city loads with cityKey; picking the own city inside the fresh window shows the own district from the cache', (tester) async {
    installLoc();
    installMe(travelMode: true);
    serveHappening(t);
    final c = _make();
    await c.open();
    await c.teleport(goa);
    expect(c.teleportCity.value, goa);
    expect(t.calls.last.params?['cityKey'], goa.key);
    expect(c.district.value?.name, 'District 5');
    expect(c.placeName, 'Goa');
    final before = happeningCalls(t);
    await c.teleport(nainital);
    expect(c.teleportCity.value, isNull);
    expect(c.teleported, isFalse);
    expect(happeningCalls(t), before);
    expect(c.district.value?.name, 'Nainital');
    expect(c.placeName, 'Nainital');
    expect(c.view, HappeningView.content);
  });

  testWidgets('teleport: picking the own city after the fresh window calls without cityKey', (tester) async {
    var now = DateTime(2026, 12, 2, 10);
    OutingRepository.instance =
        OutingRepository(transport: t, cache: OutingCache(box: MemoryOutingBox(), currentUser: () => 'user-1', clock: () => now));
    installLoc();
    installMe(travelMode: true);
    serveHappening(t);
    final c = _make();
    await c.open();
    await c.teleport(goa);
    expect(t.calls.last.params?['cityKey'], goa.key);
    final before = happeningCalls(t);
    now = now.add(OutingCache.fresh + const Duration(seconds: 1));
    await c.teleport(nainital);
    expect(happeningCalls(t), before + 1);
    final last = t.calls.lastWhere((x) => x.path == OutingPaths.happening);
    expect(last.params?['cityKey'], isNull);
    expect(c.teleportCity.value, isNull);
    expect(c.district.value?.name, 'Nainital');
    expect(c.placeName, 'Nainital');
  });

  testWidgets('teleport 403 travelMode: clears the teleport, reports the Plus data, reloads the own district', (tester) async {
    installLoc();
    installMe();
    serveHappening(t, teleportRefused: true);
    final c = _make();
    PlusRequiredData? got;
    c.onPlusRequired = (d) => got = d;
    await c.open();
    await c.teleport(goa);
    await tester.pump();
    expect(got?.feature, 'travelMode');
    expect(c.teleportCity.value, isNull);
    expect(c.district.value?.name, 'Nainital');
    expect(c.view, HappeningView.content);
  });

  testWidgets('an active teleport skips L1 and L2; clearing it returns to L1', (tester) async {
    final loc = installLoc();
    installMe(travelMode: true);
    serveHappening(t);
    final c = _make();
    await c.open();
    await c.teleport(goa);
    loc.gpsEnabled.value = false;
    await tester.pump();
    await tester.pump();
    expect(c.view, HappeningView.content);
    loc.districtUnavailable.value = true;
    await tester.pump();
    expect(c.view, HappeningView.content);
    await c.teleport(nainital);
    expect(c.view, HappeningView.locationOff);
  });

  testWidgets('seq guard: an own load that lands after a teleport is dropped', (tester) async {
    installLoc();
    installMe(travelMode: true);
    serveHappening(t);
    final c = _make();
    final gate = Completer<void>();
    t.gate = gate;
    unawaited(c.open());
    await tester.pump();
    unawaited(c.teleport(goa));
    await tester.pump();
    t.gate = null;
    gate.complete();
    await tester.pump();
    await tester.pump();
    expect(c.teleportCity.value, goa);
    expect(c.district.value?.name, 'District 5');
    expect(c.events.first.tripId, startsWith('c5'));
  });

  testWidgets('events are cut to 10 and never paged', (tester) async {
    installLoc();
    installMe();
    serveHappening(t, own: happeningJson(events: 14, next: '1'));
    final c = _make();
    await c.open();
    expect(c.events.length, HappeningController.maxEvents);
    expect(t.calls.where((x) => x.path == OutingPaths.feed), isEmpty);
  });

  testWidgets('rails with a device point: the feeds with district, point and page size 5', (tester) async {
    installLoc();
    installMe();
    serveHappening(t);
    final c = _make();
    await c.open();
    expect(hapRails.calls.map((x) => x.$1), ['/taxis/feed', '/stays/feed']);
    for (final (_, params) in hapRails.calls) {
      expect(params.keys, unorderedEquals(['districtId', 'lat', 'lng', 'pageSize']));
      expect(params['districtId'], 'd-own');
      expect(params['pageSize'], 5);
      expect(params['lat'], closeTo(29.38, 1e-6));
      expect(params['lng'], closeTo(79.45, 1e-6));
    }
    expect(c.taxis.value.state, NearRailState.ready);
    expect(c.stays.value.items.map((e) => e.id), ['s0', 's1', 's2']);
    expect(c.stays.value.items.first.place, 'Nainital');
    expect(c.stays.value.items.first.tag, 'Homestay');
    expect(c.stays.value.items.first.facts.map((f) => f.label), ['Deluxe']);
  });

  testWidgets('rails under teleport: browse without any point; back home uses the feeds again', (tester) async {
    installLoc();
    installMe(travelMode: true);
    serveHappening(t);
    final c = _make();
    await c.open();
    hapRails.calls.clear();
    await c.teleport(goa);
    expect(hapRails.calls.map((x) => x.$1), ['/taxis/browse', '/stays/browse']);
    for (final (_, params) in hapRails.calls) {
      expect(params, {'districtId': 'd-5', 'pageSize': 5});
    }
    hapRails.calls.clear();
    await c.backToMyCity();
    expect(hapRails.calls.map((x) => x.$1), ['/taxis/feed', '/stays/feed']);
  });

  testWidgets('rail order: featured first, no repeats, at most 5', (tester) async {
    installLoc();
    installMe();
    serveHappening(t);
    hapRails.featuredStays = [stayJson('s3', featured: true)];
    hapRails.stays = [for (var i = 0; i < 7; i++) stayJson('s$i')];
    final c = _make();
    await c.open();
    expect(c.stays.value.items.map((e) => e.id), ['s3', 's0', 's1', 's2', 's4']);
  });

  testWidgets('tab off hides that rail; a failed rail is failed, not empty; pull to refresh recovers', (tester) async {
    installLoc();
    installMe();
    serveHappening(t);
    hapRails.off.add('taxis');
    hapRails.broken.add('stays');
    final c = _make();
    await c.open();
    expect(c.taxis.value.state, NearRailState.hidden);
    expect(c.stays.value.state, NearRailState.failed);
    hapRails.off.clear();
    hapRails.broken.clear();
    await c.pullRefresh();
    expect(c.taxis.value.state, NearRailState.ready);
    expect(c.stays.value.state, NearRailState.ready);
    hapRails.broken.add('stays');
    await c.pullRefresh();
    expect(c.stays.value.state, NearRailState.ready);
    expect(c.stays.value.items, isNotEmpty);
  });

  testWidgets('a tab that is off is hidden without a request; on and off follow the tab state without a reload', (tester) async {
    installLoc();
    installMe();
    final tabs = installTabs()..off.add(AppTabKeys.taxi);
    serveHappening(t);
    final c = _make();
    await c.open();
    expect(hapRails.calls.map((x) => x.$1), ['/stays/feed']);
    expect(c.taxis.value.state, NearRailState.hidden);

    tabs.turn(AppTabKeys.taxi, on: true);
    await tester.pump();
    expect(c.taxis.value.state, NearRailState.ready);
    expect(c.taxis.value.items, isNotEmpty);

    hapRails.calls.clear();
    tabs.turn(AppTabKeys.stays, on: false);
    await tester.pump();
    expect(c.stays.value.state, NearRailState.hidden);
    expect(hapRails.calls.map((x) => x.$1), ['/taxis/feed']);

    hapRails.calls.clear();
    tabs.turn(AppTabKeys.jobs, on: false);
    await tester.pump();
    expect(hapRails.calls, isEmpty);
    expect(happeningCalls(t), 1);
  });

  testWidgets('an answer that lands after its tab went off is dropped', (tester) async {
    installLoc();
    installMe();
    final tabs = installTabs();
    serveHappening(t);
    final gate = Completer<void>();
    hapRails.gate = gate;
    final c = _make();
    unawaited(c.open());
    await tester.pump();
    hapRails.gate = null;
    tabs.turn(AppTabKeys.taxi, on: false);
    gate.complete();
    await tester.pump();
    expect(c.taxis.value.state, NearRailState.hidden);
    expect(c.stays.value.state, NearRailState.ready);
  });

  testWidgets('no district: no rail call, both rails empty', (tester) async {
    installLoc();
    installMe();
    serveHappening(t, own: happeningJson(districtId: null, events: 0));
    final c = _make();
    await c.open();
    expect(hapRails.calls, isEmpty);
    expect(c.taxis.value.state, NearRailState.ready);
    expect(c.stays.value.items, isEmpty);
  });

  testWidgets('a district change reloads the rails for the new district', (tester) async {
    final loc = installLoc();
    installMe();
    var id = 'd-own';
    t.when('GET', OutingPaths.happening, (_) => envelope(happeningJson(districtId: id)));
    final c = _make();
    await c.open();
    hapRails.calls.clear();
    id = 'd-Almora';
    loc.selectedDistrict.value = DistrictModel(id: 'd-Almora', name: 'Almora', isActive: true);
    await tester.pump();
    await tester.pump();
    expect(hapRails.calls.map((x) => x.$2['districtId']), ['d-Almora', 'd-Almora']);
  });

  testWidgets('rail seq guard: an own answer that lands after a teleport is dropped', (tester) async {
    installLoc();
    installMe(travelMode: true);
    serveHappening(t);
    final rails = hapRails;
    final gate = Completer<void>();
    rails.gate = gate;
    final c = _make();
    unawaited(c.open());
    await tester.pump();
    rails.gate = null;
    rails.taxis = [taxiJson('goa-taxi')];
    await c.teleport(goa);
    gate.complete();
    await tester.pump();
    expect(c.taxis.value.items.map((e) => e.id), ['goa-taxi']);
  });

  testWidgets('re-entry: reload only when the last good load is older than 60 s', (tester) async {
    installLoc();
    installMe();
    serveHappening(t);
    var now = DateTime(2026, 12, 2, 10);
    final c = _make(clock: () => now);
    await c.open();
    expect(happeningCalls(t), 1);
    now = now.add(const Duration(seconds: 30));
    c.onTabShown();
    await tester.pump();
    expect(happeningCalls(t), 1);
    now = now.add(const Duration(seconds: 31));
    c.onTabShown();
    await tester.pump();
    expect(happeningCalls(t), 2);
  });

  testWidgets('a Plus change (nearMe / travelMode) reloads; an event city change alone does not', (tester) async {
    installLoc();
    final me = installMe();
    serveHappening(t);
    final c = _make();
    await c.open();
    expect(happeningCalls(t), 1);
    me.applyEventCity(const EventCityResult(eventCity: goa, available: true, withinGuard: true));
    await tester.pump();
    expect(happeningCalls(t), 1);
    me.set(nearMe: true);
    await tester.pump();
    expect(happeningCalls(t), 2);
  });

  test('the event-city answer sets the stored district, and no district clears the old one', () {
    final me = installMe();
    void answer(DistrictRef? district) => me.applyEventCity(EventCityResult(eventCity: goa, district: district, available: true, withinGuard: true));
    answer(const DistrictRef(id: 'd7', name: 'North Goa'));
    expect((me.eventCity?.key, me.eventDistrict?.name), (goa.key, 'North Goa'));
    answer(const DistrictRef(id: 'd8', name: 'South Goa'));
    expect(me.eventDistrict?.name, 'South Goa', reason: 'same city key, other district');
    answer(null);
    expect((me.eventCity?.key, me.eventDistrict), (goa.key, null));
  });

  testWidgets('people: open with items, locked count only, absent; header place unknown -> null', (tester) async {
    installLoc();
    installMe();
    serveHappening(t, own: happeningJson(state: 'locked', locked: 3));
    final c = _make();
    await c.open();
    expect(c.people.value.isOpen, isFalse);
    expect(c.people.value.lockedCount, 3);
    expect(c.people.value.items, isEmpty);
    Get.reset();

    t = FakeOutingTransport();
    useRepo(t);
    final loc = installLoc(gps: false);
    loc.selectedDistrict.value = null;
    installMe();
    final c2 = _make();
    await c2.open();
    expect(c2.placeName, isNull);
  });
}

/// Event city calls that the test answers one by one, in any order.
class _OrderedMeApi extends SocialMeApi {
  final List<Completer<BuddyResult<EventCityResult>>> pending = [];

  @override
  Future<BuddyResult<EventCityResult>> setEventCity(GeoPoint point) {
    final c = Completer<BuddyResult<EventCityResult>>();
    pending.add(c);
    return c.future;
  }

  void answer(int i, DistrictRef? district) => pending[i].complete(BuddyOk(EventCityResult(
        eventCity: nainital,
        available: true,
        withinGuard: true,
        district: district,
        inDistrict: district != null,
      )));
}
