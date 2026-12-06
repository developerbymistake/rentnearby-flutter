import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../config/app_frame.dart';
import '../../utils/input_formatters.dart';
import '../tokens/home_tokens.dart';
import '../tokens/alpha_tokens.dart';
import '../tokens/card_tokens.dart';
import '../tokens/design_colors.dart';
import '../tokens/design_scale.dart';
import '../tokens/listing_palette.dart';
import 'app_sheet.dart';
import 'art_3d.dart';
import 'buttons_kit.dart';
import 'list_rows_3d.dart';
import 'motion_kit.dart';
import 'option_tile.dart';
import 'page_header_3d.dart';
import 'pill_buttons_3d.dart';
import 'pill_field.dart';
import 'template_calendar.dart';

// Shared create-flow kit (plans, events, taxi and stay date steps). Extracted from the post wizard parts
// (WizardQuestion -> QuestionBlock, WizardNote -> InfoNote, WizardProgress -> FlowStepBar, WizardBottomBar -> FlowCta)
// plus PillPickerField / StepperField / ToneSegmentControl; mock CSS units are design units through DS.

abstract final class FlowLook {
  static const double maxWidth = AppFrame.tabletMaxWidth;
  static const double ctaHeight = 60;
  static const double rowRadius = 18;
  static const double rowMinHeight = 72;
  static const double compactBody = 140;
  static const double heroNotch = 54;
  static const double cardNotch = 44;
  static const double inputMin = 64;
  static const double inputPadV = 20;
  static const double inputLine = 1.4;
  static const double scrollPad = 24;

  /// Room a focused one-line [BigInputField] needs to keep its caret in view: field height plus scroll padding on both sides.
  static double caretRoom(BuildContext context) {
    final line = MediaQuery.textScalerOf(context).scale(PillField.textStyle.fontSize ?? 0) * inputLine;
    return math.max(DS.s(inputMin), line + DS.s(inputPadV * 2)) + DS.s(scrollPad * 2);
  }

  static LinearGradient pageGradient([ListingTone? tone]) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: const [0, 0.38, 1],
        colors: identical(tone, ListingTone.forest)
            ? [ListingPalette.forest.page, ListingPalette.forest.tint, ListingPalette.forest.tint]
            : [DesignColors.brandButton, DesignColors.brandTint, DesignColors.scaffold],
      );

  static List<BoxShadow> cardIdle() => DS.shadows(const [BoxShadow(color: Color(0x243C4696), offset: Offset(0, 6), blurRadius: 16)]);

  static List<BoxShadow> cardSelected(ListingTone tone) =>
      DS.shadows([BoxShadow(color: tone.g2.withValues(alpha: 0.28), offset: const Offset(0, 8), blurRadius: 20)]);

  static List<BoxShadow> input() => DS.shadows(const [BoxShadow(color: Color(0x14000000), offset: Offset(0, 3), blurRadius: 10)]);
}

/// Keyboard facts of the create flow (ARCH 8 keyboard rules); the ONLY keyboard-aware widget is [KeyboardDock].
abstract final class FlowKeyboard {
  /// The keyboard of this page: 0 while a sheet or a dialog is on top (that route owns the keyboard).
  static double inset(BuildContext context) => ModalRoute.isCurrentOf(context) ?? true ? MediaQuery.viewInsetsOf(context).bottom : 0.0;

  static bool isOpen(BuildContext context) => inset(context) > 0;

  /// Rule 1: the gap under a docked CTA, [closed] while the keyboard is inside the safe area, then shrinking 1:1 as it
  /// rises until [open] is left; continuous in the inset, so the CTA never steps on the first or last keyboard frame.
  static double footerGap(BuildContext context, {required double closed, required double open}) {
    final rise = math.max(0.0, inset(context) - MediaQuery.viewPaddingOf(context).bottom);
    return math.max(open, closed - rise);
  }

  /// The part of the bottom safe area the keyboard does not cover (what a `safeArea: false` dock child pads itself).
  static double safeBelow(BuildContext context) => math.max(0.0, MediaQuery.viewPaddingOf(context).bottom - inset(context));

  /// Rule 6: submit unfocuses and waits for the inset to reach 0 before a dialog (capped wait).
  static Future<void> closeAndSettle(BuildContext context, {Duration max = const Duration(milliseconds: 700)}) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final view = View.maybeOf(context);
    if (view == null) return;
    final end = DateTime.now().add(max);
    while (view.viewInsets.bottom > 0 && DateTime.now().isBefore(end)) {
      await WidgetsBinding.instance.endOfFrame;
      await Future<void>.delayed(const Duration(milliseconds: 16));
    }
  }
}

/// Rule 1: the footer rides the keyboard by the raw per-frame inset (no second animation); never below the safe area.
/// Only the page on top rides: under a sheet or a dialog the keyboard belongs to that route and the page stays still.
/// With [safeArea] false the child keeps its own safe-area padding (MediaQuery padding, which is 0 under a keyboard).
class KeyboardDock extends StatelessWidget {
  const KeyboardDock({super.key, required this.child, this.safeArea = true});

  final Widget child;
  final bool safeArea;

  @override
  Widget build(BuildContext context) {
    final inset = FlowKeyboard.inset(context);
    final bottom = safeArea ? math.max(inset, MediaQuery.viewPaddingOf(context).bottom) : inset;
    return Padding(padding: EdgeInsets.only(bottom: bottom), child: child);
  }
}

