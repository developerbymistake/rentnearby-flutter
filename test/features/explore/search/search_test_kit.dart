import 'dart:async';
import 'dart:convert';

import 'package:bakhli/features/explore/search/place_index_store.dart';
import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/features/trip/data/trip_city_catalog.dart';
import 'package:bakhli/features/trip/models/trip_city_model.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

export '../../outings/page/outing_page_test_kit.dart';

const TripCityModel nainital = TripCityModel(cityKey: 210000001, name: 'Nainital', stateName: 'Uttarakhand', latitude: 29.38, longitude: 79.46, isPopularDestination: true);
const TripCityModel rishikesh = TripCityModel(cityKey: 210000002, name: 'Rishikesh', stateName: 'Uttarakhand', latitude: 30.08, longitude: 78.27, isPopularDestination: true);
const TripCityModel manali = TripCityModel(cityKey: 220000001, name: 'Manali', stateName: 'Himachal Pradesh', latitude: 32.24, longitude: 77.18);
const TripCityModel closed = TripCityModel(cityKey: 220000009, name: 'Nainagar', stateName: 'Himachal Pradesh', latitude: 31, longitude: 77, status: TripCityStatus.notReady);

const List<TripCityModel> cities = [nainital, rishikesh, manali, closed];

/// A catalog whose load is held by [gate] and may fail; it has no data until a load succeeds.
class SlowCatalog extends TripCityCatalog {
  SlowCatalog({this.fail = false, List<TripCityModel>? data}) : _data = data ?? cities;

  bool fail;
  final List<TripCityModel> _data;
  Completer<void> gate = Completer<void>();
  bool loaded = false;
  int loads = 0;

  @override
  void warmFromDisk() {}

  @override
  bool get hasData => loaded;

  @override
  Future<List<TripCityModel>> load({bool force = false}) async {
    loads++;
    await gate.future;
    if (fail) throw Exception('offline');
    loaded = true;
    return _data;
  }

  @override
  List<TripCityModel> search(String q) => loaded ? [for (final c in _data) if (c.name.toLowerCase().contains(q.toLowerCase())) c] : const [];
}

/// Records the route arguments of a pushed page.
class ArgsProbe extends StatelessWidget {
  const ArgsProbe(this.name, {super.key});

  final String name;

  static final List<(String, Object?)> pushed = [];

  @override
  Widget build(BuildContext context) {
    pushed.add((name, Get.arguments));
    return Scaffold(body: Text('route $name'));
  }
}

GetPage probePage(String name) => GetPage(name: name, page: () => ArgsProbe(name));

/// A place index with no network and no disk: rows `[name, cityKey, category]`.
PlaceIndexStore memoryIndex({List<List<Object?>> spots = const [], bool fail = false}) => PlaceIndexStore(
      box: MemoryOutingBox(),
      fetch: (_) async {
        if (fail) throw Exception('offline');
        return PlaceIndexAnswer(status: 200, bytes: utf8.encode(jsonEncode({'version': 'v1', 'spots': spots})), etag: '"v1"');
      },
    );

const List<List<Object?>> spotRows = [
  ['Naini Lake', 210000001, 'lake'],
  ['Naina Peak', 210000001, 'viewpoint'],
  ['Nain Cave', 220000009, 'cave'],
];
