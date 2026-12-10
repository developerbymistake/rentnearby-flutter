import 'dart:async';
import 'dart:convert';

import 'package:bakhli/controllers/location_controller.dart';
import 'package:bakhli/services/api_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
// ignore: depend_on_referenced_packages
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:get/get.dart';

Position _pos(double lat) => Position(
      latitude: lat,
      longitude: 79.45,
      timestamp: DateTime.now(),
      accuracy: 20,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );

class _Geo extends GeolocatorPlatform {
  final fresh = Completer<Position>();

  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<LocationPermission> checkPermission() async => LocationPermission.whileInUse;

  @override
  Future<Position?> getLastKnownPosition({bool forceLocationManager = false}) async => _pos(29);

  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) => fresh.future;

  @override
  Stream<ServiceStatus> getServiceStatusStream() => const Stream.empty();
}

class _Adapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  final pending = <Completer<ResponseBody>>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) {
    requests.add(options);
    pending.add(Completer<ResponseBody>());
    return pending.last.future;
  }

  void answer(int i, String city) => pending[i].complete(ResponseBody.fromString(
        jsonEncode({
          'data': {
            'district': {'id': 'd1', 'name': 'Nainital', 'stateName': 'Uttarakhand'},
            'nearestCityId': city,
            'cities': [
              {'id': city, 'districtId': 'd1', 'name': city, 'latitude': 29.0, 'longitude': 79.45},
            ],
          },
        }),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      ));

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late GeolocatorPlatform real;
  late _Geo geo;
  late _Adapter adapter;
  late LocationController loc;
  const channels = ['dev.fluttercommunity.plus/connectivity', 'dev.fluttercommunity.plus/connectivity_status'];

  Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 20));

  setUp(() async {
    Get.testMode = true;
    Get.reset();
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final c in channels) {
      messenger.setMockMethodCallHandler(MethodChannel(c), (call) async => call.method == 'check' ? ['wifi'] : null);
    }
    real = GeolocatorPlatform.instance;
    GeolocatorPlatform.instance = geo = _Geo();
    ApiService.init();
    ApiService.dio.httpClientAdapter = adapter = _Adapter();
    loc = Get.put(LocationController());
    for (var i = 0; i < 100 && adapter.requests.isEmpty; i++) {
      await settle();
    }
  });

  tearDown(() {
    Get.reset();
    GeolocatorPlatform.instance = real;
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final c in channels) {
      messenger.setMockMethodCallHandler(MethodChannel(c), null);
    }
  });

  test('the last known fix gives the first city while the accurate fix is still awaited', () async {
    expect(adapter.requests.single.queryParameters['lat'], 29);
    expect(adapter.requests.single.queryParameters.containsKey('includeAddress'), isFalse);
    adapter.answer(0, 'first');
    await settle();
    expect(loc.autoCity.value!.id, 'first');
    expect(loc.selectedDistrict.value!.id, 'd1');
  });

  test('the first answer is shown even when the accurate fix arrived before it', () async {
    geo.fresh.complete(_pos(29.001));
    await settle();
    expect(adapter.requests, hasLength(2));
    adapter.answer(0, 'first');
    await settle();
    expect(loc.autoCity.value!.id, 'first');
    adapter.answer(1, 'first');
    await settle();
    expect(loc.autoCity.value!.id, 'first');
  });

  test('a first answer arriving after the refined one is dropped', () async {
    geo.fresh.complete(_pos(29.001));
    await settle();
    adapter.answer(1, 'refined');
    await settle();
    adapter.answer(0, 'stale');
    await settle();
    expect(loc.autoCity.value!.id, 'refined');
    expect(loc.nearbyCities.single.id, 'refined');
  });
}
