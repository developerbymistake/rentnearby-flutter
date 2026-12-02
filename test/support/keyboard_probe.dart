import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

// The ONE keyboard probe every lane uses (RC-20, R-U24, R-U25): pumps viewInsets 0 -> 300 -> 0 and asserts a fixed header,
// the CTA above the inset, the focused field (and its caret) visible above the CTA, and a sheet that keeps its height.

const double probeInset = 300;

/// Sets the soft keyboard inset in logical px (0 closes it) and lets one frame settle.
Future<void> setKeyboardInset(WidgetTester tester, double logical) async {
  final dpr = tester.view.devicePixelRatio;
  if (logical <= 0) {
    tester.view.resetViewInsets();
  } else {
    tester.view.viewInsets = FakeViewPadding(bottom: logical * dpr);
    addTearDown(tester.view.resetViewInsets);
  }
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

double screenHeight(WidgetTester tester) => tester.view.physicalSize.height / tester.view.devicePixelRatio;

/// Moves the soft keyboard inset from [from] to [to] (logical px) over [frames] frames, one pump each, like the
/// Android IME animation, and calls [onFrame] after every frame with the inset of that frame.
Future<void> animateKeyboardInset(
  WidgetTester tester, {
  double from = 0,
  double to = probeInset,
  int frames = 15,
  void Function(double inset)? onFrame,
}) async {
  final dpr = tester.view.devicePixelRatio;
  addTearDown(tester.view.resetViewInsets);
  for (var i = 1; i <= frames; i++) {
    final t = Curves.easeOut.transform(i / frames);
    final inset = from + (to - from) * t;
    tester.view.viewInsets = FakeViewPadding(bottom: inset * dpr);
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.takeException(), isNull, reason: 'frame $i of the keyboard animation');
    onFrame?.call(inset);
  }
  if (to <= 0) tester.view.resetViewInsets();
  await tester.pump();
}

class KeyboardFrame {
  const KeyboardFrame({required this.inset, required this.panel, required this.header, required this.cta});

  final double inset;
  final Rect panel;
  final Rect? header;
  final Rect cta;
}

/// Per-frame keyboard probe for sheets (FIX-4a): opens the keyboard over [frames] frames and closes it again, and in
/// EVERY frame checks that the [panel] keeps its height, rises no more than the keyboard did since the last frame (never
/// jumps), keeps the [header] at the same place inside the panel, and keeps the [cta] above the keyboard. With
/// [pinnedTop] the panel top must not move at all (a tall sheet that takes the whole keyboard inside).
Future<List<KeyboardFrame>> probeKeyboardFrames(
  WidgetTester tester, {
  required Finder panel,
  required Finder cta,
  Finder? header,
  Finder? field,
  double inset = probeInset,
  int frames = 15,
  bool pinnedTop = false,
  double tolerance = 0.5,
}) async {
  if (field != null) {
    await tester.showKeyboard(field.first);
    await tester.pump();
  }
  final h = screenHeight(tester);
  final records = <KeyboardFrame>[];
  KeyboardFrame read(double kb) => KeyboardFrame(
        inset: kb,
        panel: tester.getRect(panel.first),
        header: header == null ? null : tester.getRect(header.first),
        cta: tester.getRect(cta.first),
      );
  final closed = read(0);
  records.add(closed);
  void check(double kb) {
    final prev = records.last;
    final now = read(kb);
    expect(now.panel.height, closeTo(closed.panel.height, tolerance), reason: 'the panel keeps its height at inset $kb');
    final rose = prev.panel.top - now.panel.top;
    final grew = kb - prev.inset;
    if (grew >= 0) {
      expect(rose, greaterThanOrEqualTo(-tolerance), reason: 'the panel never drops while the keyboard opens (inset $kb)');
      expect(rose, lessThanOrEqualTo(grew + tolerance), reason: 'the panel never rises more than the keyboard did (inset $kb)');
    } else {
      expect(rose, lessThanOrEqualTo(tolerance), reason: 'the panel never rises while the keyboard closes (inset $kb)');
      expect(-rose, lessThanOrEqualTo(-grew + tolerance), reason: 'the panel never drops more than the keyboard did (inset $kb)');
    }
    if (pinnedTop) expect(now.panel.top, closeTo(closed.panel.top, tolerance), reason: 'a tall sheet keeps its top (inset $kb)');
    if (header != null) {
      expect(now.header!.top - now.panel.top, closeTo(closed.header!.top - closed.panel.top, tolerance), reason: 'the header stays in place inside the panel (inset $kb)');
      expect(now.header!.height, closeTo(closed.header!.height, tolerance), reason: 'the header keeps its size (inset $kb)');
    }
    expect(now.cta.bottom, lessThanOrEqualTo(h - kb + tolerance), reason: 'the CTA stays above the keyboard (inset $kb)');
    records.add(now);
  }

  await animateKeyboardInset(tester, from: 0, to: inset, frames: frames, onFrame: check);
  await tester.pump(const Duration(milliseconds: 300));
  check(inset);
  await animateKeyboardInset(tester, from: inset, to: 0, frames: frames, onFrame: check);
  await tester.pump(const Duration(milliseconds: 300));
  check(0);
  expect(records.last.panel.top, closeTo(closed.panel.top, tolerance), reason: 'the sheet is back where it was');
  expect(tester.takeException(), isNull);
  return records;
}

