import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tokens/design_colors.dart';
import '../tokens/design_scale.dart';
import '../tokens/home_tokens.dart';
import 'art_3d.dart';
import 'ext_create_flow.dart';
import 'pill_buttons_3d.dart';

// Shared onboarding shell of all roles, from the approved mock (blocks #entry, #onb, #stayrow, #taxirow).

abstract final class OnbLook {
  static const Color navy = DesignColors.brandNavy;
  static const Color royal = DesignColors.brandRoyal;
  static const Color deep = Color(0xFF0F2159);
  static const Color tint = Color(0xFFF6F8FF);
  static const Color tintLine = Color(0xFFE3E9FA);
  static const Color copy = Color(0xFF666677);
  static const Color faint = Color(0xFF888888);
  static const Color star = Color(0xFFE0245E);

  static const double side = 22;
  static const double sheetRadius = 32;
  static const double heroSheetRadius = 30;
  static const double heroTop = 322;
  static const double headerGap = 6;
  static const double headerSide = 16;
  static const double buttonHeight = 54;
  static const double buttonText = 15;

  static const LinearGradient fill =
      LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [navy, royal]);

  static List<BoxShadow> get buttonShadow => const [BoxShadow(color: Color(0x8A2F6FE0), offset: Offset(1.1, 4), blurRadius: 10)];
  static List<BoxShadow> get fieldShadow => DS.shadows(const [BoxShadow(color: Color(0x333A5160), offset: Offset(1.1, 1.1), blurRadius: 12)]);
  static List<BoxShadow> get focusGlow => [BoxShadow(color: const Color(0x1F2F6FE0), spreadRadius: DS.s(4))];
  static List<BoxShadow> get sheetShadow => DS.shadows(const [BoxShadow(color: Color(0x241E3A8A), offset: Offset(0, -6), blurRadius: 20)]);

  static TextStyle titleStyle(double size) => Ink3D.text(size, FontWeight.w700, Ink3D.title, height: 1.2, letterSpacing: 0);
  static TextStyle get subStyle => Ink3D.text(13, FontWeight.w400, copy, letterSpacing: 0);
  static TextStyle get labelStyle => Ink3D.text(12.5, FontWeight.w600, Ink3D.sub, letterSpacing: 0);
  static TextStyle get captionStyle => Ink3D.text(11, FontWeight.w400, Ink3D.grey, letterSpacing: 0);
  static TextStyle get valueStyle => Ink3D.text(15, FontWeight.w600, Ink3D.title, letterSpacing: 0);
  static TextStyle get hintStyle => Ink3D.text(15, FontWeight.w400, const Color(0xFF8A90A8), letterSpacing: 0);

  static InlineSpan labelSpan(String text, TextStyle style, {bool required = false}) => TextSpan(
        text: text,
        style: style,
        children: required ? [TextSpan(text: ' *', style: style.copyWith(color: star, fontWeight: FontWeight.w700))] : null,
      );
}

class OnbBlue extends StatelessWidget {
  const OnbBlue({super.key, this.glow = const Alignment(0.7, -0.9), this.radius = 0.98, this.child});

  final Alignment glow;
  final double radius;
  final Widget? child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment(-0.35, -1), end: Alignment(0.35, 1), colors: [OnbLook.navy, OnbLook.deep]),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(center: glow, radius: radius, colors: const [OnbLook.royal, Color(0x002F6FE0)]),
          ),
          child: child ?? const SizedBox.expand(),
        ),
      );
}

class OnbHeaderButton extends StatelessWidget {
  const OnbHeaderButton({super.key, required this.icon, required this.label, required this.onTap, this.tapKey, this.color = OnbLook.navy});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Key? tapKey;
  final Color color;

  @override
  Widget build(BuildContext context) => Tap3D(
        tapKey: tapKey,
        onTap: onTap,
        label: label,
        exclude: true,
        child: Container(
          width: HeaderButton3D.size,
          height: HeaderButton3D.size,
          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: Ink3D.whiteBtn),
          child: Icon(icon, size: icon == Icons.more_vert_rounded ? 24 : HeaderButton3D.art, color: color),
        ),
      );
}

class OnbProgressBar extends StatelessWidget {
  const OnbProgressBar({super.key, required this.count, required this.index});

  final int count;
  final int index;

