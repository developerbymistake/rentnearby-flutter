import 'dart:io';

import 'package:bakhli/features/social/shared/social_live.dart';
import 'package:bakhli/services/banner_hub_service.dart';
import 'package:bakhli/services/chat_hub_service.dart';
import 'package:bakhli/services/hub_link.dart';
import 'package:bakhli/services/notification_hub_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(Get.reset);

  test('the three hub services are facades over ONE link (one socket, R-M2)', () {
    final link = HubLink(factory: () => throw StateError('no socket in a unit test'), canConnect: () => false);
    Get.put(ChatHubService(link: link));
    Get.put(BannerHubService(link: link));
    Get.put(NotificationHubService(link: link));
    final events = link.debugEvents.toSet();
    expect(events, containsAll(ChatHubService.events));
    expect(events, containsAll(['BannerActivated', 'BannerDeactivated']));
    expect(events, containsAll(['NotificationReceived', 'TaxiRequestChanged', SocialLive.hubEvent, SocialLive.planEvent]));
    expect(events.contains('BuddiesChanged'), isFalse, reason: 'BuddiesChanged is deleted (RR-9)');
  });

  test('closing a facade removes only its own handlers', () {
    final link = HubLink(factory: () => throw StateError('x'), canConnect: () => false);
    Get.put(ChatHubService(link: link));
    Get.put(BannerHubService(link: link));
    Get.delete<ChatHubService>(force: true);
    expect(link.debugEvents.toSet().intersection(ChatHubService.events.toSet()), isEmpty);
    expect(link.debugEvents, contains('BannerActivated'));
  });

  test('off removes only the given handler; another facade on the same event keeps its own', () {
    final link = HubLink(factory: () => throw StateError('x'), canConnect: () => false);
    var a = 0;
    var b = 0;
    void ha(List<Object?>? _) => a++;
    void hb(List<Object?>? _) => b++;
    link.on('Shared', ha);
    link.on('Shared', hb);
    link.off('Shared', ha);
    expect(link.debugEvents, contains('Shared'));
    link.off('Shared', hb);
    expect(link.debugEvents, isNot(contains('Shared')));
    expect(a + b, 0);
  });

  test('a signed-out session never builds a connection', () async {
    var built = 0;
    final link = HubLink(factory: () => throw StateError('built ${++built}'), canConnect: () => false);
    await link.connect();
    expect(built, 0);
    expect(link.currentConnection, isNull);
  });

  test('only hub_link.dart builds a HubConnection, on /hubs/chat, WebSockets with skipNegotiation', () {
    final dir = Directory('lib');
    final builders = dir
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart') && f.readAsStringSync().contains('HubConnectionBuilder()'))
        .map((f) => f.uri.pathSegments.last)
        .toList();
    expect(builders, ['hub_link.dart']);
    final src = File('lib/services/hub_link.dart').readAsStringSync();
    expect(src, contains("'/hubs/chat'"));
    expect(src, contains('skipNegotiation: true'));
    expect(src, contains('HttpTransportType.WebSockets'));
    for (final f in ['banner_hub_service.dart', 'chat_hub_service.dart', 'notification_hub_service.dart']) {
      final s = File('lib/services/$f').readAsStringSync();
      expect(s.contains('/hubs/'), isFalse, reason: '$f opens no socket of its own');
    }
  });
}
