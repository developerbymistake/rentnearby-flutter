import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../../shared/buddy_look.dart';

abstract final class InboxGlyphs {
  static IconData of(String? tag) => switch ((tag ?? '').toUpperCase()) {
        'EXPENSES' => Icons.currency_rupee_rounded,
        'TRIP' => Icons.luggage_rounded,
        'BUDDIES' => Icons.group_rounded,
        'STAY' => Icons.home_rounded,
        'TAXI' => Icons.local_taxi_rounded,
        'ENQUIRY' => Icons.chat_bubble_rounded,
        'PRICE' => Icons.sell_rounded,
        'PLAN' => Icons.workspace_premium_rounded,
        'REMINDER' => Icons.alarm_rounded,
        'LEVEL' => Icons.emoji_events_rounded,
        'ROLE' => Icons.badge_rounded,
        'BOOKING' => Icons.event_available_rounded,
        'CHANGE REQUEST' => Icons.edit_calendar_rounded,
        _ => Icons.notifications_rounded,
      };
}

class InboxGlyph extends StatelessWidget {
  const InboxGlyph({super.key, required this.icon, required this.tone});

  final IconData icon;
  final ListingTone tone;

  @override
  Widget build(BuildContext context) {
    final box = DS.s(InboxFlatRow.faceSize);
    return Container(
      width: box,
      height: box,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: DesignColors.tint(tone.g2, Alpha.tint), shape: BoxShape.circle),
      child: Icon(icon, size: DS.s(24), color: tone.g2),
    );
  }
}

class InboxFlatRow extends StatelessWidget {
  const InboxFlatRow({
    super.key,
    required this.leading,
    required this.line,
    required this.time,
    required this.isRead,
    required this.semanticLabel,
    this.body = '',
    this.tag,
    this.tagTone,
    this.onTap,
  });

  final Widget leading;
  final List<InlineSpan> line;
  final String time;
  final bool isRead;
  final String semanticLabel;
  final String body;
  final String? tag;
  final ListingTone? tagTone;
  final VoidCallback? onTap;

  /// One card corner and one face size for every row of the chat and notification lists.
  static const double radius = 22;
  static const double faceSize = 52;

  static Widget face(Widget avatar) => SizedBox.square(dimension: DS.s(faceSize), child: FittedBox(child: avatar));

  static const Color unreadFill = Color(0xFFF5F6FF);
  static const Key dotKey = ValueKey('social_notice_dot');

  static TextStyle get lineStyle => Ink3D.text(14.5, FontWeight.w400, Ink3D.title, height: 1.4, letterSpacing: 0);
  static TextStyle get strong => lineStyle.copyWith(fontWeight: FontWeight.w600);

  static List<InlineSpan> spans(String text, {String? name, String? place}) {
    final lead = name != null && name.isNotEmpty && text.startsWith(name);
    final rest = lead ? text.substring(name.length) : text;
    final tail = <InlineSpan>[];
    final at = place == null || place.isEmpty ? -1 : rest.lastIndexOf(place);
    if (at < 0) {
      tail.add(TextSpan(text: rest));
    } else {
      final end = at + place!.length;
      if (at > 0) tail.add(TextSpan(text: rest.substring(0, at)));
      tail.add(TextSpan(text: place, style: strong));
      if (end < rest.length) tail.add(TextSpan(text: rest.substring(end)));
    }
    return [if (lead) TextSpan(text: name, style: strong), ...tail];
  }

  Widget _tag(String label, ListingTone tone) => Padding(
        padding: DS.insets(l: 6),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: DS.s(7), vertical: DS.s(2)),
          decoration: BoxDecoration(color: DesignColors.tint(tone.g2, Alpha.tint), borderRadius: DS.circular(8)),
          child: Text(label, maxLines: 1, softWrap: false, style: Ink3D.text(10, FontWeight.w700, tone.g2, letterSpacing: 0.4)),
        ),
      );

  Widget _titleText(int lines) => Text.rich(TextSpan(children: line), maxLines: lines, overflow: TextOverflow.ellipsis, style: lineStyle);

  @override
  Widget build(BuildContext context) {
    final tg = tag;
    final row = Container(
      padding: DS.insets(l: 14, t: 14, r: 14, b: 14),
      decoration: BoxDecoration(
        color: isRead ? DesignColors.surface : unreadFill,
        borderRadius: DS.circular(radius),
        boxShadow: DS.shadows(Form3D.cardShadow),
      ),
      child: Row(
        children: [
          leading,
          Gap.h(12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (tg == null || tg.isEmpty)
                  _titleText(3)
                else
                  Row(
                    children: [
                      Flexible(child: _titleText(2)),
                      _tag(tg, tagTone ?? BuddyLook.indigo),
                    ],
                  ),
                if (body.isNotEmpty)
                  Padding(
                    padding: DS.insets(t: 2),
                    child: Text(body, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(13, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
                  ),
              ],
            ),
          ),
          Gap.h(10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(time, maxLines: 1, style: Ink3D.text(12, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
              if (!isRead) ...[
                Gap.v(8),
                Container(
                  key: dotKey,
                  width: DS.s(10),
                  height: DS.s(10),
                  decoration: BoxDecoration(color: BuddyLook.indigo.g2, shape: BoxShape.circle),
                ),
              ],
            ],
          ),
        ],
      ),
    );
    return Padding(
      padding: DS.gapInsets(l: 14, t: 10, r: 14),
      child: Tap3D(onTap: onTap, label: semanticLabel, exclude: true, child: row),
    );
  }
}