  static Key segmentKey(int i) => ValueKey('onb_seg_$i');

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Step ${index + 1} of $count',
        child: Row(
          children: [
            for (var i = 0; i < count; i++) ...[
              if (i > 0) SizedBox(width: DS.s(6)),
              Expanded(
                child: Container(
                  key: segmentKey(i),
                  height: DS.s(5),
                  decoration: BoxDecoration(
                    color: i <= index ? Colors.white : const Color(0x40FFFFFF),
                    borderRadius: DS.circular(3),
                  ),
                ),
              ),
            ],
          ],
        ),
      );
}

class OnbHeader extends StatelessWidget {
  const OnbHeader({super.key, this.onBack, this.onMenu, this.segments = 0, this.segment = 0, this.backLabel = 'Back', this.menuLabel = 'Menu'});

  final VoidCallback? onBack;
  final void Function(Rect anchor)? onMenu;
  final int segments;
  final int segment;
  final String backLabel;
  final String menuLabel;

  static const Key backKey = ValueKey('ob_back');
  static const Key menuKey = ValueKey('ob_menu');

  static double bottomOf(BuildContext context) => MediaQuery.paddingOf(context).top + OnbLook.headerGap + HeaderButton3D.size;

  @override
  Widget build(BuildContext context) {
    final back = onBack;
    final menu = onMenu;
    const room = SizedBox(width: HeaderButton3D.size);
    return SizedBox(
      height: HeaderButton3D.size,
      child: Row(
        children: [
          if (back != null) OnbHeaderButton(tapKey: backKey, icon: Icons.chevron_left_rounded, label: backLabel, onTap: back) else room,
          const SizedBox(width: OnbLook.headerSide),
          Expanded(child: segments > 0 ? OnbProgressBar(count: segments, index: segment) : const SizedBox.shrink()),
          const SizedBox(width: OnbLook.headerSide),
          if (menu != null)
            Builder(
              builder: (ctx) => OnbHeaderButton(
                tapKey: menuKey,
                icon: Icons.more_vert_rounded,
                label: menuLabel,
                onTap: () {
                  final box = ctx.findRenderObject() as RenderBox?;
                  if (box == null || !box.hasSize) return;
                  menu(box.localToGlobal(Offset.zero) & box.size);
                },
              ),
            )
          else
            room,
        ],
      ),
    );
  }
}

enum _OnbTop { short, hero, avatar }

/// One onboarding page: blue top, white rounded sheet that scrolls, [footer] pinned above the keyboard.
/// The top (hero art, avatar room) gives its height back when the room gets small.
class OnbShell extends StatelessWidget {
  const OnbShell({
    super.key,
    required this.body,
    this.footer,
    this.title,
    this.sub,
    this.lead,
    this.onBack,
    this.onMenu,
    this.segments = 0,
    this.segment = 0,
    this.scroll,
    this.titleSize = 26,
    this.side = OnbLook.side,
    this.sheetColor = Colors.white,
    this.backLabel = 'Back',
    this.menuLabel = 'Menu',
  })  : _top = _OnbTop.short,
        art = null,
        avatar = null,
        artHeight = 0,
        haloSize = 0,
        heroTop = 0,
       holdForKeyboard = false,
       avatarSize = 0;

  /// Tall top with art on a halo (login, OTP; the role page passes a shorter [heroTop] and smaller art).
  const OnbShell.hero({
    super.key,
    required String this.art,
    required this.body,
    this.footer,
    this.title,
    this.sub,
    this.lead,
    this.onBack,
    this.onMenu,
    this.segments = 0,
    this.segment = 0,
    this.scroll,
    this.titleSize = 25,
    this.side = OnbLook.side,
    this.sheetColor = Colors.white,
    this.backLabel = 'Back',
    this.menuLabel = 'Menu',
    this.artHeight = 230,
    this.haloSize = 250,
    this.heroTop = OnbLook.heroTop,
    this.holdForKeyboard = false,
  })  : _top = _OnbTop.hero,
        avatar = null,
        avatarSize = 0;

  /// Kept for a later screen (no screen uses it today, only its test). [avatar] sits half over the sheet edge (basic details); [lead] goes under it, above the title.
  const OnbShell.avatar({
    super.key,
    required Widget this.avatar,
    required this.body,
    this.footer,
    this.title,
    this.sub,
    this.lead,
    this.onBack,
    this.onMenu,
    this.segments = 0,
    this.segment = 0,
    this.scroll,
    this.titleSize = 23,
    this.side = OnbLook.side,
    this.sheetColor = Colors.white,
    this.backLabel = 'Back',
    this.menuLabel = 'Menu',
    this.avatarSize = 112,
  })  : _top = _OnbTop.avatar,
        art = null,
        artHeight = 0,
        haloSize = 0,
       holdForKeyboard = false,
       heroTop = 0;

