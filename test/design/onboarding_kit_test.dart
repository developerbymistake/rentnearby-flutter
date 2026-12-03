import 'package:bakhli/design/design.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/keyboard_probe.dart';
import '../support/real_phone.dart';

const _art = 'assets/images/design/hub/traveling_couple.png';

Widget _field(FocusNode n) => OnbInputBox(
      label: 'Full Name',
      required: true,
      focusNode: n,
      child: TextField(focusNode: n, style: OnbLook.valueStyle, decoration: OnbInputBox.decoration('Your name')),
    );

Widget _bottom([VoidCallback? onTap]) => OnbBottom(label: 'Next', onTap: onTap ?? () {});

Map<String, Widget Function(FocusNode)> get _pages => {
      'short': (n) => OnbShell(
            onBack: () {},
            onMenu: (_) {},
            segments: 7,
            segment: 2,
            title: 'Driver details',
            sub: 'Licence, date of birth and contact',
            body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const OnbGroupCard(children: [
                OnbGroupRow(label: 'Phone', value: '+91 9876543210', required: true),
                OnbGroupRow(label: 'WhatsApp Number', value: '+91 9876543210'),
              ]),
              OnbLabel('Plate number', required: true, trailing: OnbTextAction(label: 'Skip', onTap: () {})),
              _field(n),
            ]),
            footer: _bottom(),
          ),
      'hero': (n) => OnbShell.hero(art: _art, onBack: () {}, title: 'Enter verification code', sub: 'Sent on WhatsApp to +91 9876543210', body: _field(n), footer: _bottom()),
      'avatar': (n) => OnbShell.avatar(
            onBack: () {},
            segments: 4,
            avatar: const ColoredBox(color: Colors.white),
            title: 'Fill basic details',
            sub: 'Just one more step',
            body: _field(n),
            footer: _bottom(),
          ),
    };

