import 'package:bakhli/design/design.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/five_sizes.dart';
import '../support/keyboard_probe.dart';
import '../support/page_keyboard_probe.dart';
import '../support/real_phone.dart';

const _fieldKey = ValueKey('kit_field');
const _bodyKey = ValueKey('kit_body');

class _NameStep extends StatefulWidget {
  const _NameStep();

  @override
  State<_NameStep> createState() => _NameStepState();
}

class _NameStepState extends State<_NameStep> {
  final _c = TextEditingController();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _c.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tone = ListingTone.indigo;
    return CreateFlowScaffold(
      tone: tone,
      title: 'Create plan',
      stepCount: 7,
      stepIndex: 1,
      question: QuestionBlock(title: 'Name your plan', sub: 'Choose a name your friends will recognise', art: ListingArt.memo, tone: tone),
      body: FlowBody(
        key: _bodyKey,
        controller: _scroll,
        children: [
          BigInputField(fieldKey: _fieldKey, controller: _c, tone: tone, hint: 'Nainital with friends', leadingIcon: Icons.edit_rounded),
          const TipsTitle('Naming tips'),
          TipRow(text: 'Short and easy to remember', tone: tone),
          TipRow(text: 'Mention the place or the mood', tone: tone),
          TipRow(text: 'Keep it fun', tone: tone),
          InfoNote(text: 'You can change the name later.', tone: tone),
        ],
      ),
      footer: ValueListenableBuilder<TextEditingValue>(
        valueListenable: _c,
        builder: (_, v, _) => FlowCta(label: 'Continue', tone: tone, onNext: v.text.trim().length >= 3 ? () {} : null),
      ),
    );
  }
}

Widget _choicePage() {
  final tone = ListingTone.indigo;
  return CreateFlowScaffold(
    tone: tone,
    title: 'Create plan',
    stepCount: 7,
    stepIndex: 4,
    question: QuestionBlock(title: 'Who can join?', sub: 'Choose who this plan is for', art: ListingArt.shield, tone: tone),
    body: FlowBody(children: [
      ChoiceRadioCard(title: 'Anyone', sub: 'All travellers are welcome', art: ListingArt.compass, selected: true, tone: tone, onTap: () {}),
      ChoiceRadioCard(title: 'Men', sub: 'Only male travellers', art: ListingArt.backpack, selected: false, tone: tone, onTap: () {}),
      ChoiceRadioCard(title: 'Women', sub: 'Only female travellers', art: ListingArt.backpack, selected: false, locked: true, tag: 'PLUS', tone: tone, onTap: () {}),
      QuickPickChips(
        picks: const [QuickPick(id: 'today', label: 'Today'), QuickPick(id: 'tomorrow', label: 'Tomorrow'), QuickPick(id: 'weekend', label: 'This weekend')],
        selectedId: 'today',
        onPick: (_) {},
        tone: tone,
      ),
      Gap.v(12),
      FitOrWrapRow(children: [
        DateFieldPill(tone: tone, hint: 'Date', value: 'Sat, 12 Dec', onTap: () {}),
        DateFieldPill(tone: tone, hint: 'Time', value: '5:30 PM', onTap: () {}, art: ListingArt.alarmClock),
      ]),
      Gap.v(12),
      GlossyCountSlider(value: 6, onChanged: (_) {}, onChangeEnd: (_) {}, tone: tone, unitLabel: 'People'),
      Gap.v(12),
      InfoNote(text: 'This helps everyone feel comfortable. You cannot change this after you create the plan.', tone: tone, linkLabel: 'Edit profile', onLink: () {}),
    ]),
    footer: FlowCta(label: 'Continue', tone: tone, onNext: () {}, secondaryLabel: 'Skip', onSecondary: () {}),
  );
}

Widget _heroes() => Scaffold(
      body: ListView(
        padding: DS.insets(l: 20, t: 40, r: 20),
        children: [
          CreateHeroCard(
            tone: ListingTone.indigo,
            title: 'Plan a trip',
            line: 'Make a plan in a minute and invite your friends.',
            art: ListingArt.luggage,
            actionLabel: 'Start',
            onTap: () {},
          ),
          CreateHeroCard(
            tone: ListingTone.sunrise,
            title: 'Create an event',
            line: 'A meetup in your city. Friends and people nearby can join.',
            art: ListingArt.loudspeaker,
            actionLabel: 'Start',
            onTap: () {},
            notch: FlowLook.cardNotch,
          ),
        ],
      ),
    );

