import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bakhli/services/taxi_ring_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

const _samples = 'test/features/taxi_request/samples';

Map<String, dynamic> _sample(String name) =>
    jsonDecode(File('$_samples/$name').readAsStringSync()) as Map<String, dynamic>;

Map<String, dynamic> _ringData() => Map<String, dynamic>.from(_sample('push_ring.json')['data'] as Map);

final _receivedAt = DateTime.utc(2026, 12, 10, 9, 41, 9);

const _sampleDevice = TaxiRingDeviceState(
  notificationsOn: true,
  ringChannelOn: true,
  manufacturer: 'Xiaomi',
  androidSdk: 34,
  appBuild: 69,
);

class _Shown {
  _Shown(this.id, this.title, this.body, this.details, this.payload);
  final int id;
  final String title;
  final String body;
  final NotificationDetails details;
  final String? payload;
}

class _Notifier implements TaxiRingNotifier {
  _Notifier(this.events);
  final List<String> events;
  final shown = <_Shown>[];
  final cancelled = <(int, String)>[];

  @override
  Future<void> show(int id, String title, String body, NotificationDetails details, String? payload) async {
    events.add('show');
    shown.add(_Shown(id, title, body, details, payload));
  }

  @override
  Future<void> cancel(int id, String tag) async {
    events.add('cancel');
    cancelled.add((id, tag));
  }
}

class _Harness {
  _Harness({DateTime? now, TaxiAckSender? sendAck}) {
    notifier = _Notifier(events);
    service = TaxiRingService(
      notifier: notifier,
      sendAck: sendAck ??
          (offerId, body) async {
            events.add('ack');
            acks.add((offerId, body));
          },
      probe: () async => _sampleDevice,
      clock: () => now ?? _receivedAt,
    );
  }

  final events = <String>[];
  final acks = <(String, Map<String, dynamic>)>[];
  late final _Notifier notifier;
  late final TaxiRingService service;
}

class _MemoryStore implements TaxiRingDeviceStore {
  final values = <String, Object?>{};
  @override
  String? readString(String key) => values[key] as String?;
  @override
  int? readInt(String key) => values[key] as int?;
  @override
  Future<void> write(String key, Object? value) async => values[key] = value;
}