  final _OnbTop _top;
  final Widget body;
  final Widget? footer;
  final String? title;
  final String? sub;
  final Widget? lead;
  final VoidCallback? onBack;
  final void Function(Rect anchor)? onMenu;
  final int segments;
  final int segment;
  final ScrollController? scroll;
  final double titleSize;
  final double side;
  final Color sheetColor;
  final String backLabel;
  final String menuLabel;
  final String? art;
  final double artHeight;
  final double haloSize;
  final double heroTop;
  final bool holdForKeyboard;
  final Widget? avatar;
  final double avatarSize;

  static const Key titleKey = ValueKey('ob_title');
  static const Key subKey = ValueKey('ob_sub');
  static const Key sheetKey = ValueKey('onb_sheet');
  static const Key artKey = ValueKey('onb_art');
  static const Key avatarKey = ValueKey('onb_avatar');

  static const double _sheetRoom = 300;
  static const double _heldRoom = 140;
  static const double _keyboardShare = 0.45;
  static const double _artFloor = 70;
  static const double _artFade = 40;
  static const double _avatarFull = 500;
  static const double _avatarGone = 320;
  static const double _avatarTop = 112;

  bool get _header => onBack != null || onMenu != null || segments > 0;

  @override
  Widget build(BuildContext context) {
    final foot = footer;
    final held = holdForKeyboard ? FlowKeyboard.inset(context) : 0.0;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: OnbLook.deep,
        body: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: Stack(
            children: [
              Positioned.fill(
                child: _top == _OnbTop.hero ? const OnbBlue(glow: Alignment(0.7, -0.86), radius: 0.71) : const OnbBlue(),
              ),
              Positioned.fill(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: FlowLook.maxWidth),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: KeyboardShield(child: LayoutBuilder(builder: (c, box) => _ClosedHeight(
                                box: box,
                                held: held,
                                builder: (height) => _page(c, box, height),
                              ),
                            ))),
                        KeyboardDock(
                          safeArea: false,
                          child: DecoratedBox(
                            // One pixel up hides the blue seam between the sheet and the footer.
                            decoration: BoxDecoration(color: sheetColor, boxShadow: [BoxShadow(color: sheetColor, offset: const Offset(0, -1))]),
                            child: foot ?? const _OnbSafeGap(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _page(BuildContext context, BoxConstraints box, double height) {
    final safe = MediaQuery.paddingOf(context).top;
    final headerBottom = OnbHeader.bottomOf(context);
    final minTop = _header ? headerBottom + 12 : safe + 12;
    final shortTop = _header ? headerBottom + 24 : safe + 24;
    // The avatar and its room shrink with the height left, so nothing jumps while the keyboard moves.
    final room = _top == _OnbTop.avatar
        ? ((box.maxHeight - DS.s(_avatarGone)) / (DS.s(_avatarFull) - DS.s(_avatarGone))).clamp(0.0, 1.0)
        : 0.0;
    final avatarBox = DS.s(avatarSize) * room;
    final top = switch (_top) {
      _OnbTop.avatar => minTop + math.max(0.0, safe + _avatarTop - minTop) * room,
      // Taken from the keyboard-closed height only, so the art and sheet never move when the keyboard opens.
      _OnbTop.hero => math.max(minTop, math.min(
          math.min(heroTop, height - DS.s(_sheetRoom)),
          holdForKeyboard
              ? height -
                    MediaQuery.sizeOf(context).height * _keyboardShare -
                    DS.s(_heldRoom)
              : double.infinity,
        )),
      _OnbTop.short => math.max(minTop, math.min(shortTop, box.maxHeight - DS.s(_sheetRoom))),
    };
    final radius = Radius.circular(DS.radius(_top == _OnbTop.hero ? OnbLook.heroSheetRadius : OnbLook.sheetRadius));
    final shape = BorderRadius.only(topLeft: radius, topRight: radius);
    final double under = avatarBox / 2;
    return Stack(
      children: [
        Positioned(left: 0, right: 0, top: 0, height: top + DS.s(haloSize), child: _artLayer(context, top)),
        Positioned(
          key: sheetKey,
          left: 0,
          right: 0,
          top: top,
          bottom: 0,
          child: DecoratedBox(
            decoration: BoxDecoration(color: sheetColor, borderRadius: shape, boxShadow: OnbLook.sheetShadow),
            child: ClipRRect(
              borderRadius: shape,
              child: Padding(
                padding: EdgeInsets.only(top: under),
                child: SingleChildScrollView(
                  controller: scroll,
                  physics: const ClampingScrollPhysics(),
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.only(bottom: DS.s(8)),
                  child: _content(),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: top - avatarBox / 2,
          child: avatar == null
              ? const SizedBox.shrink()
              : Center(
                  child: SizedBox.square(
                    key: avatarKey,
                    dimension: avatarBox,
                    child: FittedBox(child: SizedBox.square(dimension: DS.s(avatarSize), child: avatar)),
                  ),
                ),
        ),
        Positioned(
          left: OnbLook.headerSide,
          right: OnbLook.headerSide,
          top: safe + OnbLook.headerGap,
          child: _header
              ? OnbHeader(onBack: onBack, onMenu: onMenu, segments: segments, segment: segment, backLabel: backLabel, menuLabel: menuLabel)
              : const SizedBox.shrink(),
        ),
      ],
    );
  }

  Widget _artLayer(BuildContext context, double top) {
    final asset = art;
    if (asset == null) return const SizedBox.shrink();
    final ceiling = _header ? OnbHeader.bottomOf(context) : MediaQuery.paddingOf(context).top;
    final bottom = top - DS.s(6);
    final size = math.min(DS.s(artHeight), bottom - ceiling);
    if (size <= DS.s(_artFloor)) return const SizedBox.shrink();
    final shown = ((size - DS.s(_artFloor)) / DS.s(_artFade)).clamp(0.0, 1.0);
    final halo = size * haloSize / artHeight;
    final center = bottom - size / 2;
    return ExcludeSemantics(
      child: Opacity(
        opacity: shown,
        child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: center - halo / 2,
            child: Center(
              child: Container(
                width: halo,
                height: halo,
                decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x29FFFFFF)),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: bottom - size,
            child: Center(
              child: Art3D(key: artKey, asset: asset, size: size, shadowBlur: 8, shadowOffset: const Offset(6, 10), scaled: false),
            ),
          ),
        ],
        ),
      ),
    );
  }

  Widget _content() {
    final t = title;
    final s = sub;
    final l = lead;
    final double above = switch (_top) {
      _OnbTop.hero => titleSize < 25 ? 20 : 26,
      _OnbTop.avatar => 10,
      _OnbTop.short => 24,
    };
    return Padding(
      padding: EdgeInsets.fromLTRB(DS.s(side), DS.s(above), DS.s(side), 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          l != null ? Padding(padding: EdgeInsets.only(bottom: DS.s(20)), child: l) : const SizedBox.shrink(),
          t != null
              ? Padding(
                  padding: EdgeInsets.only(bottom: DS.s(_top == _OnbTop.hero ? 6 : 2)),
                  child: Semantics(header: true, child: Text(t, key: titleKey, style: OnbLook.titleStyle(titleSize))),
                )
              : const SizedBox.shrink(),
          s != null
              ? Padding(
                  padding: EdgeInsets.only(bottom: DS.s(_top == _OnbTop.hero && titleSize >= 25 ? 18 : 14)),
                  child: Text(s, key: subKey, style: OnbLook.subStyle),
                )
              : const SizedBox.shrink(),
          body,
        ],
      ),
    );
  }
}

class _ClosedHeight extends StatefulWidget {
  const _ClosedHeight({
    required this.box,
    required this.held,
    required this.builder,
  });

  final BoxConstraints box;
  final double held;
  final Widget Function(double height) builder;

  @override
  State<_ClosedHeight> createState() => _ClosedHeightState();
}

class _ClosedHeightState extends State<_ClosedHeight> {
  double? _closed;

  @override
  Widget build(BuildContext context) {
    if (widget.held <= 0 || _closed == null)
      _closed = widget.box.maxHeight + widget.held;
    return widget.builder(_closed!);
  }
}

class _OnbSafeGap extends StatelessWidget {
  const _OnbSafeGap();

  @override
  Widget build(BuildContext context) => SizedBox(height: FlowKeyboard.safeBelow(context));
}

class OnbPrimaryButton extends StatelessWidget {
  const OnbPrimaryButton({super.key, required this.label, required this.onTap, this.enabled = true, this.loading = false});

  final String label;
  final VoidCallback? onTap;
  final bool enabled;
  final bool loading;

  @override
  Widget build(BuildContext context) => GradientPillButton(
        tone: ListingTone.indigo,
        label: label,
        onTap: onTap,
        enabled: enabled,
        loading: loading,
        height: OnbLook.buttonHeight,
        fontSize: OnbLook.buttonText,
        shadows: OnbLook.buttonShadow,
      );
}

/// Pinned footer of [OnbShell]: [above], red [hint], the primary pill, [link].
class OnbBottom extends StatelessWidget {
  const OnbBottom({super.key, required this.label, required this.onTap, this.enabled = true, this.loading = false, this.hint, this.above, this.link, this.side = OnbLook.side});

  final String label;
  final VoidCallback? onTap;
  final bool enabled;
  final bool loading;
  final String? hint;
  final Widget? above;
  final Widget? link;
  final double side;

  static const Key buttonKey = ValueKey('ob_next');
  static const Key hintKey = ValueKey('ob_hint');

  @override
  Widget build(BuildContext context) {
    final a = above;
    final h = hint;
    final safe = MediaQuery.viewPaddingOf(context).bottom;
    final bottom = FlowKeyboard.footerGap(context, closed: math.max(DS.s(12), DS.s(30) - safe), open: DS.s(10)) + FlowKeyboard.safeBelow(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(DS.s(side), DS.s(10), DS.s(side), bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (a != null) Padding(padding: EdgeInsets.only(bottom: DS.s(12)), child: a),
          if (h != null && h.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(bottom: DS.s(10)),
              child: Text(h, key: hintKey, textAlign: TextAlign.center, style: Ink3D.text(13, FontWeight.w600, const Color(0xFFB83A40), letterSpacing: 0)),
            ),
          OnbPrimaryButton(key: buttonKey, label: label, onTap: onTap, enabled: enabled, loading: loading),
          ?link,
        ],
      ),
    );
  }
}

/// Field label with the red star of a required field and an optional action at the right edge.
class OnbLabel extends StatelessWidget {
  const OnbLabel(this.text, {super.key, this.required = false, this.trailing, this.top = true});

  final String text;
  final bool required;
  final Widget? trailing;
  final bool top;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(DS.s(2), top ? DS.s(10) : 0, DS.s(2), DS.s(6)),
        child: Row(
          children: [
            Expanded(child: Text.rich(OnbLook.labelSpan(text, OnbLook.labelStyle, required: required))),
            ?trailing,
          ],
        ),
      );
}

/// Navy text action (Skip, Edit).
class OnbTextAction extends StatelessWidget {
  const OnbTextAction({super.key, required this.label, required this.onTap, this.tapKey});

  final String label;
  final VoidCallback? onTap;
  final Key? tapKey;

  @override
  Widget build(BuildContext context) => Tap3D(
        tapKey: tapKey,
        onTap: onTap,
        label: label,
        exclude: true,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: DS.s(32), minWidth: DS.s(44)),
          child: Align(
            alignment: Alignment.centerRight,
            widthFactor: 1,
            heightFactor: 1,
            child: Text(label, style: Ink3D.text(12.5, FontWeight.w600, OnbLook.navy, letterSpacing: 0)),
          ),
        ),
      );
}

/// Tinted card of rows with hairlines between them.
class OnbGroupCard extends StatelessWidget {
  const OnbGroupCard({super.key, required this.children, this.color = OnbLook.tint});

