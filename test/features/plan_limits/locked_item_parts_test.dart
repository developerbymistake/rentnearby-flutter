import 'package:bakhli/features/outings/data/outing_errors.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/plan_limits/item_limit_models.dart';
import 'package:bakhli/features/plan_limits/item_limit_strings.dart';
import 'package:bakhli/features/plan_limits/locked_item_parts.dart';
import 'package:bakhli/features/plan_limits/locked_items_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../support/buddy_render.dart';
import '../../support/five_sizes.dart';
import 'plan_limits_kit.dart';

Outing _card(String name) => Outing.parse(sample(name));

Iterable<String> _texts(WidgetTester t) => t.widgetList<Text>(find.byType(Text)).map((w) => w.data ?? w.textSpan?.toPlainText() ?? '');

void main() {
  useBuddyRenderScale();

  late RecordingActions actions;

  setUp(() {
    actions = RecordingActions();
    LockedParts.actions = actions;
    LockedItemsSheet.actions = actions;
  });

  tearDown(() {
    LockedParts.actions = RecordingActions();
    Get.reset();
  });

  Widget page(List<Widget> children) => Scaffold(body: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)));

  group('S7 / L6 locked card', () {
    testSevenSizes('owner: Delete and Unlock with Plus, muted card, lock icon', () {
      installMe(seekerLimits(state: 'Ended', plansLocked: 3));
      return page([LockedOutingCard.of(_card('outing_card_owner_locked.json'), when: 'Dec 12 – Dec 14', onDelete: () => actions.calls.add('delete'))]);
    }, check: (t, size, scale) async {
      expect(find.text('Nainital with friends'), findsOneWidget);
      expect(find.text(ItemLimitStrings.lockedCard('Dec 12 – Dec 14')), findsOneWidget);
      expect(find.byKey(const ValueKey('locked_card_delete')), findsOneWidget);
      expect(find.byKey(const ValueKey('locked_card_unlock')), findsOneWidget);
    });

    for (final size in const [Size(320, 640), Size(392, 800)]) {
      testWidgets('V2-SUB-03: S7 / L6 Delete and Unlock with Plus are two small pills side by side (${sizeLabel(size)})', (t) async {
        installMe(seekerLimits(state: 'Ended', plansLocked: 3));
        await pumpAt(t, page([LockedOutingCard.of(_card('outing_card_owner_locked.json'), when: 'x')]), size: size);
        final del = t.getRect(find.byKey(const ValueKey('locked_card_delete')));
        final unlock = t.getRect(find.byKey(const ValueKey('locked_card_unlock')));
        expect(del.center.dy, closeTo(unlock.center.dy, 0.5), reason: 'one row');
        expect(unlock.left, greaterThan(del.right), reason: 'Unlock beside Delete');
        expect(del.width + unlock.width, lessThan(size.width / 1.5), reason: 'pills hug their text');
      });
    }

    testWidgets('the two actions route: Delete to the caller, Unlock to Plans & Billing', (t) async {
      installMe(seekerLimits(state: 'Ended', plansLocked: 3));
      await pumpAt(t, page([LockedOutingCard.of(_card('outing_card_owner_locked.json'), when: 'x', onDelete: () => actions.calls.add('delete'))]));
      await t.tap(find.byKey(const ValueKey('locked_card_delete')));
      await t.tap(find.byKey(const ValueKey('locked_card_unlock')));
      await settle(t);
      expect(actions.calls, ['delete', 'plans']);
    });

    testWidgets('after a bounded unlock: "Delete a plan to unlock this one" and only Delete', (t) async {
      installMe(seekerLimits(state: 'Plus'));
      await pumpAt(t, page([LockedOutingCard.of(_card('outing_card_owner_over_limit.json'), when: 'x')]));
      expect(find.text(ItemLimitStrings.deleteToUnlock(ItemKind.plan)), findsOneWidget);
      expect(find.byKey(const ValueKey('locked_card_unlock')), findsNothing);
      expect(find.byKey(const ValueKey('locked_card_delete')), findsOneWidget);
    });

    testWidgets('a member sees Read-only, never a billing word', (t) async {
      await pumpAt(t, page([const LockedCardLine(owner: false)]));
      expect(find.byKey(const ValueKey('locked_card_read_only')), findsOneWidget);
      for (final s in _texts(t)) {
        for (final w in billingWords) {
          expect(s.contains(w), isFalse, reason: s);
        }
      }
    });

    testWidgets('no Plus on sale: no Unlock button', (t) async {
      installMe(seekerLimits(state: 'Ended', canUpgrade: false));
      await pumpAt(t, page([const LockedCardLine(owner: true)]));
      expect(find.byKey(const ValueKey('locked_card_unlock')), findsNothing);
    });
  });

  group('L3 / L4 page banner and buttons', () {
    testSevenSizes('owner: red note, Delete and Unlock with Plus', () {
      installMe(seekerLimits(state: 'Ended', plansLocked: 1));
      final o = _card('outing_card_owner_locked.json');
      return page([LockedPageBanner(outing: o), LockedPageActions(outing: o)]);
    }, check: (t, size, scale) async {
      expect(find.text(ItemLimitStrings.lockedPage(ItemKind.plan)), findsOneWidget);
      expect(find.byKey(const ValueKey('locked_page_delete')), findsOneWidget);
      expect(find.byKey(const ValueKey('locked_page_unlock')), findsOneWidget);
    });

    testWidgets('owner Delete runs the delete seam; Unlock opens Plans & Billing', (t) async {
      installMe(seekerLimits(state: 'Ended', plansLocked: 1));
      final o = _card('outing_card_owner_locked.json');
      var deleted = 0;
      await pumpAt(t, page([LockedPageActions(outing: o, onDeleted: () => deleted++)]));
      await t.tap(find.byKey(const ValueKey('locked_page_delete')));
      await settle(t);
      await t.tap(find.byKey(const ValueKey('locked_page_unlock')));
      await settle(t);
      expect(actions.calls, ['delete:${o.tripId}', 'plans']);
      expect(deleted, 1);
    });

    testWidgets('member: neutral note, no buttons, no billing word', (t) async {
      final o = _card('outing_card_visitor_read_only.json');
      await pumpAt(t, page([LockedPageBanner(outing: o), LockedPageActions(outing: o)]));
      expect(find.byKey(const ValueKey('locked_page_member')), findsOneWidget);
      expect(find.text(ItemLimitStrings.readOnlyPage(o.kind)), findsOneWidget);
      expect(find.byKey(const ValueKey('locked_page_delete')), findsNothing);
      for (final s in _texts(t)) {
        for (final w in billingWords) {
          expect(s.contains(w), isFalse, reason: s);
        }
      }
    });

    testWidgets('an open outing shows nothing', (t) async {
      final j = sample('outing_card_owner_locked.json')..['locked'] = false;
      final o = Outing.parse(j);
      await pumpAt(t, page([LockedPageBanner(outing: o), LockedPageActions(outing: o)]));
      expect(find.byKey(const ValueKey('locked_page_owner')), findsNothing);
      expect(find.byKey(const ValueKey('locked_page_delete')), findsNothing);
    });
  });

  group('L5 chat bar', () {
    testSevenSizes('owner of a plan-locked item may subscribe again', () {
      installMe(seekerLimits(state: 'Ended', plansLocked: 1));
      return const Scaffold(body: Align(alignment: Alignment.bottomCenter, child: LockedChatBar(owner: true)));
    }, check: (t, size, scale) async {
      expect(find.text(ItemLimitStrings.chatReadOnly), findsOneWidget);
      expect(find.byKey(const ValueKey('locked_chat_subscribe')), findsOneWidget);
    });

    testWidgets('members get the bar without the button', (t) async {
      await pumpAt(t, const Scaffold(body: Align(alignment: Alignment.bottomCenter, child: LockedChatBar(owner: false))));
      expect(find.text(ItemLimitStrings.chatReadOnly), findsOneWidget);
      expect(find.byKey(const ValueKey('locked_chat_subscribe')), findsNothing);
    });
  });

  group('L7 locked items sheet', () {
    setUp(() => LockedItemsSheet.load = () async => OutingOk(LockedItems.fromJson(sample('locked_items.json'))));
    tearDown(() => LockedItemsSheet.load = () async => const OutingOk(LockedItems()));

    testSevenSizes('rows with Delete and Subscribe to unlock all', () {
      installMe(seekerLimits(state: 'Ended', plansLocked: 1, eventsLocked: 1));
      return opener(LockedItemsSheet.show);
    }, check: (t, size, scale) async {
      await openIt(t);
      expect(find.byKey(const ValueKey('locked_sheet_rows')), findsOneWidget);
      expect(find.text('Old plan'), findsOneWidget);
      expect(find.text(ItemLimitStrings.rowLine(ItemKind.plan, '12 – 14 Dec')), findsOneWidget);
      expect(find.text(ItemLimitStrings.deleteToUnlock(ItemKind.event)), findsOneWidget);
      expect(find.byKey(const ValueKey('locked_sheet_subscribe')), findsOneWidget);
    });

    testWidgets('Delete removes the row; the last delete closes the sheet', (t) async {
      installMe(seekerLimits(state: 'Ended', plansLocked: 1, eventsLocked: 1));
      await pumpAt(t, opener(LockedItemsSheet.show));
      await openIt(t);
      await t.tap(find.byKey(const ValueKey('locked_row_delete_aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa')));
      await settle(t);
      expect(find.text('Old plan'), findsNothing);
      await t.tap(find.byKey(const ValueKey('locked_row_delete_bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb')));
      await settle(t);
      expect(find.byKey(const ValueKey('locked_sheet_rows')), findsNothing);
      expect(actions.calls, ['delete:aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'delete:bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb']);
    });

    testWidgets('load error shows Retry; Retry loads again', (t) async {
      var calls = 0;
      LockedItemsSheet.load = () async {
        calls++;
        return calls == 1 ? const OutingErr<LockedItems>(OutingOffline()) : OutingOk(LockedItems.fromJson(sample('locked_items.json')));
      };
      installMe(seekerLimits(state: 'Ended', plansLocked: 1));
      await pumpAt(t, opener(LockedItemsSheet.show));
      await openIt(t);
      expect(find.text(ItemLimitStrings.lockedLoadFailed), findsOneWidget);
      await t.tap(find.text(ItemLimitStrings.retry));
      await settle(t);
      expect(find.byKey(const ValueKey('locked_sheet_rows')), findsOneWidget);
    });

    testWidgets('empty list says nothing is locked', (t) async {
      LockedItemsSheet.load = () async => const OutingOk(LockedItems());
      installMe(seekerLimits());
      await pumpAt(t, opener(LockedItemsSheet.show));
      await openIt(t);
      expect(find.text(ItemLimitStrings.nothingLocked), findsOneWidget);
    });
  });
}
