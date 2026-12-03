import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../trip/widgets/hub/hub_art.dart';
import '../models/outing_models.dart';
import '../outing_look.dart';
import '../outing_strings.dart';
import '../page/page_seams.dart';
import 'my_outing_card.dart';
import 'outing_delete_flow.dart';
import 'outing_format.dart';

/// Which look a list card takes (mock `.tcard.pop`, `.evcard`, `.tcard.pl`, muted Past card, the compact 0b row).
enum OutingCardLook { trip, event, plain, past }

/// One card of My Trips (frames 15, E14, 15b) and of the Trips tab (0b, `compact`). Grows with the text; locked owner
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
    } else {
      card = compact ? _Compact(outing: outing, look: look, line: line) : _Full(outing: outing, look: look, line: line);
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

class _Full extends StatelessWidget {
  const _Full({required this.outing, required this.look, required this.line});

  final Outing outing;
  final OutingCardLook look;
  final String line;

  @override
  Widget build(BuildContext context) => switch (look) {
        OutingCardLook.trip => _ArtCard(outing: outing, line: line, tone: OutingLook.plan, art: HubArt.travelingCouple, titleSize: 18, lineSize: 13, chipSize: 11),
        OutingCardLook.event => _ArtCard(outing: outing, line: line, tone: OutingLook.event, art: ListingArt.ferrisWheel, titleSize: 17, lineSize: 12, chipSize: 10.5),
        OutingCardLook.plain => _PlainCard(outing: outing, line: line),
        OutingCardLook.past => Opacity(opacity: 0.85, child: _PlainCard(outing: outing, line: line)),
      };
}

/// Gradient card with the 3D art popping out on the left (mock `.tcard.pop` / `.evcard`).
class _ArtCard extends StatelessWidget {
  const _ArtCard({
    required this.outing,
    required this.line,
    required this.tone,
    required this.art,
    required this.titleSize,
    required this.lineSize,
    required this.chipSize,
  });

  final Outing outing;
  final String line;
  final ListingTone tone;
  final String art;
  final double titleSize;
  final double lineSize;
  final double chipSize;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: DS.s(28)),
        child: Stack(
          fit: StackFit.passthrough,
          clipBehavior: Clip.none,
          children: [
            Container(
              constraints: BoxConstraints(minHeight: DS.s(112)),
              padding: DS.insets(l: 120, t: 16, r: 18, b: 16),
              decoration: BoxDecoration(
                gradient: tone.gradient,
                borderRadius: OutingLook.cardRadius(),
                boxShadow: DS.shadows([BoxShadow(color: tone.g2.withValues(alpha: Alpha.v28), offset: const Offset(0, 8), blurRadius: 16)]),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(outing.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(titleSize, FontWeight.w700, Colors.white, letterSpacing: 0)),
                  Gap.v(3),
                  Text(line, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(lineSize, FontWeight.w400, Colors.white, letterSpacing: 0)),
                  Gap.v(8),
                  _Chips(labels: OutingListCard.chipsOf(outing), fill: Colors.white.withValues(alpha: Alpha.v26), ink: Colors.white, size: chipSize),
                ],
              ),
            ),
            Positioned(
              left: DS.s(6),
              top: DS.s(-28),
              child: ExcludeSemantics(
                child: Art3D(asset: art, size: 102, halo: 96, haloColor: Colors.white.withValues(alpha: Alpha.v22), shadowOffset: const Offset(4, 6), shadowBlur: 5, shadowAlpha: 0.28),
              ),
            ),
          ],
        ),
      );
}

/// White card for rough plans and the Past tab (mock `.tcard.pl`).
class _PlainCard extends StatelessWidget {
  const _PlainCard({required this.outing, required this.line});

  final Outing outing;
  final String line;

  @override
  Widget build(BuildContext context) => Container(
        padding: DS.sym(h: 18, v: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: OutingLook.cardRadius(notch: OutingLook.plainCardNotch),
          boxShadow: FlowLook.input(),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(outing.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(18, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
            Gap.v(3),
            Text(line, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(13, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
            Gap.v(10),
            _Chips(labels: OutingListCard.chipsOf(outing), fill: OutingLook.tagFill(OutingKind.plan), ink: OutingLook.tagInk(OutingKind.plan), size: 11),
          ],
        ),
      );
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

class _Chips extends StatelessWidget {
  const _Chips({required this.labels, required this.fill, required this.ink, required this.size});

  final List<String> labels;
  final Color fill;
  final Color ink;
  final double size;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: DS.gh(6),
        runSpacing: DS.gv(6),
        children: [
          for (final l in labels)
            Container(
              padding: DS.sym(h: 10, v: 3),
              decoration: BoxDecoration(color: fill, borderRadius: DS.circular(12)),
              child: Text(l, maxLines: 1, style: Ink3D.text(size, FontWeight.w600, ink, letterSpacing: 0)),
            ),
        ],
      );
}