  final List<Widget> children;
  final Color color;

  @override
  Widget build(BuildContext context) => Material(
        color: color,
        borderRadius: DS.circular(20),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const Divider(height: 1, thickness: 1, color: OnbLook.tintLine),
              children[i],
            ],
          ],
        ),
      );
}

/// One row of [OnbGroupCard]: small [label] over [value] (or [child]), [trailing] at the right edge.
class OnbGroupRow extends StatelessWidget {
  const OnbGroupRow({super.key, this.label, this.value, this.child, this.trailing, this.required = false, this.onTap, this.placeholder = false});

  final String? label;
  final String? value;
  final Widget? child;
  final Widget? trailing;
  final bool required;
  final VoidCallback? onTap;
  final bool placeholder;

  @override
  Widget build(BuildContext context) {
    final l = label;
    final v = value;
    final t = trailing;
    final row = Padding(
      padding: DS.sym(h: 16, v: 13),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (l != null) Text.rich(OnbLook.labelSpan(l, OnbLook.captionStyle, required: required)),
                if (v != null) Text(v, style: placeholder ? OnbLook.hintStyle : OnbLook.valueStyle),
                ?child,
              ],
            ),
          ),
          if (t != null) Padding(padding: EdgeInsets.only(left: DS.s(10)), child: t),
        ],
      ),
    );
    return onTap == null ? row : InkWell(onTap: onTap, child: row);
  }
}

