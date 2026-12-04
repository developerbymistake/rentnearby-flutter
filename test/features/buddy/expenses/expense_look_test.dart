import 'dart:io';

import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/buddy/expenses/expense_look.dart';
import 'package:bakhli/features/buddy/expenses/models/expense_models.dart';
import 'package:bakhli/features/buddy/ledger/ledger_look.dart';
import 'package:bakhli/features/buddy/shared/widgets/money_hero.dart';
import 'package:bakhli/features/buddy/viewer/screens/former_share_screen.dart';
import 'package:bakhli/features/buddy/viewer/viewer_look.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// The add/edit expense form files have their own tests and are not scanned here.
const _formFiles = ['expense_sheet.dart', 'expense_form_parts.dart', 'split_editor.dart', 'expense_sheet_controller.dart'];

final _rose = RegExp(r'(BuddyLook|SmallPillKind|ConfirmKind|ExpenseLook|ViewerLook)\.rose');

void main() {
  test('fuel and tickets rows use the fuel pump and the ticket', () {
    expect(ExpenseLook.categoryArt(ExpenseCategory.fuel), 'assets/images/design/travel3d/fuel_pump.png');
    expect(ExpenseLook.categoryArt(ExpenseCategory.tickets), 'assets/images/design/travel3d/ticket.png');
    expect(FormerShareScreen.artOf(ExpenseCategory.fuel), ExpenseLook.fuel);
    expect(FormerShareScreen.artOf(ExpenseCategory.tickets), ExpenseLook.tickets);
    expect(File(ExpenseLook.fuel).existsSync(), isTrue);
    expect(File(ExpenseLook.tickets).existsSync(), isTrue);
  });

  test('expense accents are the primary blue family', () {
    expect(ExpenseLook.accentTint, DesignColors.brandTint);
    expect(ExpenseLook.accentDot, DesignColors.brandRoyal);
    expect(ExpenseLook.roseTint, DesignColors.brandTint);
    expect(ExpenseLook.roseDot, DesignColors.brandRoyal);
    expect(LedgerLook.expenseTint, DesignColors.brandTint);
    expect(ViewerLook.expenseTile, DesignColors.brandTint);
    expect(ViewerLook.shareText, DesignColors.brandNavy);
  });

  testWidgets('the money hero is blue with white figures on see-through cells', (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: MoneyHero(label: 'Spent so far', amount: '₹3,000', cells: [('₹750', 'Your share')]))));
    final gradients = [
      for (final c in t.widgetList<Container>(find.descendant(of: find.byType(MoneyHero), matching: find.byType(Container))))
        if (c.decoration case BoxDecoration(gradient: final LinearGradient g)) g,
    ];
    expect(gradients.single.colors, [DesignColors.brandNavy, DesignColors.brandRoyal]);
    expect(t.widget<Text>(find.text('₹750')).style?.color, DesignColors.onPrimary);
  });

  test('no rose accent is left on the expense, ledger and former share screens', () {
    final files = [
      for (final dir in ['expenses', 'ledger', 'viewer'])
        ...Directory('lib/features/buddy/$dir').listSync(recursive: true).whereType<File>(),
      File('lib/features/buddy/shared/widgets/money_hero.dart'),
      File('lib/features/buddy/shared/widgets/who_pays_row_frame.dart'),
    ];
    final hits = <String>[];
    for (final f in files) {
      final path = f.path.replaceAll(Platform.pathSeparator, '/');
      if (!path.endsWith('.dart') || _formFiles.any((n) => path.endsWith('/$n'))) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (_rose.hasMatch(lines[i])) hits.add('$path:${i + 1}');
      }
    }
    expect(hits, isEmpty, reason: hits.join('\n'));
  });
}
