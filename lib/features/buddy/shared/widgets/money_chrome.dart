import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../../../trip/widgets/trip_plan_header.dart';
import '../buddy_look.dart';

class MoneyHeader extends StatelessWidget {
  const MoneyHeader({super.key, required this.title, this.subtitle, this.trailing = const [], this.onBack});

  final String title;
  final String? subtitle;
  final List<Widget> trailing;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final sub = subtitle;
    return PlainHeader(
      title: title,
      subtitle: sub == null || sub.isEmpty ? null : sub,
      onBack: onBack,
      trailing: trailing.isEmpty
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < trailing.length; i++) ...[if (i > 0) Gap.h(8), trailing[i]],
              ],
            ),
    );
  }
}

class MoneyDotsCircle extends StatelessWidget {
  const MoneyDotsCircle({super.key});

  @override
  Widget build(BuildContext context) => Container(
        key: TripMenuDots.boxKey,
        width: HeaderButton3D.size,
        height: HeaderButton3D.size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: DesignColors.surface, shape: BoxShape.circle, boxShadow: DS.shadows(Ink3D.softShadow, scaled: false)),
        child: TripMenuDots.glyph(BuddyLook.indigoText),
      );
}

class MoneyEmpty extends StatelessWidget {
  const MoneyEmpty({super.key, required this.art, required this.title, this.line, this.action});

  final String art;
  final String title;
  final String? line;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final l = line;
    return Padding(
      padding: DS.insets(l: 24, t: 40, r: 24, b: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(child: Art3D(asset: art, size: 72, shadowBlur: 3, shadowOffset: const Offset(2, 4))),
          Gap.v(12),
          Text(title, textAlign: TextAlign.center, style: Ink3D.text(16, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
          if (l != null) ...[
            Gap.v(4),
            Text(l, textAlign: TextAlign.center, style: Ink3D.text(13, FontWeight.w400, Ink3D.grey, height: 1.45, letterSpacing: 0)),
          ],
          if (action != null) ...[Gap.v(16), action!],
        ],
      ),
    );
  }
}