/// A page body under it sees no keyboard inset, so nothing in it rebuilds while the keyboard moves; pair it with a
/// [KeyboardDock] footer on a `resizeToAvoidBottomInset: false` page.
class KeyboardShield extends StatelessWidget {
  const KeyboardShield({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return MediaQuery(data: mq.copyWith(viewInsets: mq.viewInsets.copyWith(bottom: 0)), child: child);
  }
}

class _FlowCompact extends InheritedWidget {
  const _FlowCompact({required this.compact, required super.child});

  final bool compact;

  @override
  bool updateShouldNotify(_FlowCompact oldWidget) => oldWidget.compact != compact;
}

/// One create-flow page: fixed header and step bar, an optional question, the body viewport that ENDS at the dock
/// (so `showOnScreen` keeps the caret above the CTA), and the footer inside [KeyboardDock]. Centred at max width 640.
class CreateFlowScaffold extends StatelessWidget {
  const CreateFlowScaffold({
    super.key,
    required this.tone,
    required this.title,
    this.stepIndex,
    this.stepCount = 0,
    this.question,
    required this.body,
    required this.footer,
    this.onBack,
    this.background,
    this.trailing,
    this.keepStepRoom = false,
    this.largeHeader = false,
    this.subtitle,
  });

  final ListingTone tone;
  final String title;
  final int? stepIndex;
  final int stepCount;
  /// Keeps the step-bar row height when [stepCount] is 0, so a gate page's question sits where the next step's does.
  final bool keepStepRoom;
  final Widget? question;
  final Widget body;
  final Widget footer;
  final VoidCallback? onBack;
  final Gradient? background;
  final Widget? trailing;
  final bool largeHeader;
  final String? subtitle;

  /// Rule 5: with the keyboard open and less than `DS.s(140)` left for the body, the question drops art, sub-line and top
  /// gap; when the body room is still below [FlowLook.caretRoom] the question scrolls away with the body.
  static bool compactOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_FlowCompact>()?.compact ?? false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: DesignColors.scaffold,
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: background ?? FlowLook.pageGradient(tone)),
        child: SafeArea(
          bottom: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: FlowLook.maxWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FlowHeader(tone: tone, title: title, onBack: onBack, trailing: trailing, large: largeHeader, subtitle: subtitle),
                  if (stepCount > 0)
                    FlowStepBar(tone: tone, count: stepCount, index: stepIndex ?? 0)
                  else if (keepStepRoom)
                    SizedBox(height: FlowStepBar.rowHeight),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, box) {
                        final compact = FlowKeyboard.inset(context) > 0 && box.maxHeight - DS.s(150) < DS.s(FlowLook.compactBody);
                        final room = FlowLook.caretRoom(context);
                        return _FlowCompact(
                          compact: compact,
                          child: NotificationListener<OverscrollIndicatorNotification>(
                            onNotification: (n) {
                              if (n.depth != 0) return false;
                              n.disallowIndicator();
                              return true;
                            },
                            child: CustomScrollView(
                              primary: false,
                              physics: compact ? const ClampingScrollPhysics() : const NeverScrollableScrollPhysics(),
                              slivers: [
                                SliverToBoxAdapter(child: question),
                                SliverLayoutBuilder(builder: (context, c) {
                                  final left = math.max(0.0, c.viewportMainAxisExtent - c.precedingScrollExtent);
                                  final carry = compact && left < room;
                                  return SliverToBoxAdapter(child: SizedBox(height: carry ? c.viewportMainAxisExtent : left, child: body));
                                }),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  KeyboardDock(child: footer),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class FlowHeader extends StatelessWidget {
  const FlowHeader({super.key, required this.tone, required this.title, this.onBack, this.trailing, this.large = false, this.subtitle});

  final ListingTone tone;
  final String title;
  final VoidCallback? onBack;
  final Widget? trailing;

  /// The big left title of the Friends page instead of the small centred one.
  final bool large;

  /// Line under the large title; the header then grows with the text.
  final String? subtitle;

  static const Key backKey = ValueKey('flow_back');

  @override
  Widget build(BuildContext context) {
    final size = PageHeader3D.buttonSize;
    final back = onBack ?? () => Navigator.of(context).maybePop();
    final tip = MaterialLocalizations.of(context).backButtonTooltip;
    final sub = large ? subtitle : null;
    Widget heading = large
        ? FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(title,
                maxLines: 1, softWrap: false, style: Ink3D.text(MediaQuery.sizeOf(context).width < 340 ? 24 : 28, FontWeight.w700, Ink3D.title, height: 1.2)),
          )
        : Text(title, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(17, FontWeight.w700, Ink3D.title));
    if (sub != null) {
      heading = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading,
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(sub, maxLines: 1, softWrap: false, style: Ink3D.text(14, FontWeight.w400, Ink3D.sub, letterSpacing: 0, height: 1.35)),
          ),
        ],
      );
    }
    return Padding(
      padding: DS.insets(l: 18, t: 8, r: 18),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: size, maxHeight: sub == null && !(large && trailing != null) ? size : double.infinity),
        child: Row(
          children: [
            Tap3D(
              key: backKey,
              onTap: back,
              label: tip,
              exclude: true,
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: DS.shadows(Ink3D.softShadow, scaled: false)),
                child: Icon(Icons.chevron_left_rounded, size: HeaderButton3D.art, color: tone.text),
              ),
            ),
            if (large) SizedBox(width: DS.gh(12)),
            Expanded(child: Semantics(header: true, child: heading)),
            if (!large) SizedBox(width: size, height: size, child: trailing),
            if (large && trailing != null) ...[SizedBox(width: DS.gh(10)), trailing!],
          ],
        ),
      ),
    );
  }
}

