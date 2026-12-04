import 'dart:convert';
import 'dart:io';

import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/page/page_seams.dart';
import 'package:bakhli/features/trip/data/trip_city_catalog.dart';
import 'package:bakhli/features/trip/models/trip_city_model.dart';
import 'package:bakhli/services/hub_link.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../data/fake_outing_transport.dart';

export '../data/fake_outing_transport.dart';

const String tripId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';

/// Root key of `pumpPhone` (golden captures take the whole phone).
const Key phoneRoot = ValueKey('real_phone_root');

/// A sample with every photo removed (no network image in a widget test) and optional field overrides.
Map<String, dynamic> pageJson(String name, [Map<String, dynamic> overrides = const {}]) {
  final raw = jsonDecode(File('$samplesDir/$name').readAsStringSync());
  final clean = _noPhotos(raw) as Map<String, dynamic>;
  return {...clean, ...overrides};
}

Object? _noPhotos(Object? v) {
  if (v is Map) return {for (final e in v.entries) e.key as String: e.key == 'photoUrl' || e.key == 'imageUrl' ? null : _noPhotos(e.value)};
  if (v is List) return [for (final x in v) _noPhotos(x)];
  return v;
}

Map<String, dynamic> cardJson(String id, {String kind = 'plan', String title = 'Plan', Map<String, dynamic>? when, String status = 'upcoming', String myState = 'owner', bool? locked, String visibility = 'public'}) => {
      'tripId': id,
      'kind': kind,
      'title': title,
      'city': {'key': 210000001, 'name': 'Nainital', 'state': 'Uttarakhand'},
      'when': when ?? {'mode': 'exact', 'startDate': '2030-12-06', 'endDate': '2030-12-08'},
      'placeName': kind == 'event' ? 'Tallital Boat Club' : null,
      'seats': 6,
      'seatsLeft': 4,
      'goingCount': 3,
      'joinGender': 'A',
      'visibility': visibility,
      'owner': {'userId': 'u1', 'name': 'Dev', 'initial': 'D'},
      'myState': myState,
      'status': status,
      'locked': ?locked,
      'createdAt': '2026-12-02T06:15:00Z',
    };

/// Hub that never connects and records WatchOuting / UnwatchOuting.
class FakeHub extends HubLink {
  FakeHub() : super(canConnect: () => false);

  final List<String> invoked = [];

  @override
  Future<Object?> invoke(String method, [List<Object>? args]) async {
    invoked.add('$method ${args?.isNotEmpty == true ? args!.first : ''}');
    return null;
  }
}

OutingRepository repoWith(FakeOutingTransport t) =>
    OutingRepository(transport: t, cache: OutingCache(box: MemoryOutingBox(), currentUser: () => 'user-1'));

class FakeCatalog extends TripCityCatalog {
  FakeCatalog([this.cities = const []]);

  final List<TripCityModel> cities;

  @override
  void warmFromDisk() {}

  @override
  bool get hasData => true;

  @override
  Future<List<TripCityModel>> load({bool force = false}) async => cities;

  @override
  List<TripCityModel> search(String q) => [for (final c in cities) if (c.name.toLowerCase().contains(q.toLowerCase())) c];

  @override
  List<TripCityModel> popular({String? stateName}) => cities;
}

/// Swaps every cross-lane seam for a plain stub; [log] records the calls.
void stubSeams(List<String> log, {bool canCreate = true}) {
  PageSeams.ensureCanCreate = (k) async {
    log.add('gate ${k.wire}');
    return canCreate;
  };
  PageSeams.travelModePlus = (_) async => log.add('plus travelMode');
  PageSeams.pendingRequests = (_, id, _) async => log.add('requests $id');
  PageSeams.pageMenu = (_, p, {onChanged, onGone}) async => log.add('menu ${p.tripId}');
  PageSeams.taxi = (_, o) async => log.add('taxi ${o.tripId}');
  PageSeams.stay = (_, o) async => log.add('stay ${o.tripId}');
  PageSeams.removeMembersFirst = (_, k) async => log.add('removeMembersFirst');
  PageSeams.findStay = (o, p) async => log.add('findStay ${o.city.name} ${p?.latitude} ${p?.longitude}');
  PageSeams.findTaxi = (o, p) async => log.add('findTaxi ${o.city.name} ${p?.latitude} ${p?.longitude}');
  PageSeams.expenses = (id) async => log.add('expenses $id');
  PageSeams.settleUp = (id) async => log.add('settleUp $id');
  PageSeams.moneySummary = (id) async => log.add('moneySummary $id');
  PageSeams.members = (_, o) async => log.add('members ${o.tripId}');
  PageSeams.report = (_, id, _, {onBlocked}) async => log.add('report $id');
  PageSeams.joinCta = (p, _) => SizedBox(key: const ValueKey('stub_join_cta'), height: 50, child: Text(p.viewer.role.wire));
  PageSeams.lockedPageBanner = (o) => const SizedBox(key: ValueKey('stub_locked_banner'), height: 40);
  PageSeams.lockedPageActions = (o, deleted) => GestureDetector(
        key: const ValueKey('stub_locked_actions'),
        behavior: HitTestBehavior.opaque,
        onTap: () {
          log.add('locked delete ${o.tripId}');
          deleted();
        },
        child: const SizedBox(height: 50, width: 200),
      );
  PageSeams.lockedCardLine = (o, {onDelete}) => const SizedBox(key: ValueKey('stub_locked_line'), height: 30);
  PageSeams.lockedCard = (o, when, {onDelete, onTap}) => SizedBox(key: const ValueKey('stub_locked_card'), height: 90, child: Text(o.title));
  PageSeams.planStateStrip = () => const SizedBox(key: ValueKey('stub_plan_strip'));
  PageSeams.lockedItemsBanner = () => const SizedBox(key: ValueKey('stub_locked_items'));
}

/// A plain box instead of the platform map.
Widget fakeMap(BuildContext _) => const ColoredBox(key: ValueKey('fake_map'), color: Colors.grey);

void expectNoOverflow(WidgetTester tester) => expect(tester.takeException(), isNull);
