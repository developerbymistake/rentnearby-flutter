import '../tokens/home_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../tokens/alpha_tokens.dart';
import '../tokens/card_tokens.dart';
import '../tokens/design_colors.dart';
import '../tokens/shadow_tokens.dart';
import '../tokens/type_tokens.dart';
import 'kit_tone.dart';
import 'motion_kit.dart';
import 'template_motion.dart';
import 'package:bakhli/design/tokens/design_scale.dart';

class ModuleHeader extends StatelessWidget {
  const ModuleHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.tone = KitTone.brand,
    this.gradient,
    this.onBack,
    this.trailing = const [],
    this.leadingAsset,
    this.bottom,
    this.bottomHeight = 0,
    this.subtitleLines = 1,
    this.tabRoot = false,
    this.animate = true,
    this.leading,
    this.subtitleWidget,
    this.autoHeight = false,
    this.titleStyle,
    this.compact = false,
  });

  final Widget? leading;
  final Widget? subtitleWidget;
  final bool autoHeight;
  final TextStyle? titleStyle;
  final bool compact;

  final String title;
  final String? subtitle;
  final KitTone tone;
  final Gradient? gradient;
  final VoidCallback? onBack;
  final List<Widget> trailing;
  final String? leadingAsset;
  final Widget? bottom;
  final double bottomHeight;
  final int subtitleLines;
  final bool tabRoot;
  final bool animate;

  static const double toolbarHeight = 56;
  static const double subtitleHeight = 20;
  static const double paddingTop = 8;
  static const double paddingBottom = 16;
  static const double contentGap = 16;
  static const SystemUiOverlayStyle lightIcons = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
  );

  static double _scale(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.5).toDouble();

  static double toolbarOf(BuildContext context) =>
      DS.s(toolbarHeight + 26 * (_scale(context) - 1));

  static double subtitleOf(BuildContext context, int lines) =>
      DS.s(subtitleHeight) * lines * _scale(context);

  static double heightOf(BuildContext context,
          {bool hasSubtitle = false, double bottomHeight = 0, int subtitleLines = 1}) =>
      MediaQuery.paddingOf(context).top +
      DS.s(paddingTop) +
      toolbarOf(context) +
      (hasSubtitle ? subtitleOf(context, subtitleLines) : 0) +
      bottomHeight +
      DS.s(paddingBottom);

  static double contentTop(BuildContext context,
          {bool hasSubtitle = false, double bottomHeight = 0, int subtitleLines = 1}) =>
      heightOf(context,
          hasSubtitle: hasSubtitle, bottomHeight: bottomHeight, subtitleLines: subtitleLines) +
      DS.gv(contentGap);

  @override
  Widget build(BuildContext context) {
    final hasSub = subtitleWidget != null || (subtitle != null && subtitle!.isNotEmpty);
    final total = heightOf(context,
        hasSubtitle: hasSub, bottomHeight: bottomHeight, subtitleLines: subtitleLines);
    final top = MediaQuery.paddingOf(context).top;
    final autoHeight = this.autoHeight || compact;
    final header = Container(
      height: autoHeight ? null : total,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: gradient ?? tone.gradient,
        borderRadius: DS.br(CardRadius.header),
        boxShadow: DS.shadows(ShadowTokens.glow(tone.glow)),
      ),
      child: Padding(
        padding: EdgeInsets.only(top: top + DS.s(compact ? 0 : paddingTop), left: DS.s(onBack != null ? 14 : 8), right: DS.s(compact ? 14 : 16), bottom: DS.s(paddingBottom)),
        child: Column(
          mainAxisSize: autoHeight ? MainAxisSize.min : MainAxisSize.max,
          children: [
            _Slot(
              height: autoHeight ? null : toolbarOf(context) + (hasSub ? subtitleOf(context, subtitleLines) : 0),
              minHeight: compact ? DS.s(44) : toolbarOf(context),
              child: Row(
                children: [
                  if (onBack != null)
                    PressScale(
                      child: SizedBox(
                        width: HeaderButton3D.size,
                        height: HeaderButton3D.size,
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          splashColor: DesignColors.whiteSoft,
                          highlightColor: Colors.transparent,
                          onTap: onBack,
                          child: Center(
                            child: Container(
                              width: HeaderButton3D.size,
                              height: HeaderButton3D.size,
                              decoration: const BoxDecoration(
                                  color: DesignColors.whiteSoft, shape: BoxShape.circle),
                              child: Icon(Icons.arrow_back_ios_new_rounded,
                                  size: DS.s(compact ? 14 : 20), color: DesignColors.textInverse),
                            ),
                          ),
                        ),
                      ),
                    )
                  else
                    SizedBox(width: DS.s(12)),
                  if (onBack != null) SizedBox(width: DS.s(compact ? 12 : 10)),
                  if (leading != null) ...[leading!, SizedBox(width: DS.s(10))],
                  if (leadingAsset != null) ...[
                    Container(
                      width: HeaderButton3D.size,
                      height: HeaderButton3D.size,
                      padding: DS.all(8),
                      decoration: BoxDecoration(
                        color: DesignColors.tint(DesignColors.surfaceAlt, Alpha.soft),
                        shape: BoxShape.circle,
                      ),
                      child: Image.asset(leadingAsset!),
                    ),
                    SizedBox(width: DS.s(10)),
                  ],
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: titleStyle ??
                                TypeTokens.style(22, FontWeight.w700,
                                    color: DesignColors.textInverse, letterSpacing: 1.2)),
                        if (hasSub)
                          _Slot(
                            height: autoHeight ? null : subtitleOf(context, subtitleLines),
                            child: subtitleWidget ??
                                Text(subtitle!,
                                    maxLines: subtitleLines,
                                    overflow: TextOverflow.ellipsis,
                                    style: TypeTokens.onGradientBody),
                          ),
                      ],
                    ),
                  ),
                  if (trailing.isNotEmpty)
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.42),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [for (final t in trailing) Flexible(child: t)]),
                    ),
                ],
              ),
            ),
            if (bottom != null)
              autoHeight ? bottom! : SizedBox(height: bottomHeight, child: bottom),
          ],
        ),
      ),
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: lightIcons,
      child: animate && !KitMotion.reduce(context)
          ? _HeaderEntrance(child: header)
          : header,
    );
  }
}

