import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../../controllers/outing_create_controller.dart';
import '../../models/outing_models.dart';
import '../../outing_look.dart';
import '../../outing_rules.dart';
import '../../outing_strings.dart';

/// Frames 5 / E5: the glossy circle and the 1-11 slider (the owner is not counted); the value commits on drag end.
class SizeStep extends StatelessWidget {
  const SizeStep({super.key, required this.c});

  final OutingCreateController c;

  @override
  Widget build(BuildContext context) {
    final tone = OutingLook.tone(c.kind);
    return FlowBody(
      top: 58,
      children: [
        Center(
          child: GlossyCountSlider(
            value: c.draft.value.seats,
            min: OutingRules.seatsMin,
            max: OutingRules.seatsMax,
            tone: tone,
            unitLabel: OutingStrings.people,
            onChanged: (_) {},
            onChangeEnd: c.setSeats,
          ),
        ),
        if (c.kind == OutingKind.plan) ...[Gap.v(30), InfoNote(text: OutingStrings.seatsInfo, tone: tone)],
      ],
    );
  }
}
