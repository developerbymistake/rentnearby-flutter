import 'package:flutter/material.dart';

import '../design/design.dart';

/// Asked when camera or gallery access is blocked for good; true = open the device settings.
Future<bool?> showPhotoPermissionDialog(
  BuildContext context, {
  required String title,
  required String body,
  required String cancelLabel,
  required String confirmLabel,
}) =>
    Dialog3D.show<bool>(
      context,
      builder: (ctx) => Dialog3D(
        tone: ListingTone.indigo,
        artInside: true,
        art: ListingArt.camera,
        title: title,
        titleSize: 22,
        body: body,
        secondaryLabel: cancelLabel,
        onSecondary: () => Navigator.of(ctx).pop(false),
        primaryLabel: confirmLabel,
        onPrimary: () => Navigator.of(ctx).pop(true),
      ),
    );
