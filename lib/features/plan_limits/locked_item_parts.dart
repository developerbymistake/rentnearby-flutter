import 'package:flutter/material.dart';

import '../../design/design.dart';
import '../outings/models/outing_models.dart';
import '../social/shared/social_me_controller.dart';
import 'item_limit_actions.dart';
import 'item_limit_strings.dart';
import 'plan_limit_look.dart';
import 'plan_limit_widgets.dart';

abstract final class LockedParts {
  static ItemLimitActions actions = const DefaultItemLimitActions();

  /// An owner may unlock with Plus only when the lock comes from the plan (not a bounded unlock) and Plus is on sale.
  static bool canUnlock(ItemLockReason? reason) => reason != ItemLockReason.overLimit && (SocialMeController.maybe?.itemLimits.canUpgrade ?? true);
}

/// The action line of a locked card (S7, L6 variant): owner Delete / Unlock with Plus, or only Delete after a bounded unlock;
/// everyone else sees only the neutral Read-only tag.
class LockedCardLine extends StatelessWidget {
  const LockedCardLine({super.key, required this.owner, this.kind = ItemKind.plan, this.lockReason, this.onDelete, this.onUnlock});

  final bool owner;
  final ItemKind kind;
  final ItemLockReason? lockReason;
  final VoidCallback? onDelete;
  final VoidCallback? onUnlock;

  @override
  Widget build(BuildContext context) {
    if (!owner) {
      return Align(
        alignment: Alignment.centerLeft,
        child: Container(
          key: const ValueKey('locked_card_read_only'),
          padding: DS.sym(h: 12, v: 4),
          decoration: BoxDecoration(color: PlanLimitLook.onDark, borderRadius: DS.circular(12)),
          child: Text(ItemLimitStrings.tagReadOnly, style: Ink3D.text(12, FontWeight.w700, Colors.white, letterSpacing: 0)),
        ),
      );
    }
    final unlock = LockedParts.canUnlock(lockReason);
    return Wrap(
      key: const ValueKey('locked_card_actions'),
      spacing: DS.s(8),
      runSpacing: DS.s(8),
      children: [
        PlanCardPill(key: const ValueKey('locked_card_delete'), label: ItemLimitStrings.delete, onTap: onDelete),
        if (unlock) PlanCardPill(key: const ValueKey('locked_card_unlock'), label: ItemLimitStrings.unlockWithPlus, onTap: onUnlock ?? LockedParts.actions.openPlans),
      ],
    );
  }
}

/// The muted locked card of My Trips and the Trips tab (`.lockc2`, frames S7, L6).
class LockedOutingCard extends StatelessWidget {
  const LockedOutingCard({super.key, required this.title, required this.when, required this.kind, this.lockReason, required this.owner, this.onDelete, this.onTap});

  final String title;
  final String when;
  final ItemKind kind;
  final ItemLockReason? lockReason;
  final bool owner;
  final VoidCallback? onDelete;
  final VoidCallback? onTap;

  factory LockedOutingCard.of(Outing o, {required String when, VoidCallback? onDelete, VoidCallback? onTap}) => LockedOutingCard(
        title: o.title,
        when: when,
        kind: o.kind,
        lockReason: o.lockReason,
        owner: o.isOwner,
        onDelete: onDelete,
        onTap: onTap,
      );

