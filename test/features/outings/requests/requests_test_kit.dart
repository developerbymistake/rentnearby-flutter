import 'package:bakhli/design/tokens/design_scale.dart';
import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/features/outings/data/outing_join_repository.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/requests/outing_limit_prompt.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:toastification/toastification.dart';

import '../../../support/real_phone.dart';
import '../data/fake_outing_transport.dart';

export '../data/fake_outing_transport.dart';

const String tripId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';

/// One fake HTTP seam shared by the repositories of a test (memory cache, user "user-1").
class RequestsKit {
  RequestsKit() {
    t = FakeOutingTransport();
    cache = OutingCache(box: MemoryOutingBox(), currentUser: () => 'user-1');
    reads = OutingRepository(transport: t, cache: cache);
    join = OutingJoinRepository(transport: t, reads: reads);
    OutingRepository.instance = reads;
    OutingJoinRepository.instance = join;
  }

  late final FakeOutingTransport t;
  late final OutingCache cache;
  late final OutingRepository reads;
  late final OutingJoinRepository join;

  /// Failures that reached the limit / Plus seam (APP-6 sheets L10 / L11).
  final List<Object> prompted = [];

  void catchPrompts() => OutingLimitPrompt.handler = (_, f) async => prompted.add(f);

  List<RecordedCall> callsTo(String method, String path) => [for (final c in t.calls) if (c.method == method && c.path == path) c];
}

/// Pumps [child] on a phone of [size] with the toast host, then lets the first loads finish.
Future<void> pumpRequests(WidgetTester tester, Widget child, {Size size = const Size(392, 800), double textScale = 1.0, List<GetPage<dynamic>>? pages}) async {
  forgetToasts();
  await tester.pumpWidget(const SizedBox.shrink());
  await pumpPhone(tester, child, size: size, textScale: textScale, toastHost: true, pages: pages);
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

const Duration _toastIn = Duration(milliseconds: 600);
const Duration _toastGone = Duration(seconds: 5);

/// After a tap whose end may be an `AppToast`: lets the call finish ([work]), then the frame toastification adds the
/// toast in (one frame after it is shown) and its entry, so the toast text is findable.
Future<void> pumpToast(WidgetTester tester, [Duration work = const Duration(milliseconds: 300)]) async {
  await tester.pump(work);
  await tester.pump();
  await tester.pump(_toastIn);
}

/// Runs every shown toast past its 4 s auto-close, its exit and its dispose, so no toast timer outlives the test.
Future<void> drainToasts(WidgetTester tester) async {
  await tester.pump(_toastGone);
  await tester.pump();
}

/// Decodes every image on screen (asset art, halos) before a golden is captured, then paints them.
Future<void> precacheArt(WidgetTester tester) async {
  await tester.pump();
  await tester.runAsync(() async {
    for (final e in find.byType(Image, skipOffstage: false).evaluate().toList()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

/// toastification managers live for the whole isolate: a toast left by a failed test would hide every later one.
void forgetToasts() {
  for (final m in toastification.managers.values) {
    for (final n in m.notifications) {
      n.stop();
    }
  }
  toastification.managers.clear();
}

/// A host page with one button that opens a sheet or menu from a real context.
class SheetHost extends StatelessWidget {
  const SheetHost({super.key, required this.open, this.background});

  final Future<void> Function(BuildContext context) open;
  final Widget? background;

  static const Key openKey = ValueKey('sheet_host_open');

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Stack(
          children: [
            Positioned.fill(child: background ?? const ColoredBox(color: Color(0xFFDDE3FA))),
            Positioned(
              top: DS.s(60),
              right: DS.s(16),
              child: Builder(
                builder: (c) => SizedBox(
                  width: DS.s(44),
                  height: DS.s(44),
                  child: TextButton(key: openKey, onPressed: () => open(c), child: const Icon(Icons.more_vert_rounded)),
                ),
              ),
            ),
          ],
        ),
      );
}

Future<void> openHost(WidgetTester tester) async {
  await tester.tap(find.byKey(SheetHost.openKey));
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Map<String, dynamic> person(String id, String name, {int? age = 26, String? city = 'Delhi', String? active}) =>
    {'userId': id, 'name': name, 'photoUrl': null, 'initial': name.substring(0, 1), 'age': age, 'homeCity': city, 'level': 1, 'plus': false, 'activeLine': active};

Map<String, dynamic> requestRow(String id, String name, {bool friend = false, bool viaLink = false, int age = 26, String city = 'Delhi', String? active}) => {
      'requestId': id,
      'person': person('u-$id', name, age: age, city: city, active: active),
      'isFriend': friend,
      'viaLink': viaLink,
      'note': null,
      'createdAt': '2026-12-02T06:15:00Z',
    };

/// An outing card from the contract sample with a few fields replaced.
Outing outingWith(Map<String, Object?> patch, {String base = 'outing_card_visitor.json'}) => Outing.parse({...sample(base), ...patch});

OutingViewer viewerOf(Map<String, Object?> j) => OutingViewer.fromJson(Map<String, dynamic>.from(j));

/// Frame golden file name (one per frame id, `goldens/<frame>.png`).
String golden(String frame) => 'goldens/$frame.png';
