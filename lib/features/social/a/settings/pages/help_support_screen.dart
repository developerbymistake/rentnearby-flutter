import 'package:flutter/material.dart';

import '../../../../../design/design.dart';
import '../../../../../screens/profile_screen.dart';
import '../../../../buddy/shared/widgets/buddy_page.dart';
import '../../profile/profile_look.dart';
import 'pages_strings.dart';
import 'settings_pages.dart';

/// G5: top card with Contact support (email) and Send feedback, then FAQ groups that open one at a time.
class HelpSupportScreen extends StatefulWidget {
  const HelpSupportScreen({super.key});

  static const Key contactKey = ValueKey('help_contact');
  static const Key feedbackKey = ValueKey('help_feedback');
  static Key questionKey(int group, int item) => ValueKey('help_q_${group}_$item');

  @override
  State<HelpSupportScreen> createState() => _HelpSupportScreenState();
}

class _HelpSupportScreenState extends State<HelpSupportScreen> {
  (int, int)? _open = (1, 0);

  Widget _top() => Container(
        margin: DS.gapInsets(l: 20, t: 14, r: 20, b: 4),
        padding: DS.sym(h: 18, v: 16),
        decoration: BoxDecoration(gradient: ProfileLook.plusGradient, borderRadius: DS.circular(22), boxShadow: ProfileLook.plusShadow),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(PagesStrings.helpHead, style: Ink3D.text(17, FontWeight.w700, ProfileLook.gold, letterSpacing: 0)),
            Text(PagesStrings.helpLine, style: Ink3D.text(13, FontWeight.w400, DesignColors.onPrimary.withValues(alpha: Alpha.v92), letterSpacing: 0)),
            Gap.v(10),
            Wrap(
              spacing: DS.gh(10),
              runSpacing: DS.gv(8),
              children: [
                _goldButton(HelpSupportScreen.contactKey, PagesStrings.contactSupport, ProfileActions.contactSupport),
                _goldButton(HelpSupportScreen.feedbackKey, PagesStrings.sendFeedback, SettingsPages.openFeedback),
              ],
            ),
          ],
        ),
      );

  Widget _goldButton(Key key, String label, VoidCallback onTap) => Tap3D(
        tapKey: key,
        onTap: onTap,
        label: label,
        exclude: true,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: DS.s(KitMetrics.touch)),
          child: Align(
            alignment: Alignment.centerLeft,
            widthFactor: 1,
            child: Container(
              padding: DS.sym(h: 18, v: 7),
              decoration: BoxDecoration(color: ProfileLook.gold, borderRadius: DS.circular(16)),
              child: Text(label, maxLines: 1, style: Ink3D.text(13, FontWeight.w700, ProfileLook.plusNavy, letterSpacing: 0)),
            ),
          ),
        ),
      );

  Widget _group(int g) {
    final group = PagesStrings.faq[g];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(DS.s(22), DS.gv(18), DS.s(22), DS.gv(8)),
          child: Semantics(header: true, child: Text(group.group, style: Ink3D.text(11.5, FontWeight.w700, Ink3D.grey, letterSpacing: 0.8))),
        ),
        Container(
          margin: DS.gapInsets(l: 20, r: 20),
          decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(20), boxShadow: ProfileLook.cardShadow),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < group.items.length; i++) _item(g, i, group.items[i]),
            ],
          ),
        ),
      ],
    );
  }

  Widget _item(int g, int i, ({String q, String a}) item) {
    final open = _open == (g, i);
    return Container(
      decoration: i > 0 ? const BoxDecoration(border: Border(top: BorderSide(color: Ink3D.line))) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Tap3D(
            tapKey: HelpSupportScreen.questionKey(g, i),
            onTap: () => setState(() => _open = open ? null : (g, i)),
            label: item.q,
            toggled: open,
            exclude: true,
            child: Padding(
              padding: DS.sym(h: 16, v: 14),
              child: Row(
                children: [
                  Expanded(child: Text(item.q, style: Ink3D.text(14.5, FontWeight.w600, Ink3D.title, letterSpacing: 0))),
                  Icon(open ? Icons.expand_less_rounded : Icons.chevron_right_rounded, size: DS.s(22), color: DesignColors.textDisabled),
                ],
              ),
            ),
          ),
          if (open)
            Padding(
              padding: DS.insets(l: 16, r: 16, b: 14),
              child: Text(item.a, style: Ink3D.text(13.5, FontWeight.w400, Ink3D.sub, height: 1.5, letterSpacing: 0)),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BuddyPage(
      title: PagesStrings.helpTitle,
      header: const PlainHeader(title: PagesStrings.helpTitle),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _top(),
          for (var g = 0; g < PagesStrings.faq.length; g++) _group(g),
          Gap.v(20),
        ],
      ),
    );
  }
}