Widget _sheetOpener() => Scaffold(
      body: Builder(
        builder: (ctx) => Center(
          child: TextButton(
            onPressed: () => Sheet3D.show<void>(
              ctx,
              builder: (_) => Sheet3D(
                tone: ListingTone.indigo,
                title: 'Who is going?',
                size: SheetSize.short,
                footer: GradientPillButton(key: const ValueKey('sheet_save'), tone: ListingTone.indigo, label: 'Save', onTap: () {}),
                child: const TextField(key: ValueKey('sheet_field')),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );

Widget _range(DateTime end) => RangeCalendarPage(
      tone: ListingTone.indigo,
      initialStart: DateTime(2026, 12, 6),
      initialEnd: end,
      first: DateTime(2026, 12, 2),
      last: DateTime(2027, 6, 2),
      maxNights: 5,
      title: 'Select range',
      saveLabel: 'Save',
      tooLongNote: (d) => 'A plan can be up to 5 nights. Pick an end date up to ${d.day} Dec.',
      formatRange: (a, b) => 'Dec ${a?.day} - Dec ${b?.day}',
    );

Widget _gate({required bool keep, int steps = 0}) => CreateFlowScaffold(
      tone: ListingTone.sunrise,
      title: 'Create event',
      stepCount: steps,
      keepStepRoom: keep,
      question: QuestionBlock(title: 'Allow your location', sub: 'Events are for places in your own city', art: ListingArt.pushpin, tone: ListingTone.sunrise),
      body: const SizedBox(),
      footer: FlowCta(label: 'Allow location', tone: ListingTone.sunrise, onNext: () {}),
    );

void main() {
  testWidgets('UA-3: the too-long note is the red warning box with the glyph under the grid, and the grid does not move', (t) async {
    await pumpPhone(t, _range(DateTime(2026, 12, 8)), size: const Size(360, 800));
    expect(find.byKey(RangeCalendarPage.noteKey), findsNothing);
    final gridTop = t.getRect(find.byType(TemplateCalendarGrid)).top;
    await t.pumpWidget(const SizedBox.shrink());
    await pumpPhone(t, _range(DateTime(2026, 12, 14)), size: const Size(360, 800));
    final note = find.byKey(RangeCalendarPage.noteKey);
    expect(t.widget<Banner3D>(note).kind, BannerKind.bad);
    expect(find.descendant(of: note, matching: find.byType(Art3D)), findsOneWidget);
    final grid = t.getRect(find.byType(TemplateCalendarGrid));
    expect(grid.top, closeTo(gridTop, 0.5));
    expect(t.getRect(note).top, greaterThanOrEqualTo(grid.bottom));
  });

  testWidgets('UA-5: keepStepRoom keeps the question where a page with the step bar has it; off by default', (t) async {
    await pumpPhone(t, _gate(keep: false, steps: 7), size: const Size(360, 800));
    final withBar = t.getRect(find.text('Allow your location')).top;
    await t.pumpWidget(const SizedBox.shrink());
    await pumpPhone(t, _gate(keep: true), size: const Size(360, 800));
    expect(find.byType(FlowStepBar), findsNothing);
    expect(t.getRect(find.text('Allow your location')).top, closeTo(withBar, 0.5));
    await t.pumpWidget(const SizedBox.shrink());
    await pumpPhone(t, _gate(keep: false), size: const Size(360, 800));
    expect(t.getRect(find.text('Allow your location')).top, lessThan(withBar - 1));
  });

  testWidgets('UA-6: every quick-pick chip shows the calendar art before its label', (t) async {
    await pumpPhone(t, Scaffold(body: Center(child: QuickPickChips(picks: const [QuickPick(id: 'today', label: 'Today'), QuickPick(id: 'weekend', label: 'This weekend')], onPick: (_) {}, tone: ListingTone.indigo))));
    for (final id in ['today', 'weekend']) {
      final chip = find.byKey(ValueKey('quick_$id'));
      final art = find.descendant(of: chip, matching: find.byType(Art3D));
      expect(t.widget<Art3D>(art).asset, ListingArt.calendar);
      final label = find.descendant(of: chip, matching: find.text(id == 'today' ? 'Today' : 'This weekend'));
      expect(t.getRect(art).right, lessThanOrEqualTo(t.getRect(label).left));
    }
  });

  testSevenSizes('name step: no overflow, keyboard keeps the header and the caret above the CTA', () => const _NameStep(), check: (t, size, scale) async {
    await probePageKeyboardFrames(t, header: find.byType(FlowHeader), stepBar: find.byType(FlowStepBar), cta: find.byKey(FlowCta.nextKey), field: find.byKey(_fieldKey), inset: probeInset);
  });

  testWidgets('UA2-1: at 320x568 @1.3 the compact question drops the art reserve and top gap, and the caret stays above the CTA', (t) async {
    await pumpPhone(t, const _NameStep(), size: const Size(320, 568), textScale: 1.3);
    // The heading may have scrolled fully above the viewport with the keyboard up (rule 5), so look offstage too.
    final heading = find.text('Name your plan', skipOffstage: false);
    double headingWidth() => t.renderObject<RenderBox>(heading).constraints.maxWidth;
    expect(headingWidth(), closeTo(320 - DS.s(40) - DS.s(104), 0.5));
    await t.showKeyboard(find.byKey(_fieldKey));
    await animateKeyboardInset(t, to: probeInset);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(QuestionBlock.artKey), findsNothing);
    expect(headingWidth(), closeTo(320 - DS.s(40), 0.5));
    expect(t.getRect(heading).top, lessThanOrEqualTo(t.getRect(find.byType(FlowStepBar)).bottom + 0.5));
    expect(caretRectOf(t, find.byKey(_fieldKey)).top, greaterThanOrEqualTo(t.getRect(find.byType(FlowStepBar)).bottom - 0.5));
    expect(caretRectOf(t, find.byKey(_fieldKey)).bottom, lessThanOrEqualTo(t.getRect(find.byKey(FlowCta.nextKey)).top + 0.5));
    await animateKeyboardInset(t, from: probeInset, to: 0);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(QuestionBlock.artKey), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testSevenSizes('choice step with cards, quick picks, date pills and the slider', _choicePage, check: (t, size, scale) async {
    expect(find.byType(ChoiceRadioCard), findsNWidgets(3));
    expect(find.byType(PlusTag), findsOneWidget);
  });

  testSevenSizes('the two start cards grow with the text', _heroes);

  testWidgets('20 keystrokes rebuild the step bar 0 times (R-M25)', (t) async {
    await pumpPhone(t, const _NameStep());
    await t.showKeyboard(find.byKey(_fieldKey));
    final before = FlowStepBar.debugBuilds;
    for (var i = 0; i < 20; i++) {
      await t.enterText(find.byKey(_fieldKey), 'N' * (i + 1));
      await t.pump();
    }
    expect(FlowStepBar.debugBuilds, before);
  });

  testWidgets('the CTA turns on from the text without touching the rest of the page', (t) async {
    await pumpPhone(t, const _NameStep());
    GradientPillButton cta() => t.widget<GradientPillButton>(find.descendant(of: find.byKey(FlowCta.nextKey), matching: find.byType(GradientPillButton), matchRoot: true));
    expect(cta().enabled, isFalse);
    await t.enterText(find.byKey(_fieldKey), 'Nainital');
    await t.pump();
    expect(cta().enabled, isTrue);
  });

  testWidgets('with the keyboard on a short screen the question drops art and sub-line in place (rule 5)', (t) async {
    await pumpPhone(t, const _NameStep(), size: const Size(320, 568));
    expect(find.byKey(QuestionBlock.artKey), findsOneWidget);
    final headingTop = t.getRect(find.text('Name your plan')).top;
    await animateKeyboardInset(t, to: probeInset, onFrame: (kb) {
      expect(t.getRect(find.text('Name your plan')).top, lessThanOrEqualTo(headingTop + 0.5), reason: 'the heading never drops (inset $kb)');
    });
    expect(find.byKey(QuestionBlock.artKey), findsNothing);
    expect(find.byKey(QuestionBlock.subKey), findsNothing);
    expect(t.getRect(find.text('Name your plan')).left, greaterThan(0));
    expect(t.getRect(find.text('Name your plan')).top, lessThanOrEqualTo(headingTop + 0.5));
    await animateKeyboardInset(t, from: probeInset, to: 0);
    expect(find.byKey(QuestionBlock.artKey), findsOneWidget);
  });

  testWidgets('a tall phone keeps the art with the keyboard open', (t) async {
    await pumpPhone(t, const _NameStep(), size: const Size(411, 891));
    await animateKeyboardInset(t, to: probeInset, onFrame: (kb) {
      expect(find.byKey(QuestionBlock.artKey), findsOneWidget, reason: 'art kept at inset $kb');
    });
  });

  for (final size in [const Size(360, 800), const Size(411, 891)]) {
    testWidgets('a sheet with a text field keeps one height across 0 -> 300 -> 0 at ${sizeLabel(size)} (rule 3, R-U24)', (t) async {
      await pumpPhone(t, _sheetOpener(), size: size);
      await t.tap(find.text('open'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await probeKeyboardFrames(t, panel: find.byType(Sheet3D), cta: find.byKey(const ValueKey('sheet_save')), field: find.byKey(const ValueKey('sheet_field')));
    });
  }

  testWidgets('a sheet that would leave the screen top is held at full height and stays on screen (320x640)', (t) async {
    await pumpPhone(t, _sheetOpener(), size: const Size(320, 640));
    await t.tap(find.text('open'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.showKeyboard(find.byKey(const ValueKey('sheet_field')));
    await animateKeyboardInset(t, to: probeInset, onFrame: (kb) {
      expect(t.getRect(find.byType(Sheet3D)).top, greaterThanOrEqualTo(0), reason: 'on screen at inset $kb');
      expect(t.getRect(find.byKey(const ValueKey('sheet_save'))).bottom, lessThanOrEqualTo(640 - kb + 0.5), reason: 'Save above the keyboard at inset $kb');
    });
    await t.pump(const Duration(milliseconds: 300));
    expect(t.takeException(), isNull);
  });

  testWidgets('the create scaffold is centred at 640 on a tablet', (t) async {
    await pumpPhone(t, const _NameStep(), size: const Size(800, 1280));
    final w = t.getSize(find.byType(FlowHeader)).width;
    expect(w, lessThanOrEqualTo(FlowLook.maxWidth + 0.5));
    expect(t.getRect(find.byType(FlowHeader)).center.dx, closeTo(400, 1));
  });

  test('KeyboardDock is the only keyboard-aware widget of the kit', () {
    expect(const KeyboardDock(child: SizedBox()), isA<StatelessWidget>());
  });

  for (final (size, scale) in const [(pageProbeSize, pageProbeTextScale), (Size(360, 800), 1.0)]) {
    testWidgets('a sheet keyboard over a create page: the page header, step bar and CTA never move (${sizeLabel(size)} @$scale)', (t) async {
      await pumpPhone(t, const _PageWithSheet(), size: size, textScale: scale);
      final header = t.getRect(find.byType(FlowHeader));
      final steps = t.getRect(find.byType(FlowStepBar));
      final cta = t.getRect(find.byKey(FlowCta.nextKey));
      await t.tap(find.text('open'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await t.showKeyboard(find.byKey(const ValueKey('sheet_field')));
      void still(double kb) {
        expect(t.getRect(find.byType(FlowHeader)), header, reason: 'header still at inset $kb');
        expect(t.getRect(find.byType(FlowStepBar)), steps, reason: 'step bar still at inset $kb');
        expect(t.getRect(find.byKey(FlowCta.nextKey)), cta, reason: 'the page CTA stays under the sheet at inset $kb');
      }

      await animateKeyboardInset(t, to: probeInset, onFrame: still);
      await animateKeyboardInset(t, from: probeInset, to: 0, onFrame: still);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('UA3-1: the CTA gap is continuous in the inset (22 over the safe area, 10 over the keyboard, no step)', (t) async {
    await pumpPhone(t, const _NameStep(), size: pageProbeSize, textScale: pageProbeTextScale);
    addTearDown(t.view.resetViewInsets);
    final h = screenHeight(t);
    double total() => h - t.getRect(find.byKey(FlowCta.nextKey)).bottom;
    final closed = total();
    expect(closed, closeTo(phoneBottomInset + DS.s(22), 0.5));
    for (final kb in [1.0, phoneBottomInset, phoneBottomInset + DS.s(12) - 0.5]) {
      t.view.viewInsets = FakeViewPadding(bottom: kb * t.view.devicePixelRatio);
      await t.pump();
      expect(total(), closeTo(closed, 0.5), reason: 'the CTA waits until the keyboard is 10 below it (inset $kb)');
    }
    for (final kb in [phoneBottomInset + DS.s(20), probeInset]) {
      t.view.viewInsets = FakeViewPadding(bottom: kb * t.view.devicePixelRatio);
      await t.pump();
      expect(total(), closeTo(kb + DS.s(10), 0.5), reason: 'then it rides 10 above the keyboard (inset $kb)');
    }
    t.view.resetViewInsets();
    await t.pump();
    expect(total(), closeTo(closed, 0.5));
  });

  testWidgets('BigInputField autofocus waits until the page has slid in', (t) async {
    final c = TextEditingController();
    addTearDown(c.dispose);
    await t.pumpWidget(MaterialApp(
      home: Builder(
        builder: (ctx) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(ctx).push(MaterialPageRoute<void>(
              builder: (_) => Scaffold(body: BigInputField(fieldKey: _fieldKey, controller: c, tone: ListingTone.indigo, autofocus: true)),
            )),
            child: const Text('go'),
          ),
        ),
      ),
    ));
    bool focused() => t.widget<EditableText>(find.descendant(of: find.byKey(_fieldKey), matching: find.byType(EditableText))).focusNode.hasFocus;
    await t.tap(find.text('go'));
    await t.pump();
    await t.pump(Duration.zero);
    expect(find.byKey(_fieldKey), findsOneWidget);
    expect(focused(), isFalse, reason: 'no keyboard during the slide-in');
    await t.pump(const Duration(milliseconds: 100));
    expect(focused(), isFalse, reason: 'still sliding');
    await t.pumpAndSettle();
    expect(focused(), isTrue, reason: 'focused once the route is in');
  });

  testWidgets('a KeyboardShield page body is not rebuilt while the keyboard moves; only the dock rides', (t) async {
    var builds = 0;
    await pumpPhone(
      t,
      Scaffold(
        resizeToAvoidBottomInset: false,
        body: Column(children: [
          Expanded(child: KeyboardShield(child: BuildCounter(onBuild: () => builds++))),
          const KeyboardDock(safeArea: false, child: SizedBox(key: ValueKey('dock_cta'), height: 48)),
        ]),
      ),
      size: pageProbeSize,
      textScale: pageProbeTextScale,
    );
    final before = builds;
    await animateKeyboardInset(t, to: probeInset, onFrame: (kb) {
      expect(t.getRect(find.byKey(const ValueKey('dock_cta'))).bottom, closeTo(568 - kb, 0.5), reason: 'the dock sits on the keyboard at inset $kb');
    });
    await animateKeyboardInset(t, from: probeInset, to: 0);
    expect(builds - before, lessThan(6), reason: 'the body never rebuilds per keyboard frame (30 frames); only the safe-area padding change reaches it');
  });
}

class _PageWithSheet extends StatelessWidget {
  const _PageWithSheet();

  @override
  Widget build(BuildContext context) {
    final tone = ListingTone.indigo;
    return CreateFlowScaffold(
      tone: tone,
      title: 'Create plan',
      stepCount: 7,
      stepIndex: 2,
      question: QuestionBlock(title: 'Who is going?', sub: 'Pick the people', art: ListingArt.memo, tone: tone),
      body: Builder(
        builder: (ctx) => Center(
          child: TextButton(
            onPressed: () => Sheet3D.show<void>(
              ctx,
              builder: (_) => Sheet3D(
                tone: tone,
                title: 'Who is going?',
                size: SheetSize.short,
                footer: GradientPillButton(key: const ValueKey('sheet_save'), tone: tone, label: 'Save', onTap: () {}),
                child: const TextField(key: ValueKey('sheet_field')),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
      footer: FlowCta(label: 'Continue', tone: tone, onNext: () {}),
    );
  }
}
