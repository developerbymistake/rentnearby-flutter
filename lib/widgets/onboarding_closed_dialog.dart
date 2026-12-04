import 'package:flutter/material.dart';
import '../design/design.dart';

class OnboardingClosedDialog {
  const OnboardingClosedDialog._();

  static const String defaultBody = "We can't take new listings in this area right now.";

  static Future<void> show(BuildContext context, {VoidCallback? onChangeRole, String body = defaultBody}) => Dialog3D.show<void>(
        context,
        builder: (ctx) => Dialog3D(
          tone: ListingTone.indigo,
          artInside: true,
          art: ListingArt.worldMap,
          title: 'Not open here yet',
          titleSize: 22,
          body: body,
          stacked: onChangeRole != null,
          primaryLabel: 'OK',
          onPrimary: () => Navigator.of(ctx).pop(),
          secondaryLabel: onChangeRole == null ? null : 'Change role',
          secondaryDanger: true,
          onSecondary: onChangeRole == null
              ? null
              : () {
                  Navigator.of(ctx).pop();
                  onChangeRole();
                },
        ),
      );
}
