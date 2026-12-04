import 'package:flutter/material.dart';

import '../../owner_core/plan/gate_keys.dart';
import '../../owner_core/plan/plan_gate.dart';
import '../../owner_core/strings/owner_shared_strings.dart';
import '../../owner_core/ui/owner_ui.dart';

class TaxiSeePlus extends StatelessWidget {
  const TaxiSeePlus({super.key, this.full = false});

  final bool full;

  @override
  Widget build(BuildContext context) {
    if (!PlanGate.canUpgrade) return const SizedBox.shrink();
    return KeyedSubtree(
      key: GateKeys.seePlus,
      child: OwnerButton(label: OwnerSharedStrings.seePlus, kind: OwnerButtonKind.gold, full: full, onTap: PlanGate.seePlus),
    );
  }
}