enum OnbBoxLook { outline, tinted, raised }

/// Big input box. [outline]: royal border with the label inside; [tinted]: soft filled field or picker;
/// [raised]: white box with a shadow (login number). Give a text field [decoration] and [OnbLook.valueStyle].
class OnbInputBox extends StatefulWidget {
  const OnbInputBox({
    super.key,
    required this.child,
    this.look = OnbBoxLook.outline,
    this.label,
    this.required = false,
    this.focusNode,
    this.bad = false,
    this.locked = false,
    this.minHeight,
    this.counter,
    this.trailing,
    this.onTap,
    this.idleEdge,
  });

  final Widget child;
  final OnbBoxLook look;
  final Color? idleEdge;
  final String? label;
  final bool required;
  final FocusNode? focusNode;
  final bool bad;
  final bool locked;
  final double? minHeight;
  final Widget? counter;
  final Widget? trailing;
  final VoidCallback? onTap;

  static const Color errorLine = Color(0xFFE0525C);

  static EdgeInsets get fieldScrollPadding => EdgeInsets.all(DS.s(FlowLook.scrollPad + 40));

  static InputDecoration decoration(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: OnbLook.hintStyle,
        isDense: true,
        isCollapsed: true,
        filled: false,
        counterText: '',
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        disabledBorder: InputBorder.none,
        errorBorder: InputBorder.none,
        focusedErrorBorder: InputBorder.none,
        contentPadding: EdgeInsets.symmetric(vertical: DS.s(2)),
      );

