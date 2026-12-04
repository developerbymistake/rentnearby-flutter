import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_trip_replies.dart';
import 'package:flutter/material.dart';

class TripSheetFrame extends StatelessWidget {
  const TripSheetFrame({
    super.key,
    required this.title,
    this.description,
    required this.children,
    this.footer,
    this.art,
    this.tone,
    this.size = SheetSize.hug,
    this.footnote,
    this.endNote,
    this.showClose = true,
    this.closeEnabled = true,
    this.large = false,
    this.headerArt,
  });

  final String title;
  final String? description;
  final List<Widget> children;
  final Widget? footer;
  final String? art;
  final ListingTone? tone;
  final SheetSize size;
  final String? footnote;
  final String? endNote;
  final bool showClose;
  final bool closeEnabled;

  /// The big left title of the traveller stay sheets (no [art] there).
  final bool large;
  final String? headerArt;

  static Future<T?> show<T>(BuildContext context, Widget child) =>
      SheetFrame.show<T>(context, builder: (_) => child);

  @override
  Widget build(BuildContext context) {
    final count = children.length > 10 ? 10 : children.length;
    return Sheet3D(
      tone: tone ?? ListingTone.indigo,
      art: art,
      title: title,
      subtitle: description,
      centerTitle: !large && art != null,
      largeTitle: large,
      headerArt: headerArt,
      size: size,
      showClose: showClose,
      closeEnabled: closeEnabled,
      footer: footer,
      footnote: footnote,
      padding: EdgeInsets.fromLTRB(DS.s(22), 0, DS.s(22), DS.s(footer == null ? 20 : 4)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++)
            TemplateEntranceOnce(index: i, count: count, child: children[i]),
          if (endNote case final note?)
            Padding(
              padding: EdgeInsets.only(top: DS.gv(16)),
              child: Text(note, textAlign: TextAlign.center, style: RepliesLook.foot),
            ),
        ],
      ),
    );
  }
}

class TripSheetBox extends StatelessWidget {
  const TripSheetBox({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        padding: DS.sym(h: 14, v: 8),
        decoration: BoxDecoration(color: DesignColors.scaffold, borderRadius: DS.circular(18)),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );
}

class TripNameRow extends StatelessWidget {
  const TripNameRow({super.key, required this.name, required this.value});

  final String name;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: DS.sym(h: 4, v: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Text(name, style: Ink3D.text(14, FontWeight.w400, Ink3D.grey))),
            Gap.h(14),
            Flexible(child: Text(value, textAlign: TextAlign.right, style: Ink3D.text(14, FontWeight.w600, Ink3D.title))),
          ],
        ),
      );
}
