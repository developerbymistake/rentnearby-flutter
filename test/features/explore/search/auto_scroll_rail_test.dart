import 'package:bakhli/features/trip/widgets/auto_scroll_rail.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const double _width = 200;
const double _gap = 20;

Future<void> _pump(WidgetTester t, {int items = 6, bool reduce = false, bool reader = false}) => t.pumpWidget(MaterialApp(
      builder: (context, c) => MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: reduce, accessibleNavigation: reader), child: c!),
      home: Scaffold(
        body: SizedBox(
          height: 120,
          child: AutoScrollRail(
            itemCount: items,
            itemWidth: _width,
            gap: _gap,
            padding: EdgeInsets.zero,
            itemBuilder: (_, i) => Container(color: Colors.blue, child: Text('tile $i')),
          ),
        ),
      ),
    ));

double _offset(WidgetTester t) => t.state<ScrollableState>(find.byType(Scrollable).first).position.pixels;

/// [seconds] of frames at 50 ms.
Future<void> _run(WidgetTester t, double seconds) async {
  for (var i = 0; i < (seconds * 20).round(); i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  testWidgets('moves one tile in 2 seconds, in a loop', (t) async {
    await _pump(t);
    await t.pump();
    final from = _offset(t);
    await _run(t, 2);
    expect(_offset(t) - from, closeTo(_width + _gap, 12));
    await _run(t, 12);
    expect(find.textContaining('tile '), findsWidgets, reason: 'past the last tile it starts over');
    expect(t.takeException(), isNull);
  });

  testWidgets('a touch stops it with no frames; it goes on 2 seconds after the finger is up', (t) async {
    await _pump(t);
    await t.pump();
    await _run(t, 1);
    final gesture = await t.startGesture(t.getCenter(find.byType(AutoScrollRail)));
    await t.pump(const Duration(seconds: 1));
    final held = _offset(t);
    await t.pump(const Duration(seconds: 1));
    expect(_offset(t), held);
    expect(t.binding.hasScheduledFrame, isFalse);
    await gesture.up();
    await t.pump(const Duration(milliseconds: 1500));
    expect(_offset(t), held);
    await t.pump(const Duration(milliseconds: 600));
    await _run(t, 1);
    expect(_offset(t), greaterThan(held + 50));
  });

  // The end of a drag or a fling is announced while the position still says "scrolling": the rail must start again anyway.
  for (final (label, move) in const [('a slow drag', false), ('a fling', true)]) {
    testWidgets('after $label it goes on again once the scroll has ended', (t) async {
      await _pump(t);
      await t.pump();
      await _run(t, 1);
      final rail = find.byType(AutoScrollRail);
      if (move) {
        await t.fling(rail, const Offset(-150, 0), 1200);
      } else {
        await t.timedDrag(rail, const Offset(-150, 0), const Duration(seconds: 1));
      }
      // The fling settles (a frame at a time), then the wait passes.
      await _run(t, 3);
      await _run(t, 2.5);
      final from = _offset(t);
      await _run(t, 1);
      expect(_offset(t), greaterThan(from + 50));
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('no frames while another route covers it or the app is not in front', (t) async {
    await _pump(t);
    await t.pump();
    final navigator = t.state<NavigatorState>(find.byType(Navigator));
    navigator.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('over'))));
    await t.pumpAndSettle();
    expect(t.binding.hasScheduledFrame, isFalse);
    navigator.pop();
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    final back = _offset(t);
    await _run(t, 1);
    expect(_offset(t), greaterThan(back));

    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await t.pump();
    final away = _offset(t);
    await t.pump(const Duration(seconds: 1));
    expect(_offset(t), away);
    expect(t.binding.hasScheduledFrame, isFalse);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    await _run(t, 1);
    expect(_offset(t), greaterThan(away));
  });

  for (final (label, items, reduce, reader) in const [
    ('reduced motion', 6, true, false),
    ('a screen reader', 6, false, true),
    ('tiles that all fit', 2, false, false),
  ]) {
    testWidgets('$label: a plain still list', (t) async {
      await _pump(t, items: items, reduce: reduce, reader: reader);
      await t.pumpAndSettle();
      expect(find.byKey(AutoScrollRail.stillKey), findsOneWidget);
      expect(find.byKey(AutoScrollRail.loopKey), findsNothing);
      expect(_offset(t), 0);
    });
  }
}
