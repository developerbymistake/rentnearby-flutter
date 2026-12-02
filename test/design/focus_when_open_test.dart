import 'package:bakhli/design/extra/app_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// G3: a pushed page is offstage for its first frame (HeroController measuring), and its route animation then reads
// as complete; focusWhenOpen must still wait for the real slide before it opens the keyboard.
class _Field extends StatefulWidget {
  const _Field();

  @override
  State<_Field> createState() => _FieldState();
}

class _FieldState extends State<_Field> {
  final _focus = FocusNode();
  VoidCallback? _cancel;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _cancel ??= AppSheet.focusWhenOpen(context, _focus);
  }

  @override
  void dispose() {
    _cancel?.call();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(body: TextField(key: const ValueKey('probe_field'), focusNode: _focus));
}

void main() {
  bool focused(WidgetTester t) =>
      t.widget<EditableText>(find.descendant(
        of: find.byKey(const ValueKey('probe_field'), skipOffstage: false),
        matching: find.byType(EditableText, skipOffstage: false),
        skipOffstage: false,
      )).focusNode.hasFocus;

  testWidgets('a pushed page focuses only after its slide, not on the offstage hero frame', (t) async {
    await t.pumpWidget(MaterialApp(
      home: Builder(
        builder: (ctx) => Scaffold(
          body: TextButton(onPressed: () => Navigator.of(ctx).push(MaterialPageRoute<void>(builder: (_) => const _Field())), child: const Text('go')),
        ),
      ),
    ));
    await t.tap(find.text('go'));
    await t.pump();
    expect(focused(t), isFalse, reason: 'first frame: the route is offstage and its animation reads complete');
    await t.pump(const Duration(milliseconds: 50));
    expect(focused(t), isFalse, reason: 'still sliding');
    await t.pumpAndSettle();
    expect(focused(t), isTrue, reason: 'focused once the route is in');
  });

  testWidgets('a page already open focuses on the next frame', (t) async {
    await t.pumpWidget(const MaterialApp(home: _Field()));
    await t.pump();
    expect(focused(t), isTrue);
  });

  testWidgets('popping during the slide never focuses the field', (t) async {
    await t.pumpWidget(MaterialApp(
      home: Builder(
        builder: (ctx) => Scaffold(
          body: TextButton(onPressed: () => Navigator.of(ctx).push(MaterialPageRoute<void>(builder: (_) => const _Field())), child: const Text('go')),
        ),
      ),
    ));
    await t.tap(find.text('go'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    final nav = t.state<NavigatorState>(find.byType(Navigator));
    nav.pop();
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('probe_field')), findsNothing);
    expect(FocusManager.instance.primaryFocus?.context?.widget is EditableText, isFalse);
  });
}
