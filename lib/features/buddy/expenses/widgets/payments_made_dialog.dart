import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../../shared/buddy_look.dart';
import '../expense_look.dart';
import '../expense_strings.dart';

abstract final class PaymentsMadeDialog {
  static Future<bool> ask(BuildContext context, List<String> names) async {
    final ok = await Dialog3D.show<bool>(
      context,
      builder: (ctx) => Dialog3D(
        tone: BuddyLook.indigo,
        art: ExpenseLook.warning,
        artInside: true,
        titleSize: 22,
        title: ExpenseStrings.paymentsTitle,
        body: ExpenseStrings.paymentsBody(names),
        secondaryLabel: ExpenseStrings.cancel,
        onSecondary: () => Navigator.of(ctx).pop(false),
        primaryLabel: ExpenseStrings.save,
        onPrimary: () => Navigator.of(ctx).pop(true),
      ),
    );
    return ok == true;
  }
}
