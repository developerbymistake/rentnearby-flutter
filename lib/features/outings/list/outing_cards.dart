import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../models/outing_models.dart';
import '../outing_look.dart';
import '../outing_strings.dart';
import '../page/page_seams.dart';
import 'my_outing_card.dart';
import 'outing_cover_card.dart';
import 'outing_delete_flow.dart';
import 'outing_format.dart';

/// Which kind of list card this is (trip, event, rough plan, muted Past card).
enum OutingCardLook { trip, event, plain, past }

/// One card of the Plans / Events hub, My Trips (`photo`) and the compact row (0b). Grows with the text; locked owner
/// cards carry the APP-6 locked line under the card.
class OutingListCard extends StatelessWidget {
  const OutingListCard({super.key, required this.outing, required this.onTap, this.compact = false, this.photo = false});

  final Outing outing;
  final VoidCallback onTap;
  final bool compact;

  /// The photo card of My Trips / My Events.
  final bool photo;

  static OutingCardLook lookOf(Outing o) {
    if (o.isCompleted) return OutingCardLook.past;
    if (o.isEvent) return OutingCardLook.event;
    if (o.isRide) return OutingCardLook.trip;
    return o.when is OutingExact ? OutingCardLook.trip : OutingCardLook.plain;
  }

  static List<String> chipsOf(Outing o) {
    if (o.isCompleted) return [OutingStrings.wordCap(o.kind), OutingStrings.tagEnded];
    return [
      OutingStrings.wordCap(o.kind),
      if (o.myState == OutingMyState.requested)
        OutingStrings.requestPending
      else if (o.when is! OutingRough)
        OutingStrings.visibilityTag(o.visibility),
      if (o.joinGender != JoinGender.anyone) OutingStrings.whoLine(o.joinGender),
      OutingStrings.going(o.goingCount),
    ];
  }

  /// A locked owner card (S7) is the APP-6 locked card in full lists; elsewhere the locked line sits under the card.
  bool get _lockedFull => outing.isLocked && !compact;

  /// Full lists add no side padding around a locked card: the APP-6 card carries its own margin.
  static bool ownsMargin(Outing o, {bool compact = false}) => o.isLocked && !compact;

  @override
  Widget build(BuildContext context) {
    final look = lookOf(outing);
    final line = OutingFormat.cardLine(outing);
    void delete() => OutingDeleteFlow.run(context, outing);
    if (_lockedFull) return RepaintBoundary(child: PageSeams.lockedCard(outing, OutingFormat.when(outing.when), onDelete: delete, onTap: onTap));
    final Widget card;
    if (photo) {
      final full = MyOutingCard(outing: outing);
      card = look == OutingCardLook.past ? Opacity(opacity: 0.85, child: full) : full;
    } else if (compact) {
      card = _Compact(outing: outing, look: look, line: line);
    } else {
      final cover = HubOutingCard(outing: outing);
      card = look == OutingCardLook.past ? Opacity(opacity: 0.85, child: cover) : cover;
    }
    final body = Semantics(
      button: true,
      label: '${outing.title}. $line',
      excludeSemantics: true,
      child: Tap3D(onTap: onTap, child: card),
    );
    final line2 = outing.isLocked || (outing.isReadOnly && !outing.isCompleted);
    if (!line2) return RepaintBoundary(child: body);
    return RepaintBoundary(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [body, Gap.v(6), PageSeams.lockedCardLine(outing, onDelete: outing.isOwner ? delete : null)],
      ),
    );
  }
}

/// Trips tab row (0b): same colours, no art, no chips.
class _Compact extends StatelessWidget {
  const _Compact({required this.outing, required this.look, required this.line});

  final Outing outing;
  final OutingCardLook look;
  final String line;

  @override
  Widget build(BuildContext context) {
    final tone = look == OutingCardLook.event ? OutingLook.event : OutingLook.plan;
    final filled = look == OutingCardLook.trip || look == OutingCardLook.event;
    final ink = filled ? Colors.white : Ink3D.title;
    final sub = filled ? Colors.white : Ink3D.grey;
    return Container(
      padding: DS.sym(h: 16, v: 10),
      decoration: BoxDecoration(
        gradient: filled ? tone.gradient : null,
        color: filled ? null : Colors.white,
        borderRadius: OutingLook.cardRadius(notch: OutingLook.plainCardNotch),
        boxShadow: filled
            ? DS.shadows([BoxShadow(color: tone.g2.withValues(alpha: Alpha.v28), offset: const Offset(0, 8), blurRadius: 16)])
            : FlowLook.input(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(outing.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(18, FontWeight.w700, ink, letterSpacing: 0)),
          Gap.v(2),
          Text(line, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(13, FontWeight.w400, sub, letterSpacing: 0)),
        ],
      ),
    );
  }
}
