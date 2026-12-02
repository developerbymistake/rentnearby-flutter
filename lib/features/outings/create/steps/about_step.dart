import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../design/design.dart';
import '../../controllers/outing_create_controller.dart';
import '../../models/outing_models.dart';
import '../../outing_look.dart';
import '../../outing_rules.dart';
import '../../outing_strings.dart';

/// Frames 8 / E8 (the post wizard About step): the About is pre-written from the answers and only edited here.
class AboutStep extends StatefulWidget {
  const AboutStep({super.key, required this.c});

  final OutingCreateController c;

  static const Key fieldKey = ValueKey('about_field');

  /// Write lines exist on the plan About only (E8 draws none).
  static bool hasChips(OutingKind k) => k == OutingKind.plan;

  @override
  State<AboutStep> createState() => _AboutStepState();
}

class _AboutStepState extends State<AboutStep> {
  final _focus = FocusNode();

  OutingCreateController get c => widget.c;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) c.commitText();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = c.kind;
    final tone = OutingLook.tone(k);
    return FlowBody(
      children: [
        Obx(() => BigInputField(
              fieldKey: AboutStep.fieldKey,
              controller: c.aboutText,
              focusNode: _focus,
              tone: tone,
              multiline: true,
              maxLength: OutingRules.aboutMax,
              errorText: c.fieldError.value == OutingStepId.about ? OutingStrings.textNotAllowed : null,
            )),
        if (AboutStep.hasChips(k)) ...[
          Padding(padding: DS.gapInsets(t: 16), child: const FieldLabel(OutingStrings.whatToWrite, first: true)),
          Padding(
            padding: DS.insets(l: 8, r: 8),
            child: Text(OutingStrings.tapToAdd(k), style: Ink3D.text(12.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
          ),
        ],
      ],
    );
  }
}

/// Dock of the About step: the write lines as ONE horizontal row pinned above the create button (keyboard rule 4).
class AboutFooter extends StatelessWidget {
  const AboutFooter({super.key, required this.c, required this.onCreate});

  final OutingCreateController c;
  final VoidCallback onCreate;

  static const Key chipsKey = ValueKey('about_chips');

  /// Room above the keyboard under which the chips row steps aside so the field keeps its caret visible (320x568, text 1.3).
  static const double chipsMinRoom = 360;
  static Key chipKey(int i) => ValueKey('about_chip_$i');

  @override
  Widget build(BuildContext context) {
    final k = c.kind;
    final tone = OutingLook.tone(k);
    final mq = MediaQuery.of(context);
    final room = mq.size.height - mq.viewInsets.bottom;
    final fits = mq.viewInsets.bottom == 0 || room >= DS.s(chipsMinRoom);
    return Obx(() {
      final used = c.draft.value.usedChips;
      final chips = [
        for (var i = 0; i < OutingStrings.writeChips.length; i++)
          if (!used.contains(OutingStrings.writeChips[i])) (i, OutingStrings.writeChips[i]),
      ];
      final busy = c.busy.value;
      return ValueListenableBuilder<TextEditingValue>(
        valueListenable: c.aboutText,
        builder: (_, v, _) => FlowCta(
          label: OutingStrings.createCta(k),
          tone: tone,
          loading: busy,
          onNext: !busy && v.text.trim().length <= OutingRules.aboutMax ? onCreate : null,
          above: !AboutStep.hasChips(k) || chips.isEmpty || !fits
              ? null
              : SingleChildScrollView(
                  key: chipsKey,
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  child: Row(
                    children: [
                      for (var j = 0; j < chips.length; j++) ...[
                        if (j > 0) Gap.h(8),
                        ChoicePill(key: chipKey(chips[j].$1), tone: tone, label: chips[j].$2, selected: false, onTap: () => c.insertChip(chips[j].$2)),
                      ],
                    ],
                  ),
                ),
        ),
      );
    });
  }
}
