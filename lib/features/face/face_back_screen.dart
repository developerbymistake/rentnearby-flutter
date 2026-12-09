import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../design/design.dart';
import '../outings/outing_nav.dart';
import 'face_gate_strings.dart';

/// Frame gate_07: shown once when the tick arrives while the traveller was stopped by the gate; one button returns to the action.
class FaceBackToActionScreen extends StatelessWidget {
  const FaceBackToActionScreen({super.key, required this.reason});

  final FaceGateReason reason;

  static const Key buttonKey = ValueKey('face_back_to_action');

  Future<void> _continue() async {
    Get.back<void>();
    final kind = reason.createKind;
    if (kind != null) await OutingNav.openCreate<void>(kind);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: DesignColors.scaffold,
    body: SafeArea(
      child: Padding(
        padding: DS.sym(h: 20, v: 16),
        child: Column(
          children: [
            const Spacer(),
            ExcludeSemantics(child: Art3D(asset: ListingArt.shield, size: 120)),
            Gap.v(20),
            Text(
              FaceGateStrings.verifiedTitle,
              textAlign: TextAlign.center,
              style: Ink3D.text(
                22,
                FontWeight.w700,
                Ink3D.title,
                letterSpacing: 0,
              ),
            ),
            Gap.v(8),
            Text(
              FaceGateStrings.verifiedBody,
              textAlign: TextAlign.center,
              style: Ink3D.text(
                15,
                FontWeight.w400,
                Ink3D.copy,
                height: 1.5,
                letterSpacing: 0,
              ),
            ),
            const Spacer(),
            GradientPillButton(
              key: buttonKey,
              tone: ListingTone.indigo,
              label: FaceGateStrings.verifiedButton(reason),
              onTap: _continue,
            ),
          ],
        ),
      ),
    ),
  );
}
