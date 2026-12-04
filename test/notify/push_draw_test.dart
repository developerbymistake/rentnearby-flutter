import 'dart:convert';

import 'package:bakhli/services/enquiry_nudge_push.dart';
import 'package:bakhli/services/push_draw.dart';
import 'package:bakhli/services/taxi_ring_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

import 'notify_fakes.dart';

class _Store implements TaxiRingDeviceStore {
  final Map<String, Object?> values = {};

  @override
  String? readString(String key) => values[key] as String?;

  @override
  int? readInt(String key) => values[key] as int?;

  @override
  Future<void> write(String key, Object? value) async => values[key] = value;
}

TaxiRingService _rings(FakeNotifier n) => TaxiRingService(
      notifier: n,
      sendAck: (_, _) async {},
      probe: () async => const TaxiRingDeviceState(
          notificationsOn: true, ringChannelOn: true, manufacturer: null, androidSdk: 34, appBuild: 1),
    );

Map<String, dynamic> _generic({String key = 'k1', String body = 'Long body'}) => {
      'notification_type': 'trip_member_left',
      'uid': 'u',
      'title': 'A member left',
      'body': body,
      'tag': 'n:1',
      'key': key,
      'action_route': '/outing',
      'action_args_json': jsonEncode({'tripId': 't1'}),
    };

Future<void> _run(FakeNotifier n, Map<String, dynamic> data) => PushDraw.background(data, n, rings: () => _rings(n));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => TaxiRingEndedLog.store = _Store());
  tearDown(() => TaxiRingEndedLog.store = const GetStorageTaxiRingDeviceStore());

  test('a plain push is drawn on the general channel with its tag, big text and the data as payload', () async {
    final n = FakeNotifier();
    await _run(n, _generic());
    final s = n.shown.single;
    expect(s.id, 0);
    expect(s.title, 'A member left');
    final android = s.details.android!;
    expect(android.channelId, PushDraw.generalChannelId);
    expect(android.importance, Importance.high);
    expect(android.tag, 'n:1');
    expect(android.icon, '@mipmap/ic_launcher');
    expect(android.styleInformation, isA<BigTextStyleInformation>());
    expect(jsonDecode(s.payload!)['action_route'], '/outing');
  });

  test('the same key twice is shown once, a new key replaces', () async {
    final n = FakeNotifier();
    await _run(n, _generic());
    await _run(n, _generic());
    expect(n.shown, hasLength(1));
    await _run(n, _generic(key: 'k2'));
    expect(n.shown, hasLength(2));
  });

  test('a push without a title and a body draws nothing', () async {
    final n = FakeNotifier();
    await _run(n, {'notification_type': 'x', 'uid': 'u'});
    expect(n.shown, isEmpty);
  });

  test('a ring end cancels the ring and draws on the updates channel with the ring tag', () async {
    final n = FakeNotifier();
    await _run(n, {
      'kind': 'taxi_ring_end',
      'v': '1',
      'offerId': 'o1',
      'title': 'Request closed',
      'body': 'Another driver was picked.',
      'notification_type': 'taxi_request_ring_ended',
    });
    expect(n.cancelled, [TaxiRingNotification.tagFor('o1')]);
    final android = n.shown.single.details.android!;
    expect(android.channelId, TaxiRingNotification.updatesChannelId);
    expect(android.tag, TaxiRingNotification.tagFor('o1'));
  });

  test('a ring of an unknown version is not drawn as a plain push', () async {
    final n = FakeNotifier();
    await _run(n, {'kind': 'taxi_ring', 'v': '9', 'title': 't', 'body': 'b'});
    expect(n.shown, isEmpty);
  });

  test('a host nudge keeps its buttons and is shown once per key', () async {
    final n = FakeNotifier();
    final data = {
      'notification_type': 'trip_reminder',
      'title': 'Waiting 2 h',
      'body': 'b',
      'key': 'nudge1',
      'action_route': '/stay-enquiries',
      'action_args_json': jsonEncode({'enquiryId': 'e1', 'actions': ['reply', 'notAvailable']}),
    };
    await _run(n, data);
    await _run(n, data);
    final s = n.shown.single;
    expect(s.id, EnquiryNudgePush.idFor('e1'));
    expect(s.details.android!.channelId, EnquiryNudgePush.channelId);
    expect(s.details.android!.actions, hasLength(2));
  });
}
