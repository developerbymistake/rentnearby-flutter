import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'keyboard_probe.dart';

// Per-frame keyboard probe for PAGES (FIX-4c): the page behind never resizes. In every frame of the keyboard
// animation the header (and the step bar) keep their place and size, the pinned CTA rides exactly with the keyboard
// (never jumps, never hides under it), and at the end the caret of the focused field sits between the header and the CTA.

/// The small phone every page is probed at, with large text.
const Size pageProbeSize = Size(320, 568);
const double pageProbeTextScale = 1.3;

/// Keyboard height used by the page probe: the same share of the window the sheet host expects.
const double pageKeyboardShare = 0.42;

class PageKeyboardFrame {
  const PageKeyboardFrame({required this.inset, required this.header, required this.stepBar, required this.cta});

  final double inset;
  final Rect? header;
  final Rect? stepBar;
  final Rect cta;
}

Future<List<PageKeyboardFrame>> probePageKeyboardFrames(
  WidgetTester tester, {
  Finder? header,
  required Finder cta,
  Finder? stepBar,
  Finder? field,
  double? inset,
  int frames = 15,
  double tolerance = 0.5,
}) async {
  if (field != null) {
    await tester.showKeyboard(field.first);
    await tester.pump();
  }
  final h = screenHeight(tester);
  final kbMax = inset ?? (h * pageKeyboardShare).roundToDouble();
  PageKeyboardFrame read(double kb) => PageKeyboardFrame(
        inset: kb,
        header: header == null ? null : tester.getRect(header.first),
        stepBar: stepBar == null ? null : tester.getRect(stepBar.first),
        cta: tester.getRect(cta.first),
      );
  final closed = read(0);
  final records = <PageKeyboardFrame>[closed];

  void check(double kb) {
    final prev = records.last;
    final now = read(kb);
    if (header != null) {
      expect(now.header!.top, closeTo(closed.header!.top, tolerance), reason: 'the header stays where it was (inset $kb)');
      expect(now.header!.height, closeTo(closed.header!.height, tolerance), reason: 'the header keeps its size (inset $kb)');
    }
    if (stepBar != null) {
      expect(now.stepBar!.top, closeTo(closed.stepBar!.top, tolerance), reason: 'the step bar stays where it was (inset $kb)');
      expect(now.stepBar!.height, closeTo(closed.stepBar!.height, tolerance), reason: 'the step bar keeps its size (inset $kb)');
    }
    expect(now.cta.height, closeTo(closed.cta.height, tolerance), reason: 'the CTA keeps its size (inset $kb)');
    expect(now.cta.bottom, lessThanOrEqualTo(h - kb + tolerance), reason: 'the CTA stays above the keyboard (inset $kb)');
    final rose = prev.cta.top - now.cta.top;
    final grew = kb - prev.inset;
    if (grew >= 0) {
      expect(rose, greaterThanOrEqualTo(-tolerance), reason: 'the CTA never drops while the keyboard opens (inset $kb)');
      expect(rose, lessThanOrEqualTo(grew + tolerance), reason: 'the CTA never rises more than the keyboard did (inset $kb)');
    } else {
      expect(rose, lessThanOrEqualTo(tolerance), reason: 'the CTA never rises while the keyboard closes (inset $kb)');
      expect(-rose, lessThanOrEqualTo(-grew + tolerance), reason: 'the CTA never drops more than the keyboard did (inset $kb)');
    }
    records.add(now);
  }

  await animateKeyboardInset(tester, from: 0, to: kbMax, frames: frames, onFrame: check);
  await tester.pump(const Duration(milliseconds: 300));
  check(kbMax);
  if (field != null) {
    final open = records.last;
    final caret = caretRectOf(tester, field.first);
    final top = open.stepBar?.bottom ?? open.header?.bottom ?? 0;
    expect(caret.bottom, lessThanOrEqualTo(open.cta.top + tolerance), reason: 'the caret is above the CTA');
    expect(caret.top, greaterThanOrEqualTo(top - tolerance), reason: 'the caret is below the fixed header and on screen');
  }
  await animateKeyboardInset(tester, from: kbMax, to: 0, frames: frames, onFrame: check);
  await tester.pump(const Duration(milliseconds: 300));
  check(0);
  expect(records.last.cta.top, closeTo(closed.cta.top, tolerance), reason: 'the CTA is back where it was');
  expect(tester.takeException(), isNull);
  return records;
}

/// Counts the builds of a widget placed in a page body, to prove the body does not rebuild while the keyboard moves.
class BuildCounter extends StatelessWidget {
  const BuildCounter({super.key, required this.onBuild, this.child = const SizedBox.shrink()});

  final VoidCallback onBuild;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    MediaQuery.of(context);
    onBuild();
    return child;
  }
}
