import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../profile/profile_look.dart';
import 'settings_strings.dart';

/// The small "Plus" tag of a Plus-only row for a free user (mock `.ptag`).
class RowPlusTag extends StatelessWidget {
  const RowPlusTag({super.key});

  static const Key tagKey = ValueKey('settings_plus_tag');

  @override
  Widget build(BuildContext context) => Container(
        key: tagKey,
        padding: DS.sym(h: 9, v: 2),
        decoration: BoxDecoration(color: ProfileLook.tagFill, borderRadius: DS.circular(10)),
        child: Text(SettingsStrings.plusTag, maxLines: 1, style: Ink3D.text(11, FontWeight.w700, ProfileLook.tagInk, letterSpacing: 0)),
      );
}

/// Sub-line of a settings row; a Plus-only row for a free user starts with the Plus tag.
class RowSubLine extends StatelessWidget {
  const RowSubLine({super.key, this.text, this.plusTag = false});

  final String? text;
  final bool plusTag;

  @override
  Widget build(BuildContext context) {
    final t = text;
    return Wrap(
      spacing: DS.gh(6),
      runSpacing: DS.gv(2),
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (plusTag) const RowPlusTag(),
        if (t != null && t.isNotEmpty) Text(t, style: Ink3D.text(13, FontWeight.w400, Ink3D.grey, letterSpacing: 0, height: 1.35)),
      ],
    );
  }
}
