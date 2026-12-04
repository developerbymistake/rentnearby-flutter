import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../../design/tokens/owner_tokens.dart';
import '../../../utils/money_format.dart';

/// The one money block: Booked big, green/amber bar, Received and To collect boxes.
class MoneyBlock extends StatelessWidget {
  const MoneyBlock({
    super.key,
    required this.bookedLabel,
    required this.receivedLabel,
    required this.toCollectLabel,
    required this.hiddenAmount,
    this.booked,
    this.received,
    this.toCollect,
    this.locked = false,
    this.hideMissing = false,
    this.toCollectOpenLabel,
    this.onToCollect,
  });

  final String bookedLabel;
  final String receivedLabel;
  final String toCollectLabel;
  final String hiddenAmount;
  final int? booked;
  final int? received;
  final int? toCollect;

  /// Free look: amounts are hidden and dimmed, the bar is empty, nothing is tappable.
  final bool locked;

  /// A missing amount shows [hiddenAmount] instead of a loading bone.
  final bool hideMissing;

  /// Label used only while To collect opens something.
  final String? toCollectOpenLabel;
  final VoidCallback? onToCollect;

  @override
  Widget build(BuildContext context) {
    final tap = locked ? null : onToCollect;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          child: Row(
            children: [
              Expanded(child: Text(bookedLabel, style: Ink3D.text(13, FontWeight.w600, Ink3D.grey, letterSpacing: 0))),
              Gap.h(10),
              Expanded(flex: 2, child: _amount(booked, 26, DesignColors.brandNavy, Alignment.centerRight)),
            ],
          ),
        ),
        Gap.v(10),
        _Bar(booked: locked ? 0 : booked ?? 0, received: locked ? 0 : received ?? 0, toCollect: locked ? 0 : toCollect ?? 0),
        Gap.v(12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _box(receivedLabel, received, OwnerTokens.moneyGotFill, OwnerTokens.moneyGotText)),
              Gap.h(10),
              Expanded(
                child: _box(
                  tap == null ? toCollectLabel : toCollectOpenLabel ?? toCollectLabel,
                  toCollect,
                  OwnerTokens.moneyDueFill,
                  OwnerTokens.moneyDueText,
                  onTap: tap,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // No LayoutBuilder here: the boxes sit inside IntrinsicHeight.
  Widget _amount(int? value, double size, Color color, Alignment alignment) {
    final text = locked || (value == null && hideMissing) ? hiddenAmount : (value == null ? null : Money.exact(value));
    if (text == null) {
      return Align(alignment: alignment, child: SkeletonBox(width: DS.s(64), height: DS.s(size), radius: DS.radius(6)));
    }
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: Opacity(
        opacity: locked ? Alpha.v55 : Alpha.full,
        child: Text(text, maxLines: 1, style: Ink3D.text(size, FontWeight.w700, color, height: 1.15, letterSpacing: 0)),
      ),
    );
  }

  Widget _box(String label, int? value, Color fill, Color ink, {VoidCallback? onTap}) {
    final box = Container(
      padding: DS.sym(h: 13, v: 11),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: DS.circular(18),
        border: onTap == null ? null : Border.all(color: OwnerTokens.moneyDueBar, width: DS.s(1.5)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(12, FontWeight.w600, ink, letterSpacing: 0)),
          Gap.v(2),
          _amount(value, 19, ink, Alignment.centerLeft),
        ],
      ),
    );
    return Semantics(
      container: true,
      button: onTap != null,
      child: onTap == null ? box : InkWell(borderRadius: DS.circular(18), onTap: onTap, child: box),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.booked, required this.received, required this.toCollect});

  final int booked;
  final int received;
  final int toCollect;

  @override
  Widget build(BuildContext context) {
    final got = booked > 0 && received > 0 ? received : 0;
    final due = booked > 0 && toCollect > 0 ? toCollect : 0;
    final rest = booked - got - due;
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: DS.circular(7),
        child: Container(
          height: DS.s(12),
          color: OwnerTokens.moneyTrack,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (got > 0) Expanded(flex: got, child: const ColoredBox(color: OwnerTokens.moneyGotBar)),
              if (due > 0) Expanded(flex: due, child: const ColoredBox(color: OwnerTokens.moneyDueBar)),
              if (rest > 0 && got + due > 0) Expanded(flex: rest, child: const SizedBox.shrink()),
            ],
          ),
        ),
      ),
    );
  }
}