/// Segmented progress (mock `.seg`): height 4, gap 5, radius 3; done and current segments use the tone gradient.
class FlowStepBar extends StatelessWidget {
  const FlowStepBar({super.key, required this.tone, required this.count, required this.index, this.inline = false});

  final ListingTone tone;
  final int count;
  final int index;

  /// Only the segments, to sit beside a back button on the same line.
  final bool inline;

  static int debugBuilds = 0;

  static double get rowHeight => DS.gv(16) + DS.s(4);

  @override
  Widget build(BuildContext context) {
    assert(() {
      debugBuilds++;
      return true;
    }());
    return RepaintBoundary(
      child: Semantics(
        label: 'Step ${index + 1} of $count',
        child: Container(
          height: inline ? null : rowHeight,
          alignment: inline ? null : Alignment.bottomCenter,
          padding: inline ? EdgeInsets.zero : DS.insets(l: 18, r: 18),
          child: Row(
            children: [
              for (var i = 0; i < count; i++) ...[
                if (i > 0) Gap.h(5),
                Expanded(
                  child: Container(
                    height: DS.s(4),
                    decoration: BoxDecoration(
                      gradient: i <= index ? tone.gradient : null,
                      color: i <= index ? null : tone.haloBase.withValues(alpha: Alpha.soft),
                      borderRadius: DS.circular(3),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Question with art on the right (mock `.q`): heading in the wizard heading style, grey sub-line, 3D art 88 + halo 86.
class QuestionBlock extends StatelessWidget {
  const QuestionBlock({super.key, required this.title, required this.sub, this.art, required this.tone, this.subSpans});

  final String title;
  final String sub;

  /// Replaces [sub] when set: same style, spans may colour a part.
  final List<InlineSpan>? subSpans;
  final String? art;
  final ListingTone tone;

  static const Key artKey = ValueKey('question_art');
  static const Key subKey = ValueKey('question_sub');

  @override
  Widget build(BuildContext context) {
    final compact = CreateFlowScaffold.compactOf(context);
    final a = art;
    final showArt = a != null && !compact;
    return Padding(
      padding: DS.gapInsets(l: 20, t: compact ? 0 : 30, r: 20),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Padding(
            padding: DS.insets(r: showArt ? 104 : 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(header: true, child: Text(title, style: Ink3D.text(26, FontWeight.w700, Ink3D.title, height: 1.25, letterSpacing: 0))),
                if (!compact) ...[
                  Gap.v(6),
                  () {
                    final style = Ink3D.text(14.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0);
                    final spans = subSpans;
                    return spans == null ? Text(sub, key: subKey, style: style) : Text.rich(TextSpan(children: spans), key: subKey, style: style);
                  }(),
                ],
              ],
            ),
          ),
          if (showArt)
            Positioned(
              right: DS.s(-4),
              top: DS.s(-20),
              child: ExcludeSemantics(
                child: Art3D(
                  key: artKey,
                  asset: a,
                  size: 88,
                  halo: 86,
                  haloColor: tone.haloBase.withValues(alpha: ListingPalette.haloAlpha),
                  shadowOffset: const Offset(5, 8),
                  shadowBlur: 6,
                  shadowAlpha: 0.28,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Info box (mock `.info`): white at 75%, radius 18, the "i" dot 30, optional link.
class InfoNote extends StatelessWidget {
  const InfoNote({super.key, required this.text, this.tone, this.linkLabel, this.onLink});

  final String text;
  final ListingTone? tone;
  final String? linkLabel;
  final VoidCallback? onLink;

  @override
  Widget build(BuildContext context) {
    final t = tone ?? ListingTone.indigo;
    final link = linkLabel;
    return Container(
      padding: DS.all(16),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: Alpha.v75), borderRadius: DS.circular(FlowLook.rowRadius)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: DS.s(30),
            height: DS.s(30),
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            child: Text('i', style: Ink3D.text(14, FontWeight.w700, t.text)),
          ),
          Gap.h(12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text, style: Ink3D.text(14, FontWeight.w400, Ink3D.grey, height: 1.5, letterSpacing: 0)),
                if (link != null) ...[
                  Gap.v(8),
                  Tap3D(onTap: onLink, label: link, child: Text(link, style: Ink3D.text(14, FontWeight.w700, t.text, letterSpacing: 0))),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Tips heading (mock `.tt`) in the field label role.
class TipsTitle extends StatelessWidget {
  const TipsTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(padding: DS.gapInsets(l: 2, t: 26, r: 2, b: 12), child: FieldLabel(text, first: true));
}

/// One tip line (mock `.tip`): white icon circle 34 and the grey line.
class TipRow extends StatelessWidget {
  const TipRow({super.key, required this.text, this.icon = Icons.check_rounded, required this.tone});

  final String text;
  final IconData icon;
  final ListingTone tone;

  @override
  Widget build(BuildContext context) => Padding(
        padding: DS.gapInsets(b: 10),
        child: Row(
          children: [
            Container(
              width: DS.s(34),
              height: DS.s(34),
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: DS.shadows(const [BoxShadow(color: Color(0x14000000), offset: Offset(0, 1), blurRadius: 4)]),
              ),
              child: Icon(icon, size: DS.s(18), color: tone.g2),
            ),
            Gap.h(12),
            Expanded(child: Text(text, style: Ink3D.text(14, FontWeight.w400, Ink3D.grey, letterSpacing: 0))),
          ],
        ),
      );
}

/// Big text field (mock `.inp`, `.ta`): min height 64, radius 18, tone border when focused. The text lives only in the
/// [controller]; nothing here is reactive state.
class BigInputField extends StatefulWidget {
  const BigInputField({
    super.key,
    required this.controller,
    required this.tone,
    this.hint,
    this.leadingArt,
    this.leadingIcon,
    this.maxLength = 60,
    this.multiline = false,
    this.action = TextInputAction.next,
    this.onSubmitted,
    this.focusNode,
    this.errorText,
    this.autofocus = false,
    this.fieldKey,
  });

  final TextEditingController controller;
  final ListingTone tone;
  final String? hint;
  final String? leadingArt;
  final IconData? leadingIcon;
  final int maxLength;
  final bool multiline;
  final TextInputAction action;
  final ValueChanged<String>? onSubmitted;
  final FocusNode? focusNode;
  final String? errorText;
  final bool autofocus;
  final Key? fieldKey;

  @override
  State<BigInputField> createState() => _BigInputFieldState();
}

class _BigInputFieldState extends State<BigInputField> {
  FocusNode? _own;

  VoidCallback? _cancelFocus;

  FocusNode get _focus => widget.focusNode ?? (_own ??= FocusNode());

  void _armFocus() {
    if (!widget.autofocus || _cancelFocus != null) return;
    _cancelFocus = AppSheet.focusWhenOpen(context, _focus);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _armFocus();
  }

  @override
  void didUpdateWidget(BigInputField old) {
    super.didUpdateWidget(old);
    if (!old.autofocus && widget.autofocus) _armFocus();
  }

  @override
  void dispose() {
    _cancelFocus?.call();
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tone;
    final err = widget.errorText;
    OutlineInputBorder border(Color c) =>
        OutlineInputBorder(borderRadius: DS.circular(FlowLook.rowRadius), borderSide: BorderSide(color: c, width: DS.s(2)));
    final art = widget.leadingArt;
    final icon = widget.leadingIcon;
    final Widget? prefix = art != null
        ? PillField.art(art, size: 26)
        : icon != null
            ? Padding(padding: EdgeInsets.only(left: DS.s(14), right: DS.s(8)), child: Icon(icon, size: DS.s(22), color: t.g2))
            : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(borderRadius: DS.circular(FlowLook.rowRadius), boxShadow: FlowLook.input()),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: DS.s(FlowLook.inputMin)),
            child: TextField(
              key: widget.fieldKey,
              controller: widget.controller,
              focusNode: _focus,
              textInputAction: widget.multiline ? TextInputAction.newline : widget.action,
              keyboardType: widget.multiline ? TextInputType.multiline : TextInputType.text,
              textCapitalization: TextCapitalization.sentences,
              minLines: widget.multiline ? 5 : 1,
              maxLines: widget.multiline ? 12 : 1,
              maxLength: widget.maxLength,
              maxLengthEnforcement: MaxLengthEnforcement.enforced,
              inputFormatters: noEmojiInputFormatters,
              onSubmitted: widget.onSubmitted,
              scrollPadding: EdgeInsets.all(DS.s(FlowLook.scrollPad)),
              style: PillField.textStyle.copyWith(height: FlowLook.inputLine),
              decoration: InputDecoration(
                isDense: true,
                filled: true,
                fillColor: Colors.white,
                counterText: '',
                hintText: widget.hint,
                hintStyle: Ink3D.text(15, FontWeight.w400, Form3D.hint, letterSpacing: 0),
                prefixIcon: prefix,
                prefixIconConstraints: BoxConstraints(minWidth: DS.s(40), minHeight: DS.s(40)),
                contentPadding: EdgeInsets.symmetric(horizontal: DS.s(16), vertical: DS.s(widget.multiline ? 16 : FlowLook.inputPadV)),
                enabledBorder: border(err != null ? Form3D.error : Form3D.outline),
                focusedBorder: border(err != null ? Form3D.error : t.g2),
                border: border(Form3D.outline),
              ),
            ),
          ),
        ),
        if (err != null) FieldMessage(error: err),
      ],
    );
  }
}

/// A tall white row (mock `.row2` / `.chs`): radius 18, min height 72, grows with text; leading tile, title, sub-line
/// and a trailing slot (radio, chevron, pill or value).
class TallRow extends StatelessWidget {
  const TallRow({
    super.key,
    required this.title,
    this.sub,
    this.leading,
    this.trailing,
    this.selected = false,
    this.enabled = true,
    required this.tone,
    this.onTap,
    this.semanticsLabel,
    this.titleMark,
  });

  final String title;
  final String? sub;
  final Widget? leading;
  final Widget? trailing;
  final bool selected;
  final bool enabled;
  final ListingTone tone;
  final VoidCallback? onTap;
  final String? semanticsLabel;

  /// Letters of [title] (start, end) drawn in the app blue, same weight and size.
  final (int, int)? titleMark;

  Widget _title() {
    final style = Ink3D.text(16, FontWeight.w700, enabled ? Ink3D.title : Ink3D.hint, letterSpacing: 0);
    final m = titleMark;
    if (m == null || m.$2 <= m.$1 || m.$2 > title.length) return Text(title, style: style);
    return Text.rich(TextSpan(style: style, children: [
      TextSpan(text: title.substring(0, m.$1)),
      TextSpan(text: title.substring(m.$1, m.$2), style: TextStyle(color: ListingTone.indigo.text)),
      TextSpan(text: title.substring(m.$2)),
    ]));
  }

  @override
  Widget build(BuildContext context) {
    final s = sub;
    final row = Container(
      constraints: BoxConstraints(minHeight: DS.s(FlowLook.rowMinHeight)),
      padding: DS.sym(h: 14, v: 12),
      decoration: BoxDecoration(
        color: selected ? Color.lerp(Colors.white, tone.g2, 0.06) : Colors.white,
        borderRadius: DS.circular(FlowLook.rowRadius),
        border: Border.all(color: selected ? tone.g2 : Colors.transparent, width: DS.s(2)),
        boxShadow: selected ? FlowLook.cardSelected(tone) : FlowLook.cardIdle(),
      ),
      child: Row(
        children: [
          if (leading != null) ...[leading!, Gap.h(14)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _title(),
                if (s != null && s.isNotEmpty) ...[
                  Gap.v(2),
                  Text(s, style: Ink3D.text(13, FontWeight.w400, enabled ? Ink3D.sub : Ink3D.hint, height: 1.35, letterSpacing: 0)),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[Gap.h(10), trailing!],
        ],
      ),
    );
    return Semantics(
      button: onTap != null,
      selected: selected,
      enabled: enabled,
      label: semanticsLabel,
      child: onTap == null ? row : Tap3D(onTap: enabled ? onTap : null, child: row),
    );
  }
}

/// Art tile of a tall row (mock `.ib`): 62 square, radius 18, tone at 12%, art 52.
class RowArtTile extends StatelessWidget {
  const RowArtTile({super.key, required this.art, required this.tone, this.alpha = 1});

  final String art;
  final ListingTone tone;
  final double alpha;

  @override
  Widget build(BuildContext context) => Container(
        width: DS.s(62),
        height: DS.s(62),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: tone.tint, borderRadius: DS.circular(FlowLook.rowRadius)),
        child: Opacity(
          opacity: alpha.clamp(0, 1).toDouble(),
          child: Art3D(asset: art, size: 52, shadowOffset: const Offset(3, 5), shadowBlur: 4, shadowAlpha: 0.28),
        ),
      );
}

/// Clay option card with a radio (frames 5, 6, 7). States: idle, selected, locked (dashed radio + lock glyph, still tappable
/// so the screen can explain why), disabled (onTap null).
class ChoiceRadioCard extends StatelessWidget {
  const ChoiceRadioCard({
    super.key,
    required this.title,
    this.sub,
    this.art,
    this.artAlpha = 1,
    required this.selected,
    this.locked = false,
    this.tag,
    required this.tone,
    required this.onTap,
    this.leading,
  });

  final String title;
  final String? sub;
  final String? art;
  final double artAlpha;
  final bool selected;
  final bool locked;
  final String? tag;
  final ListingTone tone;
  final VoidCallback? onTap;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final a = art;
    final t = tag;
    return Padding(
      padding: DS.gapInsets(b: 12),
      child: TallRow(
        tone: tone,
        title: title,
        sub: sub,
        selected: selected && !locked,
        enabled: onTap != null,
        onTap: onTap,
        semanticsLabel: [title, ?sub, if (locked) 'locked'].join(', '),
        leading: leading ?? (a == null ? null : RowArtTile(art: a, tone: tone, alpha: locked ? math.min(artAlpha, 0.6) : artAlpha)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (t != null) ...[PlusTag(label: t), Gap.h(8)],
            _Radio(selected: selected && !locked, locked: locked, tone: tone),
          ],
        ),
      ),
    );
  }
}

class _Radio extends StatelessWidget {
  const _Radio({required this.selected, required this.locked, required this.tone});

  final bool selected;
  final bool locked;
  final ListingTone tone;

  static const Color _idle = Color(0xFFB9BED8);

  @override
  Widget build(BuildContext context) {
    final size = DS.s(24);
    if (locked) return Icon(Icons.lock_rounded, size: DS.s(20), color: _idle);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        border: Border.all(color: selected ? tone.g2 : _idle, width: DS.s(2)),
      ),
      child: selected
          ? Center(child: Container(width: size * 0.45, height: size * 0.45, decoration: BoxDecoration(shape: BoxShape.circle, color: tone.g2)))
          : null,
    );
  }
}

/// Small dark tag with the Plus word (mock `.plus`), in the existing chip text role.
class PlusTag extends StatelessWidget {
  const PlusTag({super.key, this.label = 'PLUS'});

  final String label;

  static const Color fill = Color(0xFF17262A);
  static const Color ink = Color(0xFFFFD66B);

  @override
  Widget build(BuildContext context) => Container(
        padding: DS.sym(h: 8, v: 2),
        decoration: BoxDecoration(color: fill, borderRadius: DS.circular(10)),
        child: Text(label, maxLines: 1, style: Ink3D.text(10, FontWeight.w700, ink, letterSpacing: 0.4)),
      );
}

class QuickPick {
  const QuickPick({required this.id, required this.label});

  final String id;
  final String label;
}

/// Quick picks (mock `.chips`): the existing ChoicePill in a Wrap, so they wrap at 320 dp or text 1.3.
class QuickPickChips extends StatelessWidget {
  const QuickPickChips({super.key, required this.picks, this.selectedId, required this.onPick, required this.tone});

  final List<QuickPick> picks;
  final String? selectedId;
  final ValueChanged<QuickPick> onPick;
  final ListingTone tone;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: DS.gh(8),
        runSpacing: DS.gv(8),
        children: [
          for (final p in picks)
            ChoicePill(key: ValueKey('quick_${p.id}'), tone: tone, label: p.label, leadingArt: ListingArt.calendar, selected: p.id == selectedId, onTap: () => onPick(p)),
        ],
      );
}

/// Date field (mock `.dts` / `.two2 .fld`) = the existing raised PillPickerField with the calendar art.
class DateFieldPill extends StatelessWidget {
  const DateFieldPill({super.key, required this.tone, this.value, required this.hint, required this.onTap, this.label, this.art = ListingArt.calendar});

  final ListingTone tone;
  final String? value;
  final String hint;
  final VoidCallback onTap;
  final String? label;
  final String art;

  @override
  Widget build(BuildContext context) => PillPickerField(tone: tone, onTap: onTap, label: label, value: value, hint: hint, leadingArt: art, raised: true);
}

/// Count picker (frame 4): the glossy circle with the number and a slider under it. The value lives in a local notifier
/// while dragging (no reactive state per tick); [onChangeEnd] commits.
class GlossyCountSlider extends StatefulWidget {
  const GlossyCountSlider({
    super.key,
    required this.value,
    this.min = 1,
    this.max = 50,
    required this.onChanged,
    required this.onChangeEnd,
    required this.tone,
    required this.unitLabel,
  });

  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;
  final ValueChanged<int> onChangeEnd;
  final ListingTone tone;
  final String unitLabel;

  static const Key sliderKey = ValueKey('glossy_slider');

  @override
  State<GlossyCountSlider> createState() => _GlossyCountSliderState();
}

class _GlossyCountSliderState extends State<GlossyCountSlider> {
  late final ValueNotifier<int> _v = ValueNotifier(widget.value.clamp(widget.min, widget.max));

  @override
  void didUpdateWidget(covariant GlossyCountSlider old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _v.value = widget.value.clamp(widget.min, widget.max);
  }

  @override
  void dispose() {
    _v.dispose();
    super.dispose();
  }

  void _set(double d) {
    final n = d.round().clamp(widget.min, widget.max);
    if (n == _v.value) return;
    _v.value = n;
    HapticFeedback.selectionClick();
    widget.onChanged(n);
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tone;
    final circle = DS.s(150);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        RepaintBoundary(
          child: ValueListenableBuilder<int>(
            valueListenable: _v,
            builder: (context, n, _) => Semantics(
              value: '$n ${widget.unitLabel}',
              child: Container(
                width: circle,
                height: circle,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(center: const Alignment(-0.4, -0.56), radius: 0.9, colors: [Color.lerp(t.g2, Colors.white, 0.45)!, t.g2], stops: const [0, 0.72]),
                  boxShadow: [
                    BoxShadow(color: t.g2.withValues(alpha: Alpha.tint), spreadRadius: DS.s(14)),
                    BoxShadow(color: t.g2.withValues(alpha: 0.42), offset: DS.shadowOffset(const Offset(0, 16)), blurRadius: DS.shadowBlur(30)),
                  ],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FittedBox(child: Text('$n', style: Ink3D.text(34, FontWeight.w700, DesignColors.onPrimary, height: 1.2, letterSpacing: 0))),
                    Text(widget.unitLabel, style: Ink3D.text(14, FontWeight.w400, DesignColors.onPrimary, letterSpacing: 0)),
                  ],
                ),
              ),
            ),
          ),
        ),
        Gap.v(34),
        RepaintBoundary(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: DS.s(6),
              activeTrackColor: t.g2,
              inactiveTrackColor: t.haloBase.withValues(alpha: Alpha.soft),
              thumbColor: Ink3D.title,
              overlayColor: t.g2.withValues(alpha: Alpha.tint),
              thumbShape: RoundSliderThumbShape(enabledThumbRadius: DS.s(14)),
            ),
            child: ValueListenableBuilder<int>(
              valueListenable: _v,
              builder: (context, n, _) => Slider(
                key: GlossyCountSlider.sliderKey,
                value: n.toDouble(),
                min: widget.min.toDouble(),
                max: widget.max.toDouble(),
                divisions: math.max(1, widget.max - widget.min),
                label: '$n',
                onChanged: _set,
                onChangeEnd: (d) => widget.onChangeEnd(d.round().clamp(widget.min, widget.max)),
              ),
            ),
          ),
        ),
        Padding(
          padding: DS.sym(h: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('${widget.min}', style: Ink3D.text(13, FontWeight.w400, Ink3D.grey)),
              Text('${widget.max}', style: Ink3D.text(13, FontWeight.w400, Ink3D.grey)),
            ],
          ),
        ),
      ],
    );
  }
}

/// Footer CTA (mock `.foot` + `.cta`): the existing GradientPillButton at height 60, optional back button and a second
/// text action under it. Put it inside the scaffold footer (that is [KeyboardDock]).
class FlowCta extends StatelessWidget {
  const FlowCta({
    super.key,
    required this.label,
    required this.onNext,
    required this.tone,
    this.onBack,
    this.backLabel = '',
    this.loading = false,
    this.secondaryLabel,
    this.onSecondary,
    this.above,
  });

