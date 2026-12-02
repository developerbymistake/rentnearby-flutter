import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../design/design.dart';
import '../../controllers/outing_create_controller.dart';
import '../../outing_look.dart';
import '../../outing_rules.dart';
import '../../outing_strings.dart';

/// Frames 2 / E3: big name field (the text lives only in the controller), three tips that hide while typing (rule 4).
class NameStep extends StatefulWidget {
  const NameStep({super.key, required this.c});

  final OutingCreateController c;

  static const Key fieldKey = ValueKey('name_field');
  static const Key tipsKey = ValueKey('name_tips');

  @override
  State<NameStep> createState() => _NameStepState();
}

class _NameStepState extends State<NameStep> {
  final _focus = FocusNode();

  OutingCreateController get c => widget.c;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    _focus.dispose();
    super.dispose();
  }

  // A suggested name is selected on focus so one keystroke replaces it; blur commits the text.
  void _onFocus() {
    if (!_focus.hasFocus) {
      c.commitText();
      return;
    }
    final d = c.draft.value;
    final t = c.nameText;
    if (!d.titleEdited && t.text.isNotEmpty && t.text == d.autoTitle) {
      t.selection = TextSelection(baseOffset: 0, extentOffset: t.text.length);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tone = OutingLook.tone(c.kind);
    final typing = FlowKeyboard.isOpen(context);
    return FlowBody(
      children: [
        Obx(() => BigInputField(
              fieldKey: NameStep.fieldKey,
              controller: c.nameText,
              focusNode: _focus,
              tone: tone,
              leadingIcon: Icons.flag_rounded,
              maxLength: OutingRules.titleMax,
              action: TextInputAction.done,
              onSubmitted: (v) {
                if (OutingCreateController.titleValid(v)) c.next();
              },
              errorText: c.fieldError.value == OutingStepId.name ? OutingStrings.textNotAllowed : null,
            )),
        if (!typing)
          Column(
            key: NameStep.tipsKey,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const TipsTitle(OutingStrings.namingTips),
              TipRow(text: OutingStrings.tipShort(c.kind), icon: Icons.lightbulb_outline_rounded, tone: tone),
              TipRow(text: OutingStrings.tipPlace, icon: Icons.place_outlined, tone: tone),
              TipRow(text: OutingStrings.tipFun, icon: Icons.sentiment_satisfied_alt_rounded, tone: tone),
            ],
          ),
      ],
    );
  }
}
