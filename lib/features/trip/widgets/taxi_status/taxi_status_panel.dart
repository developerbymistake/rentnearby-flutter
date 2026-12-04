import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_details.dart';
import 'package:bakhli/design/extra/ext_journeys.dart';
import 'package:flutter/material.dart';

enum TaxiHeroTone { blue, orange, green, grey }

extension TaxiHeroColors on TaxiHeroTone {
  List<Color> get colors => switch (this) {
        TaxiHeroTone.blue => const [DesignColors.brandRoyal, DesignColors.brandNavy],
        TaxiHeroTone.orange => const [DesignColors.warning, DesignColors.warnDeep],
        TaxiHeroTone.green => [ListingPalette.forest.g1, ListingPalette.forest.g2],
        TaxiHeroTone.grey => const [Ink3D.grey, Ink3D.sub],
      };
}

/// Colour hero over a white bottom panel.
class TaxiStatusScaffold extends StatelessWidget {
  const TaxiStatusScaffold({
    super.key,
    required this.tone,
    required this.header,
    required this.art,
    required this.content,
    required this.buttons,
    required this.onBack,
  });

  final TaxiHeroTone tone;
  final String header;
  final String art;
  final List<Widget> content;
  final List<Widget> buttons;
  final VoidCallback onBack;

  static const double _maxWidth = 640;
  static const double _pinFrom = 620;
  static const double _heroMin = 96;

  Widget _top(BuildContext context) => Padding(
        padding: DS.insets(l: 18, t: 8, r: 18),
        child: Row(
          children: [
            Tap3D(
              key: FlowHeader.backKey,
              onTap: onBack,
              label: MaterialLocalizations.of(context).backButtonTooltip,
              exclude: true,
              child: Container(
                width: HeaderButton3D.size,
                height: HeaderButton3D.size,
                decoration: const BoxDecoration(color: DesignColors.surface, shape: BoxShape.circle),
                child: Icon(Icons.chevron_left_rounded, size: HeaderButton3D.art, color: DesignColors.brandNavy),
              ),
            ),
            Gap.h(12),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(header, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(14, FontWeight.w500, DesignColors.onPrimary, letterSpacing: 0)),
              ),
            ),
          ],
        ),
      );

  Widget _art() {
    Widget ring(double size, double alpha, Widget child) => Container(
          width: DS.s(size),
          height: DS.s(size),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: DesignColors.onPrimary.withValues(alpha: alpha), width: DS.s(1.5)),
          ),
          child: child,
        );
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: ring(240, 0.08, ring(180, 0.14, ring(126, 0.3, Art3D(asset: art, size: 84, shadowBlur: 7, shadowOffset: const Offset(6, 9))))),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return KitStatusBar(
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: tone.colors)),
        child: SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, box) {
              final pin = box.maxHeight >= DS.s(_pinFrom);
              final actions = Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < buttons.length; i++) ...[if (i > 0) Gap.v(10), buttons[i]],
                ],
              );
              final scroll = SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ...content,
                    if (!pin) ...[Gap.v(16), actions],
                  ],
                ),
              );
              final room = box.maxHeight - HeaderButton3D.size - DS.s(8) - DS.s(_heroMin);
              return Column(
                children: [
                  _top(context),
                  Expanded(child: _art()),
                  Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: _maxWidth, maxHeight: room > 0 ? room : 0),
                      child: Container(
                        width: double.infinity,
                        padding: DS.insets(l: 18, t: 20, r: 18, b: 16) + EdgeInsets.only(bottom: bottom),
                        decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.br(const BorderRadius.vertical(top: Radius.circular(32)))),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Flexible(child: scroll),
                            if (pin) ...[Gap.v(16), actions],
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class TaxiPanelHeading extends StatelessWidget {
  const TaxiPanelHeading({super.key, required this.title, this.sub, this.titleKey});

  final String title;
  final String? sub;
  final Key? titleKey;

  @override
  Widget build(BuildContext context) {
    final line = sub;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, key: titleKey, textAlign: TextAlign.center, style: Ink3D.text(21, FontWeight.w700, Ink3D.title, height: 1.3, letterSpacing: 0)),
        if (line != null && line.isNotEmpty) ...[
          Gap.v(4),
          Text(line, textAlign: TextAlign.center, style: Ink3D.text(13, FontWeight.w400, Ink3D.sub, height: 1.5, letterSpacing: 0)),
        ],
      ],
    );
  }
}

class TaxiRouteBox extends StatelessWidget {
  const TaxiRouteBox({super.key, required this.parts});

  final List<String> parts;

  @override
  Widget build(BuildContext context) => Container(
        padding: DS.sym(h: 16, v: 10),
        decoration: BoxDecoration(color: DesignColors.scaffold, borderRadius: DS.circular(18)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final p in parts)
              Padding(
                padding: DS.sym(v: 3),
                child: Row(
                  children: [
                    Container(width: DS.s(9), height: DS.s(9), decoration: const BoxDecoration(color: DesignColors.brandRoyal, shape: BoxShape.circle)),
                    Gap.h(12),
                    Expanded(child: Text(p, style: Ink3D.text(13.5, FontWeight.w400, Ink3D.body, letterSpacing: 0))),
                  ],
                ),
              ),
          ],
        ),
      );
}

class TaxiOutlineButton extends StatelessWidget {
  const TaxiOutlineButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final body = Container(
      constraints: BoxConstraints(minHeight: DS.s(52)),
      padding: DS.sym(h: 12),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: DesignColors.surface,
        borderRadius: DS.circular(26),
        border: Border.all(color: DesignColors.brandNavy, width: DS.s(1.5)),
      ),
      child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, style: Ink3D.text(14, FontWeight.w700, DesignColors.brandNavy, letterSpacing: 0))),
    );
    return Tap3D(onTap: onTap, child: onTap == null ? Opacity(opacity: 0.45, child: body) : body);
  }
}

class TaxiSoftDangerButton extends StatelessWidget {
  const TaxiSoftDangerButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final body = Container(
      constraints: BoxConstraints(minHeight: DS.s(52)),
      padding: DS.sym(h: 12),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: DetailLook.reportFill, borderRadius: DS.circular(26)),
      child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, style: Ink3D.text(14, FontWeight.w700, JourneyInk.errText, letterSpacing: 0))),
    );
    return Tap3D(onTap: onTap, child: onTap == null ? Opacity(opacity: 0.45, child: body) : body);
  }
}
