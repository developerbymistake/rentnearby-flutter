import 'package:bakhli/config/app_frame.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/trip/widgets/trip_sheet_frame.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/five_sizes.dart';
import '../support/keyboard_probe.dart';

// FIX-4a: the ONE AppSheet host. The keyboard lifts the sheet (no panel relayout, no rebuild below the host), the panel
// keeps its keyboard-closed height, the rest of the keyboard is taken inside the panel, the CTA stays on the keyboard.

final _builds = <String, int>{};

class _Count extends StatelessWidget {
  const _Count(this.tag, {this.full = false, this.sizeOnly = false});

  final String tag;
  final bool full;
  final bool sizeOnly;

  @override
  Widget build(BuildContext context) {
    _builds[tag] = (_builds[tag] ?? 0) + 1;
    if (full) MediaQuery.of(context);
    if (sizeOnly) MediaQuery.sizeOf(context);
    return SizedBox(height: DS.s(20));
  }
}

const _title = 'Your offer';
const _primary = ValueKey('primary');
const _field = ValueKey('field');

Widget _form() => Sheet3D(
      tone: ListingTone.forest,
      art: ListingArt.locked,
      title: _title,
      subtitle: 'Your price for 2 nights, 2 adults',
      size: SheetSize.form,
      footer: PrimaryButton(key: _primary, label: 'Send offer', onPressed: () {}),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Count('body', full: true),
          for (var i = 0; i < 3; i++) Padding(padding: DS.sym(v: 8), child: Text('Line $i of the offer')),
          const TextField(key: _field, decoration: InputDecoration(hintText: 'Price per night')),
          for (var i = 0; i < 3; i++) Padding(padding: DS.sym(v: 8), child: Text('Note $i')),
        ],
      ),
    );

Widget _hugList() => Sheet3D(
      tone: ListingTone.forest,
      title: 'Search',
      footer: PrimaryButton(key: _primary, label: 'Done', onPressed: () {}),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TextField(key: _field, decoration: InputDecoration(hintText: 'City')),
          for (var i = 0; i < 30; i++) Padding(padding: DS.sym(v: 8), child: Text('City $i')),
        ],
      ),
    );

typedef _Opener = Future<void> Function(BuildContext context, WidgetBuilder builder);

Widget _host(_Opener open, WidgetBuilder sheet) => Scaffold(
      resizeToAvoidBottomInset: false,
      body: Builder(
        builder: (ctx) => Center(child: TextButton(onPressed: () => open(ctx, sheet), child: const Text('open'))),
      ),
    );

Future<void> _viaSheet3D(BuildContext c, WidgetBuilder b) => Sheet3D.show<void>(c, builder: b);
Future<void> _viaSheetFrame(BuildContext c, WidgetBuilder b) => SheetFrame.show<void>(c, builder: b);
Future<void> _viaDock(BuildContext c, WidgetBuilder b) =>
    showDockSheet<void>(c, backgroundColor: Colors.transparent, elevation: 0, clipBehavior: Clip.none, constraints: const BoxConstraints(maxWidth: 560), builder: b);
Future<void> _viaTripFrame(BuildContext c, WidgetBuilder b) => TripSheetFrame.show<void>(c, b(c));

Future<void> _open(WidgetTester t) async {
  await t.tap(find.text('open'));
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
}

Finder get _panel => find.byKey(Sheet3D.panelKey);

