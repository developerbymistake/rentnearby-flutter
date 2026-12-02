import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../../design/design.dart';
import '../models/outing_places.dart';
import '../page/outing_page_strings.dart';

/// One numbered place (mock `.row2` with `.n` and the drag handle): no time, no km. The handle and the optional menu are
/// owner-only; TalkBack gets Move up / Move down as custom actions.
class OutingPlaceRow extends StatelessWidget {
  const OutingPlaceRow({
    super.key,
    required this.place,
    required this.number,
    required this.tone,
    this.handle,
    this.menu,
    this.onMoveUp,
    this.onMoveDown,
    this.lifted = false,
  });

  final OutingPlace place;
  final int number;
  final ListingTone tone;
  final Widget? handle;
  final Widget? menu;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final bool lifted;

  static Widget handleIcon() => Semantics(
        label: OutingPageStrings.dragHandle,
        child: SizedBox(
          width: DS.s(44),
          height: DS.s(44),
          child: Icon(Icons.drag_handle_rounded, size: DS.s(22), color: Ink3D.hint),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final sub = place.category;
    return Semantics(
      label: OutingPageStrings.placeRow(number, place.name, sub),
      customSemanticsActions: {
        if (onMoveUp != null) CustomSemanticsAction(label: MaterialLocalizations.of(context).reorderItemUp): onMoveUp!,
        if (onMoveDown != null) CustomSemanticsAction(label: MaterialLocalizations.of(context).reorderItemDown): onMoveDown!,
      },
      child: Container(
        margin: DS.gapInsets(b: 12),
        constraints: BoxConstraints(minHeight: DS.s(72)),
        padding: DS.insets(l: 14, t: 12, r: handle == null && menu == null ? 14 : 4, b: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: DS.circular(18),
          boxShadow: lifted ? FlowLook.cardSelected(tone) : FlowLook.cardIdle(),
        ),
        child: Row(
          children: [
            Container(
              width: DS.s(34),
              height: DS.s(34),
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, gradient: tone.gradient),
              child: ExcludeSemantics(child: Text('$number', textScaler: TextScaler.noScaling, style: Ink3D.text(14, FontWeight.w700, Colors.white, letterSpacing: 0))),
            ),
            Gap.h(14),
            Expanded(
              child: ExcludeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(place.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(16, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
                    if (sub.isNotEmpty) ...[
                      Gap.v(2),
                      Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(13, FontWeight.w400, Ink3D.sub, height: 1.35, letterSpacing: 0)),
                    ],
                  ],
                ),
              ),
            ),
            ?menu,
            ?handle,
          ],
        ),
      ),
    );
  }
}