/// Caret rect of the focused [field] (a TextField or anything that holds one), in global coordinates.
Rect caretRectOf(WidgetTester tester, Finder field) {
  final editable = find.descendant(of: field, matching: find.byType(EditableText), matchRoot: true);
  final state = tester.state<EditableTextState>(editable.first);
  final render = state.renderEditable;
  final offset = state.textEditingValue.selection.isValid ? state.textEditingValue.selection.extentOffset : state.textEditingValue.text.length;
  final local = render.getLocalRectForCaret(TextPosition(offset: offset));
  return MatrixUtils.transformRect(render.getTransformTo(null), local);
}

class KeyboardProbeResult {
  const KeyboardProbeResult({required this.headerClosed, required this.headerOpen, required this.ctaOpen, this.sheetHeights = const []});

  final Rect headerClosed;
  final Rect headerOpen;
  final Rect ctaOpen;
  final List<double> sheetHeights;
}

/// Runs 0 -> [inset] -> 0 and checks the rules. [field] is tapped first so it holds focus while the inset is open.
/// [sheet] (optional) is the panel whose height must stay constant (fixed-height sheets, keyboard rule 3).
Future<KeyboardProbeResult> probeKeyboard(
  WidgetTester tester, {
  Finder? header,
  required Finder cta,
  Finder? field,
  Finder? sheet,
  double inset = probeInset,
  double tolerance = 0.5,
}) async {
  if (field != null) {
    await tester.showKeyboard(field.first);
    await tester.pump();
  }
  await setKeyboardInset(tester, 0);
  final headerClosed = header == null ? Rect.zero : tester.getRect(header.first);
  final heights = <double>[if (sheet != null) tester.getSize(sheet.first).height];

  await setKeyboardInset(tester, inset);
  final h = screenHeight(tester);
  final headerOpen = header == null ? Rect.zero : tester.getRect(header.first);
  if (header != null) {
    expect(headerOpen.top, closeTo(headerClosed.top, tolerance), reason: 'the header stays where it was');
    expect(headerOpen.height, closeTo(headerClosed.height, tolerance), reason: 'the header keeps its height');
  }
  final ctaOpen = tester.getRect(cta.first);
  expect(ctaOpen.bottom, lessThanOrEqualTo(h - inset + tolerance), reason: 'the CTA sits above the keyboard');
  if (field != null) {
    final f = tester.getRect(field.first);
    expect(f.top, greaterThanOrEqualTo(-tolerance), reason: 'the focused field is on screen');
    final caret = caretRectOf(tester, field.first);
    expect(caret.bottom, lessThanOrEqualTo(ctaOpen.top + tolerance), reason: 'the caret is above the CTA');
    if (header != null) expect(caret.top, greaterThanOrEqualTo(headerOpen.bottom - tolerance), reason: 'the caret is below the fixed header');
  }
  if (sheet != null) heights.add(tester.getSize(sheet.first).height);

  await setKeyboardInset(tester, 0);
  if (header != null) expect(tester.getRect(header.first).top, closeTo(headerClosed.top, tolerance));
  if (sheet != null) {
    heights.add(tester.getSize(sheet.first).height);
    for (final v in heights) {
      expect(v, closeTo(heights.first, tolerance), reason: 'the sheet keeps one height with the keyboard open and closed');
    }
  }
  expect(tester.takeException(), isNull);
  return KeyboardProbeResult(headerClosed: headerClosed, headerOpen: headerOpen, ctaOpen: ctaOpen, sheetHeights: heights);
}
