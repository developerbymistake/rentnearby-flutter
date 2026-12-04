import 'package:flutter/material.dart';

import '../../../design/design.dart';

// Blue version of showTaxiOwnerDialog for the taxi setup, route and lead pages.
Future<bool?> showTaxiSetupDialog(
  BuildContext context, {
  required String art,
  required String title,
  required String body,
  required String cancelLabel,
  required String confirmLabel,
  bool destructive = false,
  bool barrierDismissible = true,
}) {
  return Dialog3D.show<bool>(
    context,
    barrierDismissible: barrierDismissible,
    builder: (ctx) => Dialog3D(
      tone: ListingTone.indigo,
      art: art,
      title: title,
      body: body,
      secondaryLabel: cancelLabel,
      onSecondary: () => Navigator.of(ctx).pop(false),
      primaryLabel: confirmLabel,
      primaryDanger: destructive,
      tight: true,
      familyCorner: true,
      onPrimary: () => Navigator.of(ctx).pop(true),
    ),
  );
}