  final String label;
  final VoidCallback? onNext;
  final ListingTone tone;
  final VoidCallback? onBack;
  final String backLabel;
  final bool loading;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  /// Pinned above the CTA inside the dock (the About step write chips, rule 4).
  final Widget? above;

  static const Key nextKey = ValueKey('flow_cta_next');
  static const Key backKey = ValueKey('flow_cta_back');
  static const Key secondaryKey = ValueKey('flow_cta_secondary');

  @override
  Widget build(BuildContext context) {
    final second = secondaryLabel;
    return Padding(
      padding: DS.insets(l: 20, t: 12, r: 20).copyWith(bottom: FlowKeyboard.footerGap(context, closed: DS.s(22), open: DS.s(10))),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (above != null) ...[above!, Gap.v(10)],
          Row(
            children: [
              if (onBack != null) ...[
                Semantics(label: backLabel, button: true, excludeSemantics: true, child: KitRoundButton(key: backKey, icon: Icons.chevron_left_rounded, onTap: onBack, size: 48)),
                Gap.h(12),
              ],
              Expanded(
                child: GradientPillButton(key: nextKey, tone: tone, label: label, loading: loading, enabled: onNext != null, onTap: onNext, height: FlowLook.ctaHeight),
              ),
            ],
          ),
          if (second != null)
            Padding(
              padding: DS.gapInsets(t: 12),
              child: Center(
                child: Tap3D(
                  key: secondaryKey,
                  onTap: onSecondary,
                  label: second,
                  child: Text(second, style: Ink3D.text(14, FontWeight.w700, tone.text, letterSpacing: 0)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Trips-tab start card (mock `.hero`, `.evcard`): gradient card with the notch corner, art popping out on the left,
/// title, one line and a white action pill. Grows with the text.
class CreateHeroCard extends StatelessWidget {
  const CreateHeroCard({
    super.key,
    required this.tone,
    required this.title,
    required this.line,
    required this.art,
    required this.actionLabel,
    required this.onTap,
    this.notch = FlowLook.heroNotch,
    this.tourKey,
  });

  final ListingTone tone;
  final String title;
  final String line;
  final String art;
  final String actionLabel;
  final VoidCallback onTap;
  final double notch;
  final Key? tourKey;

  @override
  Widget build(BuildContext context) {
    final radius = DS.br(BorderRadius.only(
      topLeft: const Radius.circular(CardRadius.corner),
      topRight: Radius.circular(notch),
      bottomLeft: const Radius.circular(CardRadius.corner),
      bottomRight: const Radius.circular(CardRadius.corner),
    ));
    return Semantics(
      button: true,
      label: '$title. $line',
      excludeSemantics: true,
      child: Tap3D(
        onTap: onTap,
        child: Padding(
          key: tourKey,
          padding: EdgeInsets.only(top: DS.s(32)),
          child: Stack(
            fit: StackFit.passthrough,
            clipBehavior: Clip.none,
            children: [
              Container(
                constraints: BoxConstraints(minHeight: DS.s(150)),
                padding: EdgeInsets.fromLTRB(DS.s(132), DS.s(20), DS.s(18), DS.s(18)),
                decoration: BoxDecoration(
                  gradient: tone.gradient,
                  borderRadius: radius,
                  boxShadow: DS.shadows([BoxShadow(color: tone.g2.withValues(alpha: 0.34), offset: const Offset(0, 10), blurRadius: 22)]),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title, style: Ink3D.text(21, FontWeight.w700, Colors.white, letterSpacing: 0)),
                    Gap.v(4),
                    Text(line, style: Ink3D.text(13, FontWeight.w400, Colors.white, height: 1.45, letterSpacing: 0)),
                    Gap.v(12),
                    Container(
                      padding: DS.sym(h: 18, v: 7),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: DS.circular(18)),
                      child: Text(actionLabel, style: Ink3D.text(13, FontWeight.w700, tone.text, letterSpacing: 0)),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: DS.s(6),
                top: DS.s(-32),
                child: ExcludeSemantics(
                  child: Art3D(asset: art, size: 118, halo: 112, haloColor: Colors.white.withValues(alpha: 0.22), shadowOffset: const Offset(5, 8), shadowBlur: 6, shadowAlpha: 0.28),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A row that sits on one line when it fits and stacks its children when it does not (320 dp, text 1.3): request row
/// buttons under the name, E4 date and time pills, the facts row. The text form is the existing [FitOrWrap3D].
class FitOrWrapRow extends StatelessWidget {
  const FitOrWrapRow({super.key, required this.children, this.spacing = 12, this.minChildWidth = 120, this.crossAxisAlignment = CrossAxisAlignment.center});

  final List<Widget> children;
  final double spacing;
  final double minChildWidth;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final need = children.length * DS.s(minChildWidth) * scale + (children.length - 1) * DS.gh(spacing);
        if (need <= box.maxWidth) {
          return Row(
            crossAxisAlignment: crossAxisAlignment,
            children: [
              for (var i = 0; i < children.length; i++) ...[if (i > 0) Gap.h(spacing), Expanded(child: children[i])],
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < children.length; i++) ...[if (i > 0) Gap.v(spacing), children[i]],
          ],
        );
      });
}

/// The body of a create step: a scroll view with the mock body padding; the viewport already ends at the dock.
class FlowBody extends StatelessWidget {
  const FlowBody({super.key, required this.children, this.controller, this.top = 24});

  final List<Widget> children;
  final ScrollController? controller;
  final double top;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        controller: controller,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.manual,
        padding: DS.gapInsets(l: 20, t: top, r: 20, b: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );
}

/// Pinned footer for any screen outside the create shell (taxi, stay, edit): the same dock and CTA.
class PinnedFooter extends StatelessWidget {
  const PinnedFooter({super.key, required this.child, this.surface = false});

  final Widget child;
  final bool surface;

  @override
  Widget build(BuildContext context) {
    final dock = KeyboardDock(child: child);
    if (!surface) return dock;
    return DecoratedBox(decoration: BoxDecoration(color: DesignColors.surface, boxShadow: DS.shadows(Ink3D.topEdge)), child: dock);
  }
}

/// Short-lived helper for an entrance that respects reduce-motion (create success, sheet rows).
Widget flowEntrance(Widget child) => EntranceOnce(child: child);

/// Debounce used by search steps (300 ms, cancel the previous one).
class FlowDebounce {
  FlowDebounce([this.delay = const Duration(milliseconds: 300)]);

  final Duration delay;
  Timer? _t;

  void call(void Function() run) {
    _t?.cancel();
    _t = Timer(delay, run);
  }

  void dispose() => _t?.cancel();
}

/// Full-screen range picker (frame 3b, R3): close / Save on top, "Select range", the chosen range in big text, and the
/// existing `TemplateCalendarGrid` with its range rules. Save stays off until both ends are set and the range is allowed;
/// a range longer than [maxNights] shows [tooLongNote] in the red warning box under the grid. Pops a `DateTimeRange`.
class RangeCalendarPage extends StatefulWidget {
  const RangeCalendarPage({
    super.key,
    required this.tone,
    this.initialStart,
    this.initialEnd,
    required this.first,
    required this.last,
    required this.maxNights,
    required this.title,
    required this.saveLabel,
    required this.tooLongNote,
    required this.formatRange,
    this.stacked = false,
  });

  final ListingTone tone;
  final DateTime? initialStart;
  final DateTime? initialEnd;
  final DateTime first;
  final DateTime last;
  final int maxNights;
  final String title;
  final String saveLabel;
  final String Function(DateTime lastAllowedEnd) tooLongNote;
  final String Function(DateTime? start, DateTime? end) formatRange;

  /// Search S5a-c: months [first]..[last] stacked in one scroll under a fixed header; false = frame 3b (one month, arrows).
  final bool stacked;

  static const Key saveKey = ValueKey('range_save');
  static const Key noteKey = ValueKey('range_too_long');

  static Future<DateTimeRange?> open(BuildContext context, RangeCalendarPage page) =>
      Navigator.of(context, rootNavigator: true).push<DateTimeRange>(MaterialPageRoute(builder: (_) => page, fullscreenDialog: true));

  @override
  State<RangeCalendarPage> createState() => _RangeCalendarPageState();
}

class _RangeCalendarPageState extends State<RangeCalendarPage> {
  late DateTime? _start = widget.initialStart;
  late DateTime? _end = widget.initialEnd;

  DateTime _d(DateTime x) => DateTime(x.year, x.month, x.day);

  bool get _tooLong => _start != null && _end != null && _d(_end!).difference(_d(_start!)).inDays > widget.maxNights;

  bool get _canSave => _start != null && _end != null && !_tooLong;

  Widget _close() {
    void close() => Navigator.of(context).maybePop();
    if (!widget.stacked) return KitRoundButton(icon: Icons.close_rounded, onTap: close);
    final tip = MaterialLocalizations.of(context).closeButtonTooltip;
    return Tooltip(
      message: tip,
      child: Tap3D(
        onTap: close,
        label: tip,
        child: Container(
          width: HeaderButton3D.size,
          height: HeaderButton3D.size,
          decoration: BoxDecoration(color: DesignColors.surface, shape: BoxShape.circle, boxShadow: DS.shadows(Ink3D.softShadow, scaled: false)),
          child: Icon(Icons.close_rounded, size: DS.s(24), color: ListingTone.indigo.text),
        ),
      ),
    );
  }

  Widget _top(ListingTone t) => Row(
        children: [
          _close(),
          const Spacer(),
          Tap3D(
            key: RangeCalendarPage.saveKey,
            onTap: _canSave ? () => Navigator.of(context).pop(DateTimeRange(start: _d(_start!), end: _d(_end!))) : null,
            label: widget.saveLabel,
            child: Padding(
              padding: DS.sym(h: 8, v: 8),
              child: Text(widget.saveLabel, style: Ink3D.text(16, FontWeight.w700, _canSave ? t.text : Ink3D.hint)),
            ),
          ),
        ],
      );

  List<Widget> _heading() => [
        Text(widget.title, style: Ink3D.text(12, FontWeight.w400, Ink3D.grey)),
        Gap.v(2),
        Semantics(
          liveRegion: true,
          child: widget.stacked
              ? FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(widget.formatRange(_start, _end), maxLines: 1, style: Ink3D.text(26, FontWeight.w700, Ink3D.title, height: 1.2, letterSpacing: 0)),
                )
              : Text(widget.formatRange(_start, _end), style: Ink3D.text(30, FontWeight.w700, Ink3D.title, height: 1.2, letterSpacing: 0)),
        ),
      ];

  Widget? _note() {
    final s = _start;
    if (!_tooLong || s == null) return null;
    return Banner3D(
      key: RangeCalendarPage.noteKey,
      kind: BannerKind.bad,
      compact: true,
      art: ListingArt.warning,
      title: widget.tooLongNote(_d(s).add(Duration(days: widget.maxNights))),
      margin: EdgeInsets.only(top: DS.gv(14)),
    );
  }

  TemplateCalendarGrid _grid(ListingTone t) => TemplateCalendarGrid(
        start: _start,
        end: _end,
        min: widget.first,
        max: widget.last,
        single: false,
        tone: t,
        stacked: widget.stacked,
        // Every caller opens the range from today.
        today: widget.first,
        onChange: (a, b) => setState(() {
          _start = a;
          _end = b;
        }),
      );

  Widget _stackedBody(ListingTone t) {
    final note = _note();
    return Padding(
      padding: DS.gapInsets(l: 20, t: 12, r: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _top(t),
          Gap.v(22),
          ..._heading(),
          ?note,
          Gap.v(8),
          Expanded(child: _grid(t)),
        ],
      ),
    );
  }

  Widget _pagedBody(ListingTone t) => ListView(
        padding: DS.gapInsets(l: 20, t: 12, r: 20, b: 24),
        children: [
          _top(t),
          Gap.v(22),
          ..._heading(),
          Gap.v(18),
          _grid(t),
          ?_note(),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final t = widget.tone;
    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: widget.stacked ? DesignColors.surface : DesignColors.scaffold,
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: FlowLook.maxWidth),
            child: widget.stacked ? _stackedBody(t) : _pagedBody(t),
          ),
        ),
      ),
    );
  }
}
