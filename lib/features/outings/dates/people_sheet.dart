import 'package:bakhli/design/design.dart';
import 'package:flutter/material.dart';

import '../outing_rules.dart';
import '../outing_strings.dart';

typedef Party = ({int adults, int children});

/// R2: Adults (at least 1) and Children steppers, up to 12 in all, Save. Pops the party or null.
class PeopleSheet extends StatefulWidget {
  const PeopleSheet({super.key, required this.adults, required this.children, required this.tone});

  final int adults;
  final int children;
  final ListingTone tone;

  static const Key saveKey = ValueKey('people_save');
  static const Key capKey = ValueKey('people_cap');
  static const Key adultsMinus = ValueKey('people_adults_minus');
  static const Key adultsPlus = ValueKey('people_adults_plus');
  static const Key childrenMinus = ValueKey('people_children_minus');
  static const Key childrenPlus = ValueKey('people_children_plus');

  static Future<Party?> show(BuildContext context, {required int adults, required int children, required ListingTone tone}) =>
      Sheet3D.show<Party>(context, builder: (_) => PeopleSheet(adults: adults, children: children, tone: tone));

  @override
  State<PeopleSheet> createState() => _PeopleSheetState();
}

class _PeopleSheetState extends State<PeopleSheet> {
  late int _adults = widget.adults.clamp(OutingRules.adultsMin, OutingRules.partyMax).toInt();
  late int _children = widget.children.clamp(0, OutingRules.partyMax - _adults).toInt();

  @override
  Widget build(BuildContext context) => Sheet3D(
        tone: widget.tone,
        title: OutingStrings.whoIsGoing,
        centerTitle: false,
        padding: DS.sym(h: 20),
        footer: GradientPillButton(
          key: PeopleSheet.saveKey,
          tone: widget.tone,
          label: OutingStrings.save,
          height: 54,
          onTap: () => Navigator.pop<Party>(context, (adults: _adults, children: _children)),
        ),
        child: PeopleSteppers(
          tone: widget.tone,
          adults: _adults,
          children: _children,
          onAdults: (v) => setState(() => _adults = v),
          onChildren: (v) => setState(() => _children = v),
        ),
      );
}

/// The two steppers and the cap line (R2, 14k); a row that stacks at 320 dp or large text.
class PeopleSteppers extends StatelessWidget {
  const PeopleSteppers({super.key, required this.tone, required this.adults, required this.children, required this.onAdults, required this.onChildren, this.enabled = true, this.stacked = false});

  /// One full-width row per stepper (Find stay).
  final bool stacked;

  final ListingTone tone;
  final int adults;
  final int children;
  final ValueChanged<int> onAdults;
  final ValueChanged<int> onChildren;
  final bool enabled;

  Widget _adults() => StepperField(
        tone: tone,
        filled: stacked,
        raised: stacked,
        label: OutingStrings.adults,
        value: adults,
        min: OutingRules.adultsMin,
        max: OutingRules.partyMax - children,
        minusKey: PeopleSheet.adultsMinus,
        plusKey: PeopleSheet.adultsPlus,
        semanticsLabel: OutingStrings.adults,
        onChanged: enabled ? onAdults : null,
      );

  Widget _children() => StepperField(
        tone: tone,
        filled: stacked,
        raised: stacked,
        label: OutingStrings.children,
        value: children,
        min: 0,
        max: OutingRules.partyMax - adults,
        minusKey: PeopleSheet.childrenMinus,
        plusKey: PeopleSheet.childrenPlus,
        semanticsLabel: OutingStrings.children,
        onChanged: enabled ? onChildren : null,
      );

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (stacked) ...[_adults(), Gap.v(10), _children()] else
          FitOrWrapRow(
            minChildWidth: 140,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [_adults(), _children()],
          ),
          Padding(
            padding: DS.gapInsets(l: 4, t: 8, r: 4, b: 4),
            child: Text(OutingStrings.upTo12, key: PeopleSheet.capKey, style: Ink3D.text(12.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
          ),
        ],
      );
}