void main() {
  for (final e in _pages.entries) {
    for (final size in const [Size(320, 568), Size(360, 800)]) {
      testWidgets('${e.key} ${size.width.toInt()} @1.3: keyboard keeps field and button visible', (t) async {
        final node = FocusNode();
        addTearDown(node.dispose);
        await pumpPhone(t, e.value(node), size: size, textScale: 1.3);
        expect(t.takeException(), isNull);
        expect(find.byKey(OnbShell.titleKey), findsOneWidget);
        final state = t.state<EditableTextState>(find.byType(EditableText));
        await t.showKeyboard(find.byType(TextField));
        await setKeyboardInset(t, 260);
        await t.pump(const Duration(milliseconds: 600));
        expect(t.takeException(), isNull);
        expect(identical(t.state<EditableTextState>(find.byType(EditableText)), state), isTrue);
        expect(node.hasFocus, isTrue);
        final button = t.getRect(find.byKey(OnbBottom.buttonKey));
        final field = t.getRect(find.byType(EditableText));
        expect(button.bottom, lessThanOrEqualTo(size.height - 260));
        expect(field.bottom, lessThanOrEqualTo(button.top));
        expect(field.top, greaterThanOrEqualTo(t.getRect(find.byKey(OnbShell.sheetKey)).top));
        await setKeyboardInset(t, 0);
        expect(t.takeException(), isNull);
      });
    }
  }

  for (final e in _pages.entries) {
    for (final size in const [Size(320, 568), Size(360, 800)]) {
      testWidgets('${e.key} ${size.width.toInt()}: sheet, art room and avatar never jump with the keyboard', (t) async {
        final node = FocusNode();
        addTearDown(node.dispose);
        await pumpPhone(t, e.value(node), size: size, textScale: 1.3);
        await t.showKeyboard(find.byType(TextField));
        double sheet() => t.getRect(find.byKey(OnbShell.sheetKey)).top;
        double avatar() => find.byKey(OnbShell.avatarKey).evaluate().isEmpty ? 0 : t.getRect(find.byKey(OnbShell.avatarKey)).top;
        var inset = 0.0;
        var top = sheet();
        var photo = avatar();
        void check(double now) {
          final step = (now - inset).abs() + 0.5;
          expect((sheet() - top).abs(), lessThanOrEqualTo(step), reason: 'sheet at $now');
          expect((avatar() - photo).abs(), lessThanOrEqualTo(step), reason: 'avatar at $now');
          inset = now;
          top = sheet();
          photo = avatar();
        }

        await animateKeyboardInset(t, to: 300, frames: 20, onFrame: check);
        inset = 300;
        top = sheet();
        photo = avatar();
        await animateKeyboardInset(t, from: 300, to: 0, frames: 20, onFrame: check);
      });
    }
  }

  testWidgets('tall box 320 @1.3: the first line stays above the button with the keyboard open', (t) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await pumpPhone(
      t,
      OnbShell(
        onBack: () {},
        segments: 4,
        title: 'Your profile',
        sub: 'Home city and a line about you',
        body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SizedBox(height: 90),
          OnbInputBox(
            focusNode: node,
            minHeight: 190,
            child: TextField(
              focusNode: node,
              minLines: 4,
              maxLines: 6,
              scrollPadding: OnbInputBox.fieldScrollPadding,
              style: OnbLook.valueStyle,
              decoration: OnbInputBox.decoration('About'),
            ),
          ),
        ]),
        footer: _bottom(),
      ),
      size: const Size(320, 568),
      textScale: 1.3,
    );
    await t.showKeyboard(find.byType(TextField));
    await setKeyboardInset(t, 260);
    await t.pump(const Duration(milliseconds: 600));
    expect(t.takeException(), isNull);
    final field = t.getRect(find.byType(EditableText));
    expect(field.top, greaterThanOrEqualTo(t.getRect(find.byKey(OnbShell.sheetKey)).top));
    expect(field.top + 24, lessThanOrEqualTo(t.getRect(find.byKey(OnbBottom.buttonKey)).top));
  });

  testWidgets('header: 46 buttons, back and menu fire, progress and required star', (t) async {
    var back = 0;
    Rect? anchor;
    await pumpPhone(
      t,
      OnbShell(
        onBack: () => back++,
        onMenu: (r) => anchor = r,
        segments: 4,
        segment: 1,
        body: const OnbLabel('Gender', required: true),
        footer: _bottom(),
      ),
    );
    expect(t.getSize(find.byKey(OnbHeader.backKey)), const Size(46, 46));
    await t.tap(find.byKey(OnbHeader.backKey));
    await t.tap(find.byKey(OnbHeader.menuKey));
    await t.pump(const Duration(milliseconds: 300));
    expect(back, 1);
    expect(anchor, isNotNull);
    expect(find.byKey(OnbProgressBar.segmentKey(3)), findsOneWidget);
    expect(find.text('Gender *', findRichText: true), findsOneWidget);
  });

  testWidgets('hero art shows with room and the avatar straddles the sheet edge', (t) async {
    await pumpPhone(t, const OnbShell.hero(art: _art, title: 'T', body: SizedBox()));
    expect(find.byKey(OnbShell.artKey), findsOneWidget);
    expect(t.getRect(find.byKey(OnbShell.sheetKey)).top, OnbLook.heroTop);
    await pumpPhone(t, const OnbShell.avatar(avatar: SizedBox(), title: 'T', body: SizedBox()));
    final avatar = t.getRect(find.byKey(OnbShell.avatarKey));
    expect(avatar.center.dy, closeTo(t.getRect(find.byKey(OnbShell.sheetKey)).top, 0.5));
  });

  testWidgets('disabled and loading button do not fire', (t) async {
    var taps = 0;
    for (final b in [
      OnbBottom(label: 'Next', enabled: false, onTap: () => taps++),
      OnbBottom(label: 'Next', loading: true, onTap: () => taps++),
    ]) {
      await pumpPhone(t, OnbShell(body: const SizedBox(), footer: b));
      await t.tap(find.byKey(OnbBottom.buttonKey));
      await t.pump(const Duration(milliseconds: 300));
    }
    expect(taps, 0);
  });
}
