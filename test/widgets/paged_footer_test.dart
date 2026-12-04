import 'dart:async';

import 'package:bakhli/config/paging_strings.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/utils/keyset_page.dart';
import 'package:bakhli/utils/paged_list_controller.dart';
import 'package:bakhli/widgets/paged_footer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

Widget _screen(PagedListController<String> c) => MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(size: Size(320, 640), textScaler: TextScaler.linear(2)),
        child: Scaffold(
          body: PagedScrollTrigger(
            controller: c,
            child: ListView(
              children: [
                Obx(() => Column(children: [for (final x in c.items) SizedBox(height: DS.s(40), child: Text(x))])),
                PagedFooter(controller: c),
              ],
            ),
          ),
        ),
      ),
    );

void main() {
  setUp(() {
    final view = TestWidgetsFlutterBinding.ensureInitialized().platformDispatcher.views.first;
    view.physicalSize = const Size(320, 640);
    view.devicePixelRatio = 1;
    addTearDown(view.reset);
  });

  testWidgets('a short first page triggers the next one without a scroll', (tester) async {
    final sent = <String?>[];
    final c = PagedListController<String>(
      idOf: (x) => x,
      fetch: (cursor, {bool force = false}) async {
        sent.add(cursor);
        return cursor == null ? const KeysetPage<String>(items: ['a'], nextCursor: 'c1') : const KeysetPage<String>(items: ['b']);
      },
    );
    await tester.pumpWidget(_screen(c));
    unawaited(c.load());
    await tester.pumpAndSettle();
    expect(find.text('b'), findsOneWidget);
    expect(sent, [null, 'c1']);
    expect(find.byKey(PagedFooter.loadingKey), findsNothing);
  });

  // Every page is shorter than the screen, so no extent ever changes: the rows themselves ask for the next one.
  testWidgets('short pages are loaded one after another to the end', (tester) async {
    final sent = <String?>[];
    final c = PagedListController<String>(
      idOf: (x) => x,
      fetch: (cursor, {bool force = false}) async {
        sent.add(cursor);
        final n = cursor == null ? 0 : int.parse(cursor);
        return KeysetPage<String>(items: ['row$n'], nextCursor: n < 3 ? '${n + 1}' : null);
      },
    );
    await tester.pumpWidget(_screen(c));
    await tester.pumpAndSettle();
    unawaited(c.load());
    await tester.pumpAndSettle();
    expect(sent, [null, '1', '2', '3']);
    expect(c.items.length, 4);
  });

  testWidgets('320 dp with large text: a failed page shows the retry link, a tap asks again', (tester) async {
    var fail = true;
    final c = PagedListController<String>(
      idOf: (x) => x,
      fetch: (cursor, {bool force = false}) async {
        if (cursor == null) return const KeysetPage<String>(items: ['a'], nextCursor: 'c1');
        if (fail) throw StateError('no page');
        return const KeysetPage<String>(items: ['b']);
      },
    );
    await tester.pumpWidget(_screen(c));
    unawaited(c.load());
    await tester.pumpAndSettle();
    expect(find.text(PagingStrings.loadMoreFailed), findsOneWidget);
    expect(tester.getSize(find.byType(TextLink)).height, greaterThanOrEqualTo(DS.s(KitMetrics.touch)));
    expect(tester.takeException(), isNull);

    fail = false;
    await tester.tap(find.text(PagingStrings.loadMoreFailed));
    await tester.pumpAndSettle();
    expect(find.text('b'), findsOneWidget);
    expect(find.byKey(PagedFooter.retryKey), findsNothing);
  });
}