  @override
  State<OnbInputBox> createState() => _OnbInputBoxState();
}

class _OnbInputBoxState extends State<OnbInputBox> {
  @override
  void initState() {
    super.initState();
    widget.focusNode?.addListener(_onFocus);
  }

  @override
  void didUpdateWidget(covariant OnbInputBox old) {
    super.didUpdateWidget(old);
    if (old.focusNode != widget.focusNode) {
      old.focusNode?.removeListener(_onFocus);
      widget.focusNode?.addListener(_onFocus);
    }
  }

  @override
  void dispose() {
    widget.focusNode?.removeListener(_onFocus);
    super.dispose();
  }

  void _onFocus() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final look = widget.look;
    final focus = (widget.focusNode?.hasFocus ?? false) && !widget.locked;
    final Color edge = widget.bad
        ? OnbInputBox.errorLine
        : !widget.locked && (look == OnbBoxLook.outline || focus)
            ? OnbLook.royal
            : widget.idleEdge ?? Colors.transparent;
    final fill = widget.locked || look == OnbBoxLook.tinted ? OnbLook.tint : Colors.white;
    final glow = !widget.locked && !widget.bad && (focus || look == OnbBoxLook.outline);
    final l = widget.label;
    final t = widget.trailing;
    final c = widget.counter;
    final min = widget.minHeight ??
        switch (look) {
          OnbBoxLook.outline => 56.0,
          OnbBoxLook.tinted => 50.0,
          OnbBoxLook.raised => 58.0,
        };
    final area = widget.minHeight != null && widget.minHeight! > 80;
    final column = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (l != null) Text.rich(OnbLook.labelSpan(l, OnbLook.captionStyle, required: widget.required)),
        widget.child,
        if (c != null) Align(alignment: Alignment.centerRight, child: c),
      ],
    );
    final box = Container(
      constraints: BoxConstraints(minHeight: DS.s(min)),
      padding: DS.sym(h: look == OnbBoxLook.raised ? 18 : 16, v: area ? 15 : (look == OnbBoxLook.outline ? 9 : 8)),
      alignment: area ? Alignment.topLeft : Alignment.centerLeft,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: DS.circular(look == OnbBoxLook.tinted ? 18 : 20),
        border: Border.all(color: edge, width: DS.s(2)),
        boxShadow: glow ? OnbLook.focusGlow : (look == OnbBoxLook.raised && !widget.locked ? OnbLook.fieldShadow : null),
      ),
      child: Row(
        crossAxisAlignment: area ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          Expanded(child: column),
          if (t != null) Padding(padding: EdgeInsets.only(left: DS.s(10)), child: t),
        ],
      ),
    );
    final tap = widget.onTap ?? (widget.focusNode == null || widget.locked ? null : widget.focusNode!.requestFocus);
    if (tap == null) return box;
    return GestureDetector(behavior: HitTestBehavior.opaque, onTap: tap, child: box);
  }
}