class _HeaderEntrance extends StatefulWidget {
  const _HeaderEntrance({required this.child});
  final Widget child;

  @override
  State<_HeaderEntrance> createState() => _HeaderEntranceState();
}

class _HeaderEntranceState extends State<_HeaderEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 600));
  late final Animation<double> _a = CurvedAnimation(parent: _c, curve: Curves.fastOutSlowIn);

  @override
  void initState() {
    super.initState();
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TemplateEntrance(
      animation: _a,
      animationController: _c,
      child: widget.child,
    );
  }
}

class _Slot extends StatelessWidget {
  const _Slot({required this.child, this.height, this.minHeight = 0});
  final Widget child;
  final double? height;
  final double minHeight;

  @override
  Widget build(BuildContext context) => height != null
      ? SizedBox(height: height, child: child)
      : ConstrainedBox(constraints: BoxConstraints(minHeight: minHeight), child: child);
}

class KitStatusBar extends StatelessWidget {
  const KitStatusBar({super.key, required this.child, this.lightIcons = true});

  final Widget child;
  final bool lightIcons;

  static const SystemUiOverlayStyle darkIcons = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
  );

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: lightIcons ? ModuleHeader.lightIcons : darkIcons,
        child: child,
      );
}

class ModuleScrollFrame extends StatefulWidget {
  const ModuleScrollFrame({super.key, required this.gradient, required this.child});

  final Gradient gradient;
  final Widget child;

  @override
  State<ModuleScrollFrame> createState() => _ModuleScrollFrameState();
}

class _ModuleScrollFrameState extends State<ModuleScrollFrame> {
  final ValueNotifier<double> _show = ValueNotifier<double>(0);

  @override
  void dispose() {
    _show.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    final v = ((n.metrics.pixels - 8) / 24).clamp(0.0, 1.0);
    if (v != _show.value) _show.value = v;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return KitStatusBar(
      child: Stack(
        children: [
          NotificationListener<ScrollNotification>(onNotification: _onScroll, child: widget.child),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: top,
            child: IgnorePointer(
              child: ValueListenableBuilder<double>(
                valueListenable: _show,
                builder: (_, v, child) => Opacity(opacity: v, child: child),
                child: DecoratedBox(decoration: BoxDecoration(gradient: widget.gradient)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
