import 'package:flutter/material.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_chat.dart';

/// Back button (none on a tab root), then the title with an optional small 3D icon in one row; optional trailing.
class IconTitleHeader extends StatelessWidget {
  const IconTitleHeader({super.key, required this.tone, required this.title, this.art, required this.onBack, this.trailing});

  /// Real dp: header buttons are never DS scaled.
  static const double button = HeaderButton3D.size;

  final ListingTone tone;
  final String title;
  final String? art;
  final VoidCallback? onBack;
  final Widget? trailing;

  static double heightFor(BuildContext context) => DS.s(10) + button;

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 340;
    return Padding(
      padding: EdgeInsets.fromLTRB(DS.s(18), DS.s(10), DS.s(18), 0),
      child: SizedBox(
        height: button,
        child: Row(
          children: [
            if (onBack case final back?) ...[
              ChatRoundButton3D(icon: Icons.chevron_left_rounded, onTap: back, tooltip: 'Back', tone: tone, size: button, scaled: false),
              Gap.h(12),
            ],
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Semantics(
                      header: true,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(title, maxLines: 1, softWrap: false, style: Ink3D.text(narrow ? 24 : 28, FontWeight.w700, Ink3D.title, height: 1.2)),
                      ),
                    ),
                  ),
                  if (art != null) ...[
                    Gap.h(10),
                    ExcludeSemantics(child: RoundIconButton3D(key: const ValueKey('icon_title_art'), asset: art!, size: button, scaled: false)),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[Gap.h(12), trailing!],
          ],
        ),
      ),
    );
  }
}