  @override
  Widget build(BuildContext context) {
    final overLimit = lockReason == ItemLockReason.overLimit;
    final sub = owner && overLimit ? ItemLimitStrings.deleteToUnlock(kind) : ItemLimitStrings.lockedCard(when);
    final tone = PlanLimitLook.lockedCard;
    return Semantics(
      container: true,
      label: '$title. $sub',
      child: Tap3D(
        onTap: onTap,
        child: Container(
          margin: DS.insets(l: 20, t: 12, r: 20),
          padding: DS.insets(l: 18, t: 14, r: 16, b: 14),
          decoration: BoxDecoration(gradient: tone.gradient, borderRadius: PlanLimitLook.notched(40), boxShadow: PlanLimitLook.lockedShadow),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: ExcludeSemantics(
                      child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(17, FontWeight.w700, Colors.white, letterSpacing: 0)),
                    ),
                  ),
                  Gap.h(8),
                  ExcludeSemantics(child: Icon(Icons.lock_rounded, size: DS.s(22), color: Colors.white)),
                ],
              ),
              Padding(
                padding: DS.insets(t: 3),
                child: ExcludeSemantics(child: Text(sub, style: Ink3D.text(12, FontWeight.w400, Colors.white.withValues(alpha: Alpha.v93), letterSpacing: 0))),
              ),
              Padding(
                padding: DS.insets(t: 10),
                child: LockedCardLine(owner: owner, kind: kind, lockReason: lockReason, onDelete: onDelete),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Top note of a locked or read-only page (L3 owner, L4 everyone else; the member copy has no billing word).
class LockedPageBanner extends StatelessWidget {
  const LockedPageBanner({super.key, required this.outing});

  final Outing outing;

  static bool shows(Outing o) => o.isOwner ? o.isLocked : o.isReadOnly && o.status != OutingStatus.completed;

  @override
  Widget build(BuildContext context) {
    if (!shows(outing)) return const SizedBox.shrink();
    final k = outing.kind;
    if (!outing.isOwner) {
      return PlanNoteBox(key: const ValueKey('locked_page_member'), text: ItemLimitStrings.readOnlyPage(k), tone: PlanNoteTone.amber, icon: NoteIcon.info);
    }
    final over = outing.lockReason == ItemLockReason.overLimit;
    return PlanNoteBox(
      key: const ValueKey('locked_page_owner'),
      text: over ? ItemLimitStrings.lockedPageOverLimit(k) : ItemLimitStrings.lockedPage(k),
      tone: PlanNoteTone.red,
      icon: NoteIcon.lock,
    );
  }
}

/// The two buttons under a locked page for its owner (`.lkbtns`, L3): Delete and Unlock with Plus.
class LockedPageActions extends StatelessWidget {
  const LockedPageActions({super.key, required this.outing, this.onDeleted, this.padding});

  final Outing outing;
  final VoidCallback? onDeleted;
  final EdgeInsetsGeometry? padding;

  // Unscaled sizes: GradientPillButton applies the DS scale itself.
  static const double _pillHeight = 50;
  static const double _pillFont = 15;

  @override
  Widget build(BuildContext context) {
    if (!outing.isOwner || !outing.isLocked) return const SizedBox.shrink();
    final unlock = LockedParts.canUnlock(outing.lockReason);
    final delete = Tap3D(
      key: const ValueKey('locked_page_delete'),
      onTap: () async {
        final done = await LockedParts.actions.deleteItem(context, outing.tripId, outing.kind);
        if (done) onDeleted?.call();
      },
      label: ItemLimitStrings.delete,
      exclude: true,
      child: Container(
        constraints: BoxConstraints(minHeight: DS.s(50)),
        alignment: Alignment.center,
        padding: DS.sym(h: 12, v: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: DS.circular(25),
          border: Border.all(color: PlanLimitLook.deleteRing, width: DS.s(2)),
        ),
        child: Text(ItemLimitStrings.delete, textAlign: TextAlign.center, style: Ink3D.text(15, FontWeight.w700, PlanLimitLook.deleteInk, letterSpacing: 0)),
      ),
    );
    return Padding(
      padding: padding ?? DS.insets(l: 20, t: 14, r: 20),
      child: FitOrWrapRow(
        minChildWidth: 130,
        spacing: 10,
        children: [
          delete,
          if (unlock)
            GradientPillButton(
              key: const ValueKey('locked_page_unlock'),
              tone: PlanLimitLook.action,
              label: ItemLimitStrings.unlockWithPlus,
              height: _pillHeight,
              fontSize: _pillFont,
              onTap: LockedParts.actions.openPlans,
            ),
        ],
      ),
    );
  }
}

/// Bottom bar of a locked plan chat (L5): history stays readable, sending is off. The owner of a plan-locked item may subscribe again.
class LockedChatBar extends StatelessWidget {
  const LockedChatBar({super.key, required this.owner, this.lockReason});

  final bool owner;
  final ItemLockReason? lockReason;

  @override
  Widget build(BuildContext context) {
    final again = owner && LockedParts.canUnlock(lockReason);
    return Container(
      key: const ValueKey('locked_chat_bar'),
      margin: DS.insets(l: 16, r: 16, b: 16),
      padding: DS.insets(l: 16, t: 12, r: 16, b: 12),
      decoration: BoxDecoration(color: PlanLimitLook.greyFill, borderRadius: DS.circular(18)),
      child: Row(
        children: [
          ExcludeSemantics(child: Icon(Icons.lock_rounded, size: DS.s(18), color: PlanLimitLook.greyInk)),
          Gap.h(10),
          Expanded(child: Text(ItemLimitStrings.chatReadOnly, style: Ink3D.text(14, FontWeight.w400, PlanLimitLook.greyInk, letterSpacing: 0))),
          if (again) ...[
            Gap.h(8),
            PlanTextAction(key: const ValueKey('locked_chat_subscribe'), label: ItemLimitStrings.subscribeAgain, onTap: LockedParts.actions.openPlans),
          ],
        ],
      ),
    );
  }
}