void main() {
  setUp(_builds.clear);

  for (final size in const [Size(320, 640), Size(360, 800), Size(411, 891), Size(600, 960)]) {
    testWidgets('a form sheet passes the per-frame keyboard probe at ${sizeLabel(size)}', (t) async {
      await pumpAtSize(t, _host(_viaSheet3D, (_) => _form()), size);
      await _open(t);
      await probeKeyboardFrames(
        t,
        panel: _panel,
        cta: find.byKey(_primary),
        field: find.byKey(_field),
        header: size.height >= 800 ? find.text(_title) : null,
        pinnedTop: size.height < 700,
      );
    });
  }

  testWidgets('a long hug sheet keeps its keyboard-closed height in every keyboard frame', (t) async {
    await pumpAtSize(t, _host(_viaSheet3D, (_) => _hugList()), const Size(360, 800));
    await _open(t);
    await probeKeyboardFrames(t, panel: _panel, cta: find.byKey(_primary), field: find.byKey(_field), header: find.text('Search'));
  });

  testWidgets('a short hug sheet rides on the keyboard: it rises by the keyboard and keeps its height', (t) async {
    await pumpAtSize(
      t,
      _host(
        _viaSheet3D,
        (_) => Sheet3D(
          tone: ListingTone.forest,
          title: 'Rename',
          footer: PrimaryButton(key: _primary, label: 'Save', onPressed: () {}),
          child: const TextField(key: _field),
        ),
      ),
      const Size(360, 800),
    );
    await _open(t);
    final records = await probeKeyboardFrames(t, panel: _panel, cta: find.byKey(_primary), field: find.byKey(_field));
    final closed = records.first.panel.top;
    final open = records.firstWhere((r) => r.inset == probeInset).panel.top;
    expect(closed - open, closeTo(probeInset, 0.5), reason: 'the whole keyboard lifts a short sheet');
  });

  testWidgets('rebuild budget: nothing inside the sheet rebuilds while the keyboard moves', (t) async {
    await pumpAtSize(t, _host(_viaSheet3D, (_) => _form()), const Size(360, 800));
    await _open(t);
    final before = _builds['body'];
    expect(before, isNotNull);
    await animateKeyboardInset(t, from: 0, to: probeInset);
    await animateKeyboardInset(t, from: probeInset, to: 0);
    expect(_builds['body'], before, reason: 'a MediaQuery.of reader inside the sheet is not rebuilt by the keyboard');
  });

  for (final width in const [360.0, 800.0]) {
    testWidgets('rebuild budget: the root text scale, the width cap and a tab root do not rebuild on the keyboard (width $width)', (t) async {
      t.view.physicalSize = Size(width, 900);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery.withClampedTextScaling(
          minScaleFactor: AppFrame.minTextScale,
          maxScaleFactor: AppFrame.maxTextScale,
          child: Stack(children: [
            _Count('root'),
            Positioned.fill(child: Builder(builder: (context) => AppFrame.capWidth(context, child!))),
          ]),
        ),
        home: Scaffold(
          resizeToAvoidBottomInset: false,
          body: const Column(children: [_Count('tab', sizeOnly: true), TextField(key: _field)]),
          bottomNavigationBar: Builder(builder: (context) {
            MediaQuery.viewPaddingOf(context);
            return const _Count('dock');
          }),
        ),
      ));
      final root = _builds['root'];
      final tab = _builds['tab'];
      final dock = _builds['dock'];
      await animateKeyboardInset(t, from: 0, to: probeInset);
      await animateKeyboardInset(t, from: probeInset, to: 0);
      expect(_builds['root'], root);
      expect(_builds['tab'], tab);
      expect(_builds['dock'], dock);
    });
  }

  testWidgets('every entry point gives the same panel, closed and with the keyboard', (t) async {
    final rects = <String, List<Rect>>{};
    for (final entry in <String, _Opener>{
      'Sheet3D.show': _viaSheet3D,
      'SheetFrame.show': _viaSheetFrame,
      'showDockSheet': _viaDock,
      'TripSheetFrame.show': _viaTripFrame,
    }.entries) {
      await pumpAtSize(t, _host(entry.value, (_) => _form()), const Size(360, 800));
      await _open(t);
      await t.showKeyboard(find.byKey(_field));
      final closed = t.getRect(_panel);
      await setKeyboardInset(t, probeInset);
      final open = t.getRect(_panel);
      await setKeyboardInset(t, 0);
      rects[entry.key] = [closed, open];
    }
    final first = rects.values.first;
    rects.forEach((name, r) {
      expect(r[0], first[0], reason: '$name closed');
      expect(r[1], first[1], reason: '$name with the keyboard');
    });
  });

  testWidgets('content without a Sheet3D keeps the dock lift: its bottom sits on the keyboard', (t) async {
    await pumpAtSize(
      t,
      _host(
        _viaDock,
        (_) => Container(
          color: Colors.white,
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const TextField(key: _field),
              ElevatedButton(key: _primary, onPressed: () {}, child: const Text('Go')),
            ],
          ),
        ),
      ),
      const Size(360, 800),
    );
    await _open(t);
    await t.showKeyboard(find.byKey(_field));
    await animateKeyboardInset(t, from: 0, to: probeInset, onFrame: (kb) {
      expect(t.getRect(find.byKey(_primary)).bottom, lessThanOrEqualTo(800 - kb + 0.5));
    });
  });

  testWidgets('the lifted sheet still takes taps on its header and footer', (t) async {
    var header = 0;
    var footer = 0;
    await pumpAtSize(
      t,
      _host(
        _viaSheet3D,
        (_) => Sheet3D(
          tone: ListingTone.forest,
          title: 'Filters',
          centerTitle: false,
          showClose: false,
          headerAction: 'Clear',
          onHeaderAction: () => header++,
          footer: PrimaryButton(key: _primary, label: 'Apply', onPressed: () => footer++),
          child: const TextField(key: _field),
        ),
      ),
      const Size(360, 800),
    );
    await _open(t);
    await t.showKeyboard(find.byKey(_field));
    await setKeyboardInset(t, probeInset);
    await t.tap(find.text('Clear'));
    await t.tap(find.byKey(_primary));
    await t.pump();
    expect(header, 1);
    expect(footer, 1);
  });

  testWidgets('autofocus waits until the sheet has slid in', (t) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await pumpAtSize(
      t,
      _host(_viaSheet3D, (_) => Sheet3D(tone: ListingTone.forest, title: 'Find', child: SheetSearchField(tone: ListingTone.forest, controller: controller, autofocus: true))),
      const Size(360, 800),
    );
    await t.tap(find.text('open'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    bool focused() => t.state<EditableTextState>(find.byType(EditableText)).widget.focusNode.hasFocus;
    expect(focused(), isFalse, reason: 'no keyboard while the sheet is still sliding in');
    await t.pump(const Duration(milliseconds: 300));
    await t.pump();
    expect(focused(), isTrue, reason: 'the field is focused once the sheet is open');
  });

  testWidgets('the layout of a sheet is chosen once at open; a short window drops art and subtitle before any keyboard', (t) async {
    await pumpAtSize(t, _host(_viaSheet3D, (_) => _form()), const Size(800, 360));
    await _open(t);
    expect(find.text('Your price for 2 nights, 2 adults'), findsNothing);
    await setKeyboardInset(t, 151);
    expect(find.text('Your price for 2 nights, 2 adults'), findsNothing);
    expect(t.takeException(), isNull);
  });
}
