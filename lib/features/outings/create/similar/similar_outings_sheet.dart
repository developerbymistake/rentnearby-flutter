import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../../feed/feed_card.dart';
import '../../models/outing_models.dart';
import '../../outing_look.dart';
import '../../outing_nav.dart';
import 'similar_strings.dart';

/// Frames 4a, 4b, E4a: a card page is pushed over this sheet, so Back lands here again.
class SimilarOutingsSheet extends StatefulWidget {
  const SimilarOutingsSheet({super.key, required this.kind, required this.cityName, required this.items, this.onOpen});

  final OutingKind kind;
  final String cityName;
  final List<Outing> items;
  final void Function(Outing o)? onOpen;

  static const Key sheetKey = ValueKey('similar_sheet');
  static const Key listKey = ValueKey('similar_list');
  static const Key handleKey = ValueKey('similar_handle');

  static Key cardKey(String tripId) => ValueKey('similar_card_$tripId');

  static Future<void> show(BuildContext context, {required OutingKind kind, required String cityName, required List<Outing> items, void Function(Outing o)? onOpen}) =>
      Sheet3D.show<void>(context, builder: (_) => SimilarOutingsSheet(kind: kind, cityName: cityName, items: items, onOpen: onOpen));

  @override
  State<SimilarOutingsSheet> createState() => _SimilarOutingsSheetState();
}

class _SimilarOutingsSheetState extends State<SimilarOutingsSheet> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _open(Outing o) {
    final open = widget.onOpen;
    if (open != null) {
      open(o);
    } else {
      OutingNav.openPage<void>(o.tripId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    final one = items.length == 1;
    final list = ListView.builder(
      key: SimilarOutingsSheet.listKey,
      controller: _scroll,
      shrinkWrap: one,
      padding: DS.insets(l: 20, r: 20),
      itemCount: items.length,
      itemBuilder: (_, i) {
        final o = items[i];
        return Padding(
          key: SimilarOutingsSheet.cardKey(o.tripId),
          padding: DS.gapInsets(b: 14),
          child: FeedCard(outing: o, onTap: () => _open(o)),
        );
      },
    );
    return Sheet3D(
      key: SimilarOutingsSheet.sheetKey,
      tone: OutingLook.tone(widget.kind),
      size: one ? SheetSize.hug : SheetSize.list,
      showClose: false,
      scrollable: false,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: one ? MainAxisSize.min : MainAxisSize.max,
        children: [
          Center(
            child: Container(
              key: SimilarOutingsSheet.handleKey,
              width: DS.s(46),
              height: DS.s(5),
              decoration: BoxDecoration(color: Ink3D.line, borderRadius: DS.circular(3)),
            ),
          ),
          Gap.v(14),
          Padding(
            padding: DS.insets(l: 20, r: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    SimilarStrings.title(widget.kind, widget.cityName),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Ink3D.text(20, FontWeight.w700, Ink3D.title, height: 1.25, letterSpacing: 0),
                  ),
                ),
                Gap.v(6),
                Text(SimilarStrings.sub(widget.kind), style: Ink3D.text(14, FontWeight.w400, Ink3D.sub, height: 1.45, letterSpacing: 0)),
              ],
            ),
          ),
          Padding(
            padding: DS.gapInsets(t: 14, b: 16),
            child: Container(height: 1, color: Ink3D.line),
          ),
          if (one) Flexible(child: list) else Expanded(child: list),
        ],
      ),
    );
  }
}
