import 'package:bakhli/design/design.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:bakhli/design/extra/trip_plan_look.dart';

class TripFlowHeader extends StatelessWidget {
  const TripFlowHeader({super.key, required this.title, this.subtitle, this.onBack, this.trailing = const [], this.subtitleLeading, this.bottom});

  final String title;
  final Widget? bottom;
  final String? subtitle;
  final Widget? subtitleLeading;
  final VoidCallback? onBack;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    final sub = subtitle;
    const white = DesignColors.surface;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: ModuleHeader.lightIcons,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: ListingTone.indigo.gradient,
          borderRadius: DS.br(CardRadius.header),
          boxShadow: DS.shadows(TripLook.headerShadow),
        ),
        padding: EdgeInsets.fromLTRB(DS.s(14), MediaQuery.paddingOf(context).top, DS.s(14), DS.s(16)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: DS.s(44)),
              child: Row(
                children: [
                  if (onBack != null) ...[_BackCircle(onTap: onBack!), Gap.h(12)],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(20, FontWeight.w700, white, height: 1.25, letterSpacing: 0)),
                        if (sub != null && sub.isNotEmpty) _subtitle(sub, white),
                      ],
                    ),
                  ),
                  ...trailing,
                ],
              ),
            ),
            if (bottom != null) ...[Gap.v(14), bottom!],
          ],
        ),
      ),
    );
  }

  Widget _subtitle(String sub, Color white) {
    final text = Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(12.5, FontWeight.w400, DesignColors.tint(white, Alpha.v93), letterSpacing: 0));
    final lead = subtitleLeading;
    if (lead == null) return text;
    return Padding(
      padding: EdgeInsets.only(top: DS.s(2)),
      child: Row(children: [lead, Gap.h(6), Expanded(child: text)]),
    );
  }
}

class TripMenuDots {
  TripMenuDots._();

  static const Key boxKey = ValueKey('trip-menu-dots');

  static Widget box() => SizedBox(
        key: boxKey,
        width: DS.s(40),
        height: DS.s(40),
        child: Center(child: glyph(DesignColors.surface)),
      );

  static Widget glyph(Color color, {double size = 22}) => CustomPaint(size: Size(DS.s(size * 0.115), DS.s(size * 0.625)), painter: _DotsPainter(color));
}

class _DotsPainter extends CustomPainter {
  const _DotsPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final pitch = (size.height - size.width) / 2;
    final paint = Paint()..color = color;
    for (var i = 0; i < 3; i++) {
      canvas.drawCircle(Offset(r, r + pitch * i), r, paint);
    }
  }

  @override
  bool shouldRepaint(_DotsPainter old) => old.color != color;
}

class _BackCircle extends StatelessWidget {
  const _BackCircle({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      child: SizedBox(
        width: HeaderButton3D.size,
        height: HeaderButton3D.size,
        child: InkWell(
          customBorder: const CircleBorder(),
          splashColor: DesignColors.whiteSoft,
          highlightColor: Colors.transparent,
          onTap: onTap,
          child: Center(
            child: Container(
              width: HeaderButton3D.size,
              height: HeaderButton3D.size,
              decoration: BoxDecoration(color: DesignColors.tint(DesignColors.surface, Alpha.v22), shape: BoxShape.circle),
              alignment: Alignment.center,
              child: Text('‹', textScaler: TextScaler.noScaling, style: Ink3D.text(24, FontWeight.w400, DesignColors.textInverse, height: 1, letterSpacing: 0)),
            ),
          ),
        ),
      ),
    );
  }
}
