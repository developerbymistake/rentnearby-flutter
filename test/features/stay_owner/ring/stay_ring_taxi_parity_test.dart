import 'dart:convert';
import 'dart:io';

import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/services/taxi_ring_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

// FIX-1 (2026-12-02): the stay ring alerts exactly like the taxi ring; only channel, tag, actions and route differ.
Map<String, dynamic> _data(String path) =>
    Map<String, dynamic>.from((jsonDecode(File(path).readAsStringSync()) as Map)['data'] as Map);

String _read(String path) => File(path).readAsStringSync().replaceAll(String.fromCharCode(13), '');

final _now = DateTime.utc(2026, 12, 10, 9, 41, 9);

void main() {
  final stay = TaxiRingPush.tryParse(_data('test/features/stay_owner/ring/samples/push_stay_ring.json'))!.receivedAt(_now);
  final taxi = TaxiRingPush.tryParse(_data('test/features/taxi_request/samples/push_ring.json'))!.receivedAt(_now);

  test('stay ring notification alerts like the taxi ring', () {
    final s = TaxiRingNotification.android(stay, _now);
    final t = TaxiRingNotification.android(taxi, _now);
    expect(s.importance, Importance.max);
    expect(s.importance, t.importance);
    expect(s.priority, t.priority);
    expect(s.category, AndroidNotificationCategory.call);
    expect(s.category, t.category);
    expect(s.ongoing, t.ongoing);
    expect(s.autoCancel, t.autoCancel);
    expect(s.fullScreenIntent, isTrue);
    expect(s.fullScreenIntent, t.fullScreenIntent);
    expect(s.visibility, t.visibility);
    expect(s.additionalFlags, t.additionalFlags);
    expect(s.additionalFlags, contains(TaxiRingNotification.flagInsistent));
    expect((s.sound as UriAndroidNotificationSound).sound, (t.sound as UriAndroidNotificationSound).sound);
    expect(s.audioAttributesUsage, t.audioAttributesUsage);
    expect(s.enableVibration, t.enableVibration);
    expect(s.timeoutAfter, t.timeoutAfter);
  });

  test('stay ring channel is a ringtone channel like the taxi channel', () {
    const s = TaxiRingNotification.stayRingChannel;
    const t = TaxiRingNotification.ringChannel;
    expect(s.id, isNot(t.id));
    expect(s.importance, t.importance);
    expect((s.sound as UriAndroidNotificationSound).sound, (t.sound as UriAndroidNotificationSound).sound);
    expect(s.audioAttributesUsage, t.audioAttributesUsage);
    expect(s.enableVibration, t.enableVibration);
  });

  test('a real stay ring routes to the stay ring page, a test ring opens nothing', () {
    final route = jsonDecode(TaxiRingNotification.payload(stay)!) as Map<String, dynamic>;
    expect(route['action_route'], TaxiRingPush.stayRingRoute);
    expect(route['action_route'], AppRoutes.stayEnquiryRing);
    expect(route['notification_type'], TaxiRingNotification.stayRingType);
    expect(TaxiRingNotification.isRingPayload(route), isTrue);
    expect(TaxiRingNotification.isStayRingPayload(route), isTrue);
    expect(jsonDecode(route['action_args_json'] as String)['enquiryId'], stay.offerId);
    final testRing = TaxiRingPush.tryParse(_data('test/features/stay_owner/ring/samples/push_stay_ring_test.json'))!;
    expect(TaxiRingNotification.payload(testRing), isNull);
    expect(TaxiRingNotification.android(testRing, _now).fullScreenIntent, isFalse);
  });

  test('two enquiries ring with their own tags and one end stops only its ring', () {
    final other = TaxiRingPush.tryParse({..._data('test/features/stay_owner/ring/samples/push_stay_ring.json'), 'enquiryId': '5e0c7a11-0001-4a00-8000-0000000000e2'})!;
    expect(other.tag, isNot(stay.tag));
    final end = TaxiRingPush.tryParse(_data('test/features/stay_owner/ring/samples/push_stay_ring_end.json'))!;
    expect(end.kind, TaxiRingKind.end);
    expect(end.tag, stay.tag);
  });

  test('the killed-app handler treats a stay ring like a taxi ring', () {
    final src = _read('lib/services/notification_service.dart');
    final start = src.indexOf('Future<void> _firebaseMessagingBackgroundHandler(');
    final handler = src.substring(start, src.indexOf('\n}\n', start));
    expect(handler, contains('TaxiRingPush.tryParse(message.data)'));
    expect(handler, contains('createNotificationChannel(TaxiRingNotification.ringChannelFor(ring.role))'));
    expect(handler, contains('PushDraw.background(message.data'));
    expect(handler, contains('rings: () => TaxiRingService.withPlugin(plugin)'));
    // The ring branch comes before the nudge in the shared background draw.
    final draw = _read('lib/services/push_draw.dart');
    expect(draw, contains('await rings().handle(data)'));
    expect(draw.indexOf('TaxiRingPush.tryParse'), lessThan(draw.indexOf('EnquiryNudgePush.tryParse')));
  });

  test('the native lock screen launch accepts both ring payloads and nothing else', () {
    final kt = _read('android/app/src/main/kotlin/com/rentnearby/rentnearby/MainActivity.kt');
    expect(kt, contains('STAY_RING_TYPE = "${TaxiRingNotification.stayRingType}"'));
    expect(kt, contains('STAY_RING_ROUTE = "${TaxiRingPush.stayRingRoute}"'));
    expect(kt, contains('RING_TYPE = "${TaxiRingNotification.ringType}"'));
    expect(kt, contains('RING_TAG = "${TaxiRingNotification.tagKey}"'));
    expect(kt, contains('FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY'));
    final manifest = _read('android/app/src/main/AndroidManifest.xml');
    expect(manifest, contains('android.permission.USE_FULL_SCREEN_INTENT'));
  });
}
