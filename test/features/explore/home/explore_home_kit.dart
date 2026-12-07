import 'dart:convert';
import 'dart:io';

import 'package:bakhli/features/explore/home/destinations_store.dart';
import 'package:bakhli/features/explore/home/explore_home_controller.dart';
import 'package:bakhli/features/explore/models/explore_models.dart';
import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../outings/data/fake_outing_transport.dart';

export '../../outings/data/fake_outing_transport.dart' show FakeOutingTransport, envelope, refusal;

const String exploreSamples = 'test/features/explore/kit/samples';

Map<String, dynamic> exploreSample(String name) => jsonDecode(File('$exploreSamples/$name').readAsStringSync()) as Map<String, dynamic>;

/// The contract sample of `/trips/explore` without network photos (tests never fetch images).
Map<String, dynamic> exploreHomeJson() {
  final j = exploreSample('explore_home.json');
  for (final p in j['travellers'] as List) {
    (p as Map)['photoUrl'] = null;
    p['cardPhotoUrl'] = null;
  }
  for (final d in j['destinations'] as List) {
    (d as Map)['imageUrl'] = null;
    d['coverUrl'] = null;
  }
  j['latestEvents'] = latestEventsJson();
  for (final key in const ['trending', 'upcoming', 'latestEvents']) {
    for (final o in j[key] as List) {
      (o as Map)['coverUrl'] = null;
    }
  }
  return j;
}

/// `latestEvents` as served (newest first): copies of the sample event in different cities.
List<Map<String, dynamic>> latestEventsJson([List<(String, String, String)>? events]) {
  final event = (exploreSample('explore_home.json')['latestEvents'] as List).first as Map<String, dynamic>;
  return [
    for (final (id, title, city) in events ?? const [('latest-1', 'Ridge night walk', 'Shimla'), ('latest-2', 'Lake clean-up', 'Nainital')])
      {
        ...event,
        'tripId': id,
        'title': title,
        'city': {...event['city'] as Map<String, dynamic>, 'name': city},
      },
  ];
}

ExploreHome fullHome() => ExploreHome.fromJson(exploreHomeJson());

ExploreHome homeWith({bool travellers = false, bool trending = false, bool upcoming = false, bool destinations = false, bool latestEvents = false}) {
  final h = fullHome();
  return ExploreHome(
    travellers: travellers ? h.travellers : const [],
    trending: trending ? h.trending : const [],
    upcoming: upcoming ? h.upcoming : const [],
    destinations: destinations ? h.destinations : const [],
    latestEvents: latestEvents ? h.latestEvents : const [],
  );
}

List<Outing> feedItems() => OutingPageOf.fromJson(exploreSample('feed_all_page.json'), Outing.parse).items;

/// Destinations sample without network photos.
Map<String, dynamic> destinationsJson() {
  final j = exploreSample('destinations.json');
  for (final d in j['items'] as List) {
    (d as Map)['imageUrl'] = null;
    d['coverUrl'] = null;
  }
  return j;
}

/// Feed page JSON with [ids] as trip ids (copies of the first sample card) and [next] as cursor.
Map<String, dynamic> feedPageJson(List<String> ids, {String? next}) {
  final first = (exploreSample('feed_all_page.json')['items'] as List).cast<Map<String, dynamic>>().firstWhere((o) => o['kind'] == 'plan');
  return {
    'items': [for (final id in ids) {...first, 'tripId': id, 'title': 'Plan $id'}],
    'nextCursor': next,
  };
}

class ExploreRepoKit {
  ExploreRepoKit() {
    repo = OutingRepository(transport: transport, cache: OutingCache(box: MemoryOutingBox(), currentUser: () => user, clock: () => now));
  }

  final FakeOutingTransport transport = FakeOutingTransport();
  late final OutingRepository repo;
  DateTime now = DateTime(2026, 12, 2, 10);
  String user = 'user-a';
}

/// A controller that makes no call by itself: the test sets its state.
class StillExploreController extends ExploreHomeController {
  StillExploreController() : super(userIdOf: () => 'user-a');

  int loads = 0;

  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  Future<void> load({bool force = false}) async => loads++;
}

StillExploreController putExplore({ExploreHome? home, bool loading = false, bool failed = false, bool offline = false}) {
  if (Get.isRegistered<ExploreHomeController>()) Get.delete<ExploreHomeController>(force: true);
  final c = Get.put<ExploreHomeController>(StillExploreController()) as StillExploreController;
  c.home.value = home;
  c.firstLoading.value = loading;
  c.failed.value = failed;
  c.offline.value = offline;
  return c;
}

DestinationsStore storeWith(ExploreRepoKit kit) => DestinationsStore(repository: kit.repo, clock: () => kit.now, userIdOf: () => kit.user);

final List<String> exploreVisited = <String>[];

List<GetPage<dynamic>> exploreStubPages(List<String> routes) => [
      for (final r in routes)
        GetPage(
          name: r,
          page: () {
            exploreVisited.add(r);
            return Scaffold(body: Text('route $r ${Get.arguments}'));
          },
        ),
    ];