class _FailingAdapter implements HttpClientAdapter {
  int calls = 0;
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) {
    calls++;
    throw DioException.connectionTimeout(timeout: TaxiRingAckClient.timeout, requestOptions: options);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  setUp(() {
    TaxiRingService.resetTestRingMarker();
    TaxiRingEndedLog.store = _MemoryStore();
  });
  tearDown(() => TaxiRingEndedLog.store = const GetStorageTaxiRingDeviceStore());

  group('ring after its end', () {
    Map<String, dynamic> endData() => Map<String, dynamic>.from(_sample('push_ring_end.json')['data'] as Map);

    test('late_ring_after_end_is_not_shown_and_acks_shown_false', () async {
      final h = _Harness();
      expect(endData()['offerId'], _ringData()['offerId']);
      await h.service.handle(endData());
      final result = await h.service.handle(_ringData());
      await result.ack;
      expect(result.outcome, TaxiRingOutcome.alreadyEnded);
      expect(h.notifier.shown, isEmpty);
      expect(h.acks.single.$1, _ringData()['offerId']);
      expect(h.acks.single.$2['shown'], isFalse);
      expect(h.acks.single.$2['late'], isTrue);
    });

    test('received_at_keeps_the_driver_user_id', () {
      final push = TaxiRingPush.tryParse({..._ringData(), 'driverUserId': 'U-1'})!;
      expect(push.driverUserId, 'U-1');
      expect(push.receivedAt(_receivedAt).driverUserId, 'U-1');
      expect(TaxiRingPush.tryParse({..._ringData(), 'driverUserId': ''})!.driverUserId, isNull);
      expect(TaxiRingPush.tryParse(_ringData()..remove('driverUserId'))!.driverUserId, isNull);
    });

    test('end_recorded_by_another_service_instance_blocks_the_ring', () async {
      await TaxiRingEndedLog.record('a1b2c3d4-0001-4a00-8000-000000000001', _receivedAt);
      final h = _Harness();
      final result = await h.service.handle(_ringData());
      expect(result.outcome, TaxiRingOutcome.alreadyEnded);
      expect(h.notifier.shown, isEmpty);
    });

    test('end_of_another_offer_does_not_block_the_ring', () async {
      final h = _Harness();
      await h.service.handle({...endData(), 'offerId': 'other-offer'});
      final result = await h.service.handle(_ringData());
      await result.ack;
      expect(result.outcome, TaxiRingOutcome.shown);
      expect(h.notifier.shown, hasLength(1));
      expect(h.acks, hasLength(1));
    });

    test('record_is_kept_for_an_hour_and_capped', () async {
      await TaxiRingEndedLog.record('o1', _receivedAt);
      expect(TaxiRingEndedLog.contains('o1', _receivedAt.add(const Duration(minutes: 59))), isTrue);
      expect(TaxiRingEndedLog.contains('o1', _receivedAt.add(TaxiRingEndedLog.keepFor)), isFalse);
      for (var i = 0; i < TaxiRingEndedLog.maxEntries + 10; i++) {
        await TaxiRingEndedLog.record('n$i', _receivedAt.add(Duration(seconds: i)));
      }
      final at = _receivedAt.add(const Duration(minutes: 2));
      expect(TaxiRingEndedLog.contains('n${TaxiRingEndedLog.maxEntries + 9}', at), isTrue);
      expect(TaxiRingEndedLog.contains('n10', at), isTrue);
      expect(TaxiRingEndedLog.contains('n9', at), isFalse);
      expect(TaxiRingEndedLog.contains('o1', at), isFalse);
    });

    test('unreadable_store_does_not_block_rings', () async {
      final store = _MemoryStore()..values['taxi_ring_ended_offers'] = 'not json';
      TaxiRingEndedLog.store = store;
      final h = _Harness();
      final result = await h.service.handle(_ringData());
      expect(result.outcome, TaxiRingOutcome.shown);
    });

    test('background_end_is_recorded_before_returning', () {
      final source = File('lib/services/notification_service.dart').readAsStringSync();
      // Storage is ready before the shared draw, which records the end (handle) before it draws it.
      expect(source.indexOf('await GetStorage.init();'), greaterThan(-1));
      expect(source.indexOf('await GetStorage.init();'), lessThan(source.indexOf('await PushDraw.background(')));
      final draw = File('lib/services/push_draw.dart').readAsStringSync();
      final handle = draw.indexOf('await rings().handle(data)');
      expect(handle, greaterThan(-1));
      expect(handle, lessThan(draw.indexOf('await generic(notifier, data);')));
      final service = File('lib/services/taxi_ring_service.dart').readAsStringSync();
      expect(service, contains('await TaxiRingEndedLog.record(push.offerId, now);'));
      expect(source, contains('case TaxiRingOutcome.alreadyEnded:'));
    });
  });

  test('ring_sample_parses', () {
    final push = TaxiRingPush.tryParse(_ringData())!;
    expect(push.kind, TaxiRingKind.ring);
    expect(push.offerId, 'a1b2c3d4-0001-4a00-8000-000000000001');
    expect(push.requestId, '3f9a6c2d-1b7e-4f0a-8c55-2e7d9b4a6101');
    expect(push.expiresAt, DateTime.utc(2026, 12, 10, 9, 46, 7));
    expect(push.ackToken, 'Qk9fY2xhdWRlX3NhbXBsZQ');
    expect(push.title, 'New taxi request');
    expect(push.lines, [
      '4 days · 3 nights · 18 to 21 Dec',
      'Kathgodam to Nainital',
      '4 seater · 2 travellers',
    ]);
    expect(push.tag, 'taxi_ring_a1b2c3d4-0001-4a00-8000-000000000001');
  });

  test('details_are_max_importance_insistent_and_full_screen', () {
    final push = TaxiRingPush.tryParse(_ringData())!;
    final a = TaxiRingNotification.android(push, _receivedAt);
    expect(TaxiRingNotification.id, 0);
    expect(a.channelId, 'taxi_requests_ring_v1');
    expect(a.importance, Importance.max);
    expect(a.priority, Priority.max);
    expect(a.category, AndroidNotificationCategory.call);
    expect(a.ongoing, isTrue);
    expect(a.autoCancel, isFalse);
    expect(a.fullScreenIntent, isTrue);
    expect(a.additionalFlags, contains(TaxiRingNotification.flagInsistent));
    expect(TaxiRingNotification.flagInsistent, 4);
    expect(a.visibility, NotificationVisibility.public);
    expect(a.audioAttributesUsage, AudioAttributesUsage.notificationRingtone);
    expect((a.sound as UriAndroidNotificationSound).sound, TaxiRingNotification.ringtoneUri);
    expect(a.tag, push.tag);
    expect(a.actions!.map((x) => x.title), ['Decline', 'Accept']);
    expect(a.actions!.every((x) => x.showsUserInterface), isTrue);

    final channel = TaxiRingNotification.ringChannel;
    expect(channel.id, 'taxi_requests_ring_v1');
    expect(channel.importance, Importance.max);
    expect(channel.audioAttributesUsage, AudioAttributesUsage.notificationRingtone);
    expect(TaxiRingNotification.updatesChannel.id, 'taxi_request_updates_v1');
    expect(TaxiRingNotification.updatesChannel.importance, Importance.defaultImportance);

    final payload = jsonDecode(TaxiRingNotification.payload(push)!) as Map<String, dynamic>;
    expect(payload['action_route'], '/taxi-request-ring');
    expect(jsonDecode(payload['action_args_json'] as String), {'offerId': push.offerId, 'expiresAt': push.expiresAt!.toIso8601String()});
    final accepted = TaxiRingNotification.withAction(payload, TaxiRingNotification.acceptAction);
    expect(jsonDecode(accepted['action_args_json'] as String), {'offerId': push.offerId, 'action': 'accept', 'expiresAt': push.expiresAt!.toIso8601String()});
    expect(TaxiRingNotification.withAction(payload, null), payload);

    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, contains('android.permission.USE_FULL_SCREEN_INTENT'));
    expect(manifest.contains('showWhenLocked'), isFalse);
    expect(manifest.contains('turnScreenOn'), isFalse);
    expect(manifest, contains('android.permission.VIBRATE'));
    expect(manifest, contains('android.permission.WAKE_LOCK'));
  });

  test('ring_text_matches_frame_42: two body lines, taxi art as large icon', () async {
    final push = TaxiRingPush.tryParse(_ringData())!;
    expect(TaxiRingNotification.bodyLines(push), [
      '4 days · 3 nights · 18 to 21 Dec',
      'Kathgodam to Nainital · 4 seater',
    ]);
    final style = TaxiRingNotification.android(push, _receivedAt).styleInformation! as BigTextStyleInformation;
    expect(style.bigText, '4 days · 3 nights · 18 to 21 Dec\nKathgodam to Nainital · 4 seater');
    expect(TaxiRingNotification.body(push), '4 days · 3 nights · 18 to 21 Dec');

    final noLine3 = TaxiRingPush.tryParse({..._ringData()}..remove('line3'))!;
    expect(TaxiRingNotification.bodyLines(noLine3), ['4 days · 3 nights · 18 to 21 Dec', 'Kathgodam to Nainital']);
    final noLine2 = TaxiRingPush.tryParse({..._ringData()}..remove('line2'))!;
    expect(TaxiRingNotification.bodyLines(noLine2), ['4 days · 3 nights · 18 to 21 Dec', '4 seater']);

    final art = Uint8List.fromList(const [1, 2, 3]);
    final events = <String>[];
    final notifier = _Notifier(events);
    final service = TaxiRingService(
      notifier: notifier,
      sendAck: (_, _) async {},
      probe: () async => _sampleDevice,
      clock: () => _receivedAt,
      art: () async => art,
    );
    await service.handle(_ringData());
    final icon = notifier.shown.single.details.android!.largeIcon! as ByteArrayAndroidBitmap;
    expect(icon.data, art);
    expect(TaxiRingArt.asset, 'assets/images/design/hub/yellow_taxi.png');
    expect(File(TaxiRingArt.asset).existsSync(), isTrue);

    final failing = TaxiRingService(
      notifier: _Notifier(<String>[]),
      sendAck: (_, _) async {},
      probe: () async => _sampleDevice,
      clock: () => _receivedAt,
      art: () async => throw StateError('no asset'),
    );
    expect((await failing.handle(_ringData())).outcome, TaxiRingOutcome.shown);
  });

  test('timeout_equals_time_left', () {
    final push = TaxiRingPush.tryParse(_ringData())!;
    expect(TaxiRingNotification.android(push, _receivedAt).timeoutAfter, 298000);
    final later = DateTime.utc(2026, 12, 10, 9, 46, 6);
    expect(TaxiRingNotification.android(push, later).timeoutAfter, 1000);
  });

  test('expired_ring_shows_nothing_and_acks_late', () async {
    final h = _Harness(now: DateTime.utc(2026, 12, 10, 9, 46, 8));
    final result = await h.service.handle(_ringData()..remove('sentAt'));
    await result.ack;
    expect(result.outcome, TaxiRingOutcome.expired);
    expect(h.notifier.shown, isEmpty);
    expect(h.acks, hasLength(1));
    expect(h.acks.single.$1, 'a1b2c3d4-0001-4a00-8000-000000000001');
    expect(h.acks.single.$2['late'], isTrue);
    expect(h.acks.single.$2['shown'], isFalse);
  });

  group('phone clock is wrong', () {
    int? timeout(_Harness h) => (h.notifier.shown.single.details.android!).timeoutAfter;

    test('sent_at_is_parsed', () {
      expect(TaxiRingPush.tryParse(_ringData())!.sentAt, DateTime.utc(2026, 12, 10, 9, 41, 8));
      expect(TaxiRingPush.tryParse(_ringData()..remove('sentAt')), isNotNull);
    });

    test('clock_six_minutes_ahead_still_rings_for_the_full_window', () async {
      final h = _Harness(now: _receivedAt.add(const Duration(minutes: 6)));
      final result = await h.service.handle(_ringData());
      await result.ack;
      expect(result.outcome, TaxiRingOutcome.shown);
      expect(timeout(h), 299000);
      expect(h.acks.single.$2['late'], isFalse);
      expect(h.acks.single.$2['shown'], isTrue);
    });

    test('clock_ten_minutes_behind_does_not_ring_longer_than_the_window', () async {
      final h = _Harness(now: _receivedAt.subtract(const Duration(minutes: 10)));
      final result = await h.service.handle(_ringData());
      await result.ack;
      expect(result.outcome, TaxiRingOutcome.shown);
      expect(timeout(h), 299000);
      expect(h.acks.single.$2['late'], isFalse);
    });

    test('time_left_follows_the_corrected_clock_after_receipt', () {
      final device = _receivedAt.add(const Duration(minutes: 6));
      final push = TaxiRingPush.tryParse(_ringData())!.receivedAt(device);
      expect(push.timeLeft(device), const Duration(seconds: 299));
      expect(push.timeLeft(device.add(const Duration(seconds: 200))), const Duration(seconds: 99));
      expect(push.isExpired(device.add(const Duration(seconds: 299))), isTrue);
      expect(TaxiRingNotification.android(push, device.add(const Duration(seconds: 290))).timeoutAfter, 9000);
    });

    test('ring_sent_after_its_expiry_is_late_whatever_the_clock', () async {
      final h = _Harness(now: _receivedAt.subtract(const Duration(hours: 1)));
      final result = await h.service.handle({..._ringData(), 'sentAt': '2026-12-10T09:46:07Z'});
      await result.ack;
      expect(result.outcome, TaxiRingOutcome.expired);
      expect(h.notifier.shown, isEmpty);
      expect(h.acks.single.$2['late'], isTrue);
    });

    test('retried_ring_with_fresh_sent_at_rings_only_for_the_time_left', () async {
      final h = _Harness(now: DateTime.utc(2026, 12, 10, 9, 45, 58));
      final result = await h.service.handle({..._ringData(), 'sentAt': '2026-12-10T09:45:57Z'});
      await result.ack;
      expect(result.outcome, TaxiRingOutcome.shown);
      expect(timeout(h), 10000);
      expect(h.acks.single.$2['late'], isFalse);
      final push = TaxiRingPush.tryParse({..._ringData(), 'sentAt': '2026-12-10T09:45:57Z'})!
          .receivedAt(DateTime.utc(2026, 12, 10, 9, 45, 58));
      expect(push.isExpired(DateTime.utc(2026, 12, 10, 9, 46, 8)), isTrue);
    });

    test('without_sent_at_a_slow_clock_is_capped_at_the_ring_limit', () async {
      final h = _Harness(now: _receivedAt.subtract(const Duration(minutes: 10)));
      final result = await h.service.handle(_ringData()..remove('sentAt'));
      expect(result.outcome, TaxiRingOutcome.shown);
      expect(timeout(h), TaxiRingPush.maxRing.inMilliseconds);
    });

    test('test_ring_uses_the_corrected_clock', () async {
      final h = _Harness(now: _receivedAt.add(const Duration(minutes: 6)));
      final result = await h.service.handle({
        ..._ringData(),
        'kind': 'taxi_ring_test',
        'offerId': '',
        'ackToken': '',
        'sentAt': '2026-12-10T09:41:09Z',
        'expiresAt': '2026-12-10T09:41:39Z',
      });
      expect(result.outcome, TaxiRingOutcome.testShown);
      expect(timeout(h), 30000);
    });
  });

  test('ack_does_not_block_the_notification', () async {
    final never = Completer<void>();
    final h = _Harness(sendAck: (_, _) => never.future);
    final result = await h.service.handle(_ringData());
    expect(result.outcome, TaxiRingOutcome.shown);
    expect(h.notifier.shown, hasLength(1));
    expect(h.events.first, 'show');
    var ackDone = false;
    unawaited(result.ack.then((_) => ackDone = true));
    await Future<void>.delayed(Duration.zero);
    expect(ackDone, isFalse);
    never.complete();
    await result.ack;
    expect(ackDone, isTrue);
  });

  test('ack_failure_is_swallowed', () async {
    final h = _Harness(sendAck: (_, _) async => throw StateError('offline'));
    final result = await h.service.handle(_ringData());
    await expectLater(result.ack, completes);
    expect(h.notifier.shown, hasLength(1));

    final adapter = _FailingAdapter();
    final dio = Dio()..httpClientAdapter = adapter;
    await expectLater(TaxiRingAckClient.send('a1', const {}, dio: dio), completes);
    expect(adapter.calls, 2);
  });

  test('ack_body_equals_the_contract_sample', () async {
    final h = _Harness();
    final result = await h.service.handle(_ringData());
    await result.ack;
    expect(h.acks.single.$2, _sample('ack_request.json'));
    expect(TaxiRingAckClient.path('a1b2c3d4-0001-4a00-8000-000000000001'),
        '/taxi-requests/offers/a1b2c3d4-0001-4a00-8000-000000000001/ack');
  });

  test('second_ring_for_the_same_offer_replaces', () async {
    final h = _Harness();
    await h.service.handle(_ringData());
    await h.service.handle({..._ringData(), 'attempt': '1'});
    expect(h.notifier.shown, hasLength(2));
    final tags = h.notifier.shown.map((s) => (s.details.android!.tag, s.id)).toSet();
    expect(tags, {('taxi_ring_a1b2c3d4-0001-4a00-8000-000000000001', 0)});
  });

  test('ring_end_cancels_by_tag', () async {
    final sample = _sample('push_ring_end.json');
    final h = _Harness();
    final result = await h.service.handle(Map<String, dynamic>.from(sample['data'] as Map));
    expect(result.outcome, TaxiRingOutcome.ended);
    expect(h.notifier.cancelled, [(0, (sample['android'] as Map)['tag'])]);
    expect(h.notifier.shown, isEmpty);
    expect(h.acks, isEmpty);
  });

  test('test_ring_shown_sets_the_marker', () async {
    final h = _Harness();
    final waiter = TaxiRingService.testRingShown;
    final result = await h.service.handle({
      ..._ringData(),
      'kind': 'taxi_ring_test',
      'offerId': '',
      'ackToken': '',
      'expiresAt': '2026-12-10T09:41:39Z',
    });
    await result.ack;
    expect(result.outcome, TaxiRingOutcome.testShown);
    expect(h.notifier.shown.single.details.android!.channelId, 'taxi_requests_ring_v1');
    expect(TaxiRingService.lastTestRingShownAt, _receivedAt);
    expect(await waiter.timeout(const Duration(seconds: 1)), _receivedAt);
    expect(h.acks, isEmpty);
    expect(h.notifier.shown.single.payload, isNull);
  });

  group('device identity', () {
    late _MemoryStore store;
    setUp(() {
      store = _MemoryStore();
      TaxiRingDevice.store = store;
    });
    tearDown(() {
      TaxiRingDevice.store = const GetStorageTaxiRingDeviceStore();
      TaxiRingDevice.source = TaxiRingDevice.channelIdentity;
    });

    test('read_returns_what_remember_stored', () async {
      TaxiRingDevice.source = () async => throw StateError('no channel in background');
      await TaxiRingDevice.remember(manufacturer: 'Xiaomi', androidSdk: 34);
      final id = await TaxiRingDevice.identity();
      expect(id.manufacturer, 'Xiaomi');
      expect(id.androidSdk, 34);
    });

    test('refresh_reads_the_system_settings_channel_and_caches_it', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final calls = <String>[];
      messenger.setMockMethodCallHandler(TaxiRingDevice.channel, (call) async {
        calls.add(call.method);
        return {'manufacturer': 'Xiaomi', 'androidSdk': 34};
      });
      addTearDown(() => messenger.setMockMethodCallHandler(TaxiRingDevice.channel, null));
      expect(TaxiRingDevice.channel.name, 'bakhli/system_settings');
      expect(await TaxiRingDevice.refresh(), isTrue);
      expect(calls, ['deviceInfo']);
      expect(TaxiRingDevice.stored(), (manufacturer: 'Xiaomi', androidSdk: 34));
    });

    test('empty_cache_falls_back_to_the_live_source', () async {
      TaxiRingDevice.source = () async => (manufacturer: 'Samsung', androidSdk: 33);
      expect(await TaxiRingDevice.identity(), (manufacturer: 'Samsung', androidSdk: 33));
      expect(TaxiRingDevice.stored(), (manufacturer: 'Samsung', androidSdk: 33));
    });

    test('no_source_and_no_cache_reports_unknown', () async {
      TaxiRingDevice.source = () async => throw MissingPluginException();
      expect(await TaxiRingDevice.refresh(), isFalse);
      expect(await TaxiRingDevice.identity(), (manufacturer: null, androidSdk: 0));
    });
  });

  test('ring_end_in_foreground_uses_the_updates_channel_with_the_ring_tag', () {
    final sample = _sample('push_ring_end.json');
    final push = TaxiRingPush.tryParse(Map<String, dynamic>.from(sample['data'] as Map))!;
    final a = TaxiRingNotification.endDetails(push).android!;
    expect(a.channelId, 'taxi_request_updates_v1');
    expect(a.tag, (sample['android'] as Map)['tag']);
    // The foreground path draws through the shared PushDraw, which uses those details for a ring end.
    final source = File('lib/services/notification_service.dart').readAsStringSync();
    expect(source, contains('await PushDraw.generic(_notifier, data);'));
    final draw = File('lib/services/push_draw.dart').readAsStringSync();
    expect(draw, contains('TaxiRingNotification.endDetails(ring)'));
  });

  test('background_ack_is_capped', () async {
    final never = Completer<void>();
    final sw = Stopwatch()..start();
    await TaxiRingAckClient.within(never.future, limit: const Duration(milliseconds: 50));
    expect(sw.elapsed, lessThan(const Duration(seconds: 2)));
    expect(TaxiRingAckClient.overallTimeout, const Duration(seconds: 9));
    // The background handler hands the ring to the shared draw, which waits for the capped ack.
    final source = File('lib/services/notification_service.dart').readAsStringSync();
    expect(source, contains('await PushDraw.background('));
    final draw = File('lib/services/push_draw.dart').readAsStringSync();
    expect(draw, contains('await TaxiRingAckClient.within(result.ack);'));
  });

  test('chat_pushes_are_untouched', () async {
    final chat = <String, dynamic>{'conversation_id': 'c1', 'title': 'Asha', 'body': 'Hi'};
    expect(TaxiRingPush.tryParse(chat), isNull);
    expect(TaxiRingPush.isUnreadableRing(chat), isFalse);
    final h = _Harness();
    final result = await h.service.handle(chat);
    expect(result.outcome, TaxiRingOutcome.ignored);
    expect(h.events, isEmpty);

    // Ring first, chat only with a conversation id, in the background draw and in the foreground path.
    final draw = File('lib/services/push_draw.dart').readAsStringSync();
    final conversation = draw.indexOf('final conversationId = conversationOf(data);');
    expect(draw.indexOf('TaxiRingPush.tryParse(data)'), greaterThan(-1));
    expect(draw.indexOf('TaxiRingPush.tryParse(data)'), lessThan(conversation));
    expect(draw.indexOf('if (conversationId != null) {'), greaterThan(conversation));
    final source = File('lib/services/notification_service.dart').readAsStringSync();
    final ring = source.indexOf('await _handleForegroundRing(data)');
    expect(ring, greaterThan(-1));
    expect(ring, lessThan(source.indexOf('final conversationId = PushDraw.conversationOf(data);')));
  });

  test('unknown_kind_is_ignored', () async {
    final h = _Harness();
    for (final data in [
      {..._ringData(), 'kind': 'taxi_ring_video'},
      {..._ringData(), 'v': '2'},
      {..._ringData(), 'expiresAt': 'soon'},
    ]) {
      final result = await h.service.handle(data);
      await result.ack;
      expect(result.outcome, TaxiRingOutcome.ignored);
    }
    expect(TaxiRingPush.isUnreadableRing({..._ringData(), 'v': '2'}), isTrue);
    expect(h.events, isEmpty);
  });

  test('test_ring_has_no_full_screen_launch_and_no_payload', () {
    final push = TaxiRingPush.tryParse({..._ringData(), 'kind': TaxiRingPush.testKind})!;
    expect(push.kind, TaxiRingKind.test);
    expect(TaxiRingNotification.android(push, _receivedAt).fullScreenIntent, isFalse);
    expect(TaxiRingNotification.payload(push), isNull);
  });

  test('only_action_taps_stop_the_ring', () {
    expect(TaxiRingNotification.stopsOnTap(TaxiRingNotification.acceptAction), isTrue);
    expect(TaxiRingNotification.stopsOnTap(TaxiRingNotification.declineAction), isTrue);
    expect(TaxiRingNotification.stopsOnTap(null), isFalse);
    expect(TaxiRingNotification.stopsOnTap('other'), isFalse);
    final src = File('lib/services/notification_service.dart').readAsStringSync().replaceAll(String.fromCharCode(13), '');
    final start = src.indexOf('Map<String, dynamic> _ringTapData(');
    final body = src.substring(start, src.indexOf('\n  }\n', start));
    expect(body, contains('TaxiRingNotification.stopsOnTap(actionId)'));
  });

  test('lock_flags_only_for_a_ring_launch', () {
    final kt = File('android/app/src/main/kotlin/com/rentnearby/rentnearby/MainActivity.kt').readAsStringSync().replaceAll(String.fromCharCode(13), '');
    for (final s in ['SELECT_NOTIFICATION', 'FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY', 'JSONObject', 'requestDismissKeyguard', 'ringAlertHold', 'ringAlertEnd', 'launch_background', 'override fun onNewIntent']) {
      expect(kt, contains(s), reason: s);
    }
    expect(kt, contains('== RING_TYPE'));
    expect(kt, contains('"taxi_request_ring"'));
    expect(kt.contains('.contains(RING_TYPE)'), isFalse);
    expect(kt.contains('contains("taxi_request_ring")'), isFalse);
    final fnStart = kt.indexOf('private fun setRingAlert(');
    expect(fnStart, greaterThan(0));
    final fnEnd = kt.indexOf('\n    }\n', fnStart);
    final outside = kt.substring(0, fnStart) + kt.substring(fnEnd);
    expect(outside.contains('setShowWhenLocked('), isFalse);
    expect(outside.contains('setTurnScreenOn('), isFalse);
    final nStart = kt.indexOf('override fun onNewIntent');
    final onNew = kt.substring(nStart, kt.indexOf('\n    }\n', nStart));
    expect(onNew, contains('setRingAlert(false)'));
    expect(onNew.indexOf('armRingAlert(intent)'), lessThan(onNew.indexOf('super.onNewIntent(intent)')));
  });

  test('ring_tap_routing_ends_or_reclaims_the_alert', () {
    final src = File('lib/services/notification_service.dart').readAsStringSync().replaceAll(String.fromCharCode(13), '');
    String body(String head) {
      final start = src.indexOf(head);
      expect(start, greaterThan(0), reason: head);
      return src.substring(start, src.indexOf('\n  }\n', start));
    }

    final open = body('void _openRingTap(');
    final noDriver = open.substring(open.indexOf('if (!StorageService.isLoggedIn'), open.indexOf('return;'));
    expect(noDriver, contains('ringAlertEnd(tag)'));
    // The stay enquiry ring shares this path: the id is the taxi offerId unless the payload is a stay ring.
    expect(open, contains("args?[stay ? 'enquiryId' : 'offerId']"));
    expect(open.indexOf('_declineStayRing('), lessThan(open.indexOf('if (!StorageService.isLoggedIn')));
    expect(open.substring(0, open.indexOf('_declineStayRing(')), contains('if (stay && actionId == TaxiRingNotification.declineAction)'));
    final guardAt = open.indexOf('_ringScreenOpenFor(id, stay: stay)');
    expect(guardAt, greaterThan(0));
    final guard = open.substring(guardAt);
    expect(guard, contains('TaxiRingSession.relaunched.value = TaxiRingRelaunch(id)'));
    expect(guard.indexOf('TaxiRingSession.relaunched.value = TaxiRingRelaunch(id)'), lessThan(guard.indexOf('return')));
    expect(guard.indexOf('return'), lessThan(guard.indexOf('_dispatchNotificationRoute')));
    final screenOpen = body('bool _ringScreenOpenFor(');
    expect(screenOpen, contains("return Get.currentRoute == AppRoutes.taxiRequestRing && args['offerId']?.toString() == id;"));

    final tap = body('void _onLocalNotificationTap(');
    expect(tap.indexOf('_openRingTap(decoded'), greaterThan(0));
    expect(tap.indexOf('_openRingTap(decoded'), lessThan(tap.indexOf('if (!StorageService.isLoggedIn) return;')));

    final cold = src.substring(src.indexOf('getNotificationAppLaunchDetails()'));
    expect(cold.indexOf('_openRingTap(launchRing, actionId)'), lessThan(cold.indexOf('_ringTapData(decoded, actionId)')));
  });

  // V-TS-3: no permission prompt; the system page opens only from the readiness row through MainActivity.
  test('no_full_screen_permission_prompt_anywhere', () {
    var fullScreen = 0;
    final settingsPage = <String>[];
    for (final dir in ['lib', 'android/app/src']) {
      for (final f in Directory(dir).listSync(recursive: true).whereType<File>()) {
        if (!(f.path.endsWith('.dart') || f.path.endsWith('.kt') || f.path.endsWith('.xml') || f.path.endsWith('.java'))) continue;
        final src = f.readAsStringSync();
        expect(src.contains('requestFullScreenIntentPermission'), isFalse, reason: f.path);
        for (var i = 0; i < 'MANAGE_APP_USE_FULL_SCREEN_INTENT'.allMatches(src).length; i++) {
          settingsPage.add(f.uri.pathSegments.last);
        }
        if (dir == 'lib') fullScreen += 'fullScreenIntent:'.allMatches(src).length;
      }
    }
    expect(fullScreen, 1);
    expect(settingsPage, ['MainActivity.kt']);
  });
}
