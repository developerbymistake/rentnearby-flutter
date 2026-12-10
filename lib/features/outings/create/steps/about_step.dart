import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../design/design.dart';
import '../../controllers/outing_create_controller.dart';
import '../../outing_look.dart';
import '../../outing_rules.dart';
import '../../outing_strings.dart';
import '../create_strings.dart';
import 'name_step.dart';

/// Last step of every kind: name and About, both required.
class AboutStep extends StatefulWidget {
  const AboutStep({super.key, required this.c});

  final OutingCreateController c;

  static const Key fieldKey = ValueKey('about_field');

  @override
  State<AboutStep> createState() => _AboutStepState();
}

class _AboutStepState extends State<AboutStep> {
  final _nameFocus = FocusNode();
  final _focus = FocusNode();

  OutingCreateController get c => widget.c;

  @override
  void initState() {
    super.initState();
    _nameFocus.addListener(_onNameFocus);
    _focus.addListener(() {
      if (!_focus.hasFocus) c.commitText();
    });
  }

  @override
  void dispose() {
    _nameFocus.removeListener(_onNameFocus);
    _nameFocus.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onNameFocus() {
    if (!_nameFocus.hasFocus) {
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
    final k = c.kind;
    final tone = OutingLook.tone(k);
    return FlowBody(
      children: [
        FieldLabel(CreateStrings.nameLabel(k), requiredMark: true, first: true),
        Obx(() => BigInputField(
              fieldKey: NameStep.fieldKey,
              controller: c.nameText,
              focusNode: _nameFocus,
              tone: tone,
              leadingIcon: Icons.flag_rounded,
              maxLength: OutingRules.titleMax,
              onSubmitted: (_) => _focus.requestFocus(),
              errorText: c.fieldError.value == OutingStepId.name ? c.fieldErrorLine : null,
            )),
        FieldLabel(CreateStrings.aboutLabel(k), requiredMark: true),
        Obx(() => BigInputField(
              fieldKey: AboutStep.fieldKey,
              controller: c.aboutText,
              focusNode: _focus,
              tone: tone,
              multiline: true,
              maxLength: OutingRules.aboutMax,
              errorText: c.fieldError.value == OutingStepId.about ? c.fieldErrorLine : null,
            )),
      ],
    );
  }
}

class AboutFooter extends StatelessWidget {
  const AboutFooter({super.key, required this.c, required this.onCreate});

  final OutingCreateController c;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) => Obx(() {
        final busy = c.busy.value;
        return ListenableBuilder(
          listenable: Listenable.merge([c.nameText, c.aboutText]),
          builder: (_, _) => FlowCta(
            label: OutingStrings.createCta(c.kind),
            tone: OutingLook.tone(c.kind),
            loading: busy,
            onNext: !busy && OutingCreateController.titleValid(c.nameText.text) && OutingCreateController.aboutValid(c.aboutText.text) ? onCreate : null,
          ),
        );
      });
}
