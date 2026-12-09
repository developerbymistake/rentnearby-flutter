import 'package:flutter/material.dart';

import '../../design/design.dart';

abstract final class FaceLook {
  static const Key primaryKey = OnbBottom.buttonKey;
  static const Key secondaryKey = ValueKey('face_secondary');
}

class FaceHero extends StatelessWidget {
  const FaceHero({
    super.key,
    required this.art,
    required this.title,
    required this.sub,
    required this.footer,
    this.body,
    this.onBack,
    this.heroTop = 300,
  });

  final String art;
  final String title;
  final String sub;
  final Widget footer;
  final Widget? body;
  final VoidCallback? onBack;
  final double heroTop;

  @override
  Widget build(BuildContext context) => OnbShell.hero(
    art: art,
    artHeight: 150,
    haloSize: 175,
    heroTop: heroTop,
    titleSize: 24,
    onBack: onBack,
    title: title,
    sub: sub,
    body: body ?? SizedBox(height: DS.gv(8)),
    footer: footer,
  );
}

class FaceSecondButton extends StatelessWidget {
  const FaceSecondButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: DS.s(12)),
    child: WhitePillButton(
      key: FaceLook.secondaryKey,
      tone: ListingTone.indigo,
      label: label,
      onTap: onTap,
      height: OnbLook.buttonHeight,
      fontSize: OnbLook.buttonText,
    ),
  );
}

class FaceBigArt extends StatelessWidget {
  const FaceBigArt({super.key, required this.art, this.above, this.line});

  final Widget art;
  final Widget? above;
  final String? line;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: DS.s(24)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (above != null)
          Padding(
            padding: EdgeInsets.only(bottom: DS.s(16)),
            child: above,
          ),
        OnbGroupCard(
          children: [
            Padding(
              padding: DS.sym(h: 14, v: 34),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(child: art),
                  if (line != null) ...[
                    Gap.v(14),
                    Text(
                      line!,
                      textAlign: TextAlign.center,
                      style: OnbLook.valueStyle,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ],
    ),
  );

  static Widget art3d(String asset) => ExcludeSemantics(
    child: Art3D(
      asset: asset,
      size: 110,
      shadowBlur: 6,
      shadowOffset: const Offset(3, 6),
    ),
  );
}

class FaceTipRow extends StatelessWidget {
  const FaceTipRow({
    super.key,
    required this.art,
    required this.title,
    this.line,
    this.compact = false,
  });

  final String art;
  final String title;
  final String? line;
  final bool compact;

  @override
  Widget build(BuildContext context) => Padding(
    padding: DS.sym(h: 14, v: compact ? 14 : 16),
    child: Row(
      children: [
        SizedBox(
          width: DS.s(compact ? 40 : 46),
          child: Center(
            child: ExcludeSemantics(
              child: Art3D(
                asset: art,
                size: compact ? 36 : 40,
                shadowBlur: 4,
                shadowOffset: const Offset(2, 4),
              ),
            ),
          ),
        ),
        Gap.h(14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: OnbLook.valueStyle),
              if (line != null) ...[
                Gap.v(2),
                Text(
                  line!,
                  style: Ink3D.text(
                    12.5,
                    FontWeight.w400,
                    OnbLook.copy,
                    letterSpacing: 0,
                    height: 1.35,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}
