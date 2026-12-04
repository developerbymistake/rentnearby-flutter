import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/trip/widgets/trip_sheet_frame.dart';

const _line = 'Your confirmed price changes from ₹12,000 to ₹14,000. The stay keeps your dates.';

void main() {
  for (final scale in [1.0, 2.0]) {
    testWidgets('large trip stay sheet shows the whole line at 320x640 x$scale', (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(
        builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)), child: w!),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => TripSheetFrame.show<void>(
                ctx,
                TripSheetFrame(
                  title: 'Accept new price',
                  description: _line,
                  large: true,
                  footer: GradientPillButton(tone: ListingTone.indigo, label: 'Accept', onTap: () {}),
                  children: const [SizedBox(height: 200)],
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      final paragraph = t.renderObject<RenderParagraph>(find.descendant(of: find.text(_line), matching: find.byType(RichText)));
      expect(paragraph.didExceedMaxLines, isFalse);
      expect(find.text('Accept').hitTestable(), findsOneWidget);
    });

    testWidgets('large sheet shows the whole subtitle at 320x640 x$scale', (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(
        builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)), child: w!),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => Sheet3D.show(
                ctx,
                builder: (_) => Sheet3D(
                  tone: ListingTone.indigo,
                  title: 'Accept new price',
                  subtitle: _line,
                  centerTitle: false,
                  largeTitle: true,
                  footer: GradientPillButton(tone: ListingTone.indigo, label: 'Accept', onTap: () {}),
                  child: const SizedBox(height: 200),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      final paragraph = t.renderObject<RenderParagraph>(find.descendant(of: find.text(_line), matching: find.byType(RichText)));
      expect(paragraph.didExceedMaxLines, isFalse);
      expect(find.text('Accept').hitTestable(), findsOneWidget);
    });
  }
}
