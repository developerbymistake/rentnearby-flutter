import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:bakhli/design/tokens/design_colors.dart';

import '../tokens/listing_palette.dart';
import 'account_kit.dart';
import 'art_3d.dart';
import 'pill_buttons_3d.dart';
import 'skeleton_3d.dart';
import '../tokens/design_scale.dart';
import '../tokens/card_tokens.dart';

class PlanInk {
  const PlanInk._();

  static const Color good = Color(0xFF2E7D32);
  static const Color bad = Color(0xFFD93F47);
  static const Color warn = Color(0xFFB9770E);
  static const Color muted = Color(0xFF767676);
  static const Color label = Color(0xFF4A6572);
  static const Color headRow = DesignColors.scaffold;
  static const Color line = Color(0xFFEEF0F4);
  static const Color number = Color(0xFF9A9A9A);
  static const Color copy = Color(0xFF6A6A6A);
  static const Color bone = Color(0xFFE6E8EF);

  static const Color statusGood = Color(0xFF2EA050);
  static const Color statusBad = Color(0xFFD93F47);
  static const Color statusWarn = Color(0xFFE69114);
  static const Color statusGrey = Color(0xFF8C92A0);

  static const LinearGradient check = LinearGradient(colors: [Color(0xFF66BB6A), Color(0xFF2E7D32)], begin: Alignment.topLeft, end: Alignment.bottomRight);
  static List<BoxShadow> get cardSoft => [BoxShadow(color: Color(0x409E9E9E), offset: DS.shadowOffset(const Offset(1.1, 1.1)), blurRadius: DS.shadowBlur(10))];
  static List<BoxShadow> get whiteButton => [BoxShadow(color: Color(0x669E9E9E), offset: DS.shadowOffset(const Offset(3, 5)), blurRadius: DS.shadowBlur(10))];
  static List<BoxShadow> get onCardButton => [BoxShadow(color: Color(0x33000000), offset: DS.shadowOffset(const Offset(3, 5)), blurRadius: DS.shadowBlur(8))];
  static List<BoxShadow> get barShadow => [BoxShadow(color: Color(0x599E9E9E), offset: DS.shadowOffset(const Offset(0, -2)), blurRadius: DS.shadowBlur(16))];
  static List<BoxShadow> get sheetShadow => [BoxShadow(color: Color(0x33000000), offset: DS.shadowOffset(const Offset(0, -4)), blurRadius: DS.shadowBlur(24))];
  static List<BoxShadow> get pillShadow => [BoxShadow(color: Color(0x2E000000), offset: DS.shadowOffset(const Offset(2, 3)), blurRadius: DS.shadowBlur(6))];
  static const Color scrim = Color(0x80141828);
  static const Color footStrip = Color(0x1C000000);
  static const Color onCardFill = Color(0x33FFFFFF);
  static const Color onCardRing = Color(0xBFFFFFFF);
  static const Color pillFill = Color(0x42FFFFFF);
  static const Color chipRing = DesignColors.brandRoyal;
  static const Color chipText = DesignColors.brandNavy;
  static const Color testPill = Color(0x29000000);
  static const Color border = Color(0xFFE3E8F5);
  static const Color tagFill = Color(0xFFE6EEFD);
  static const Color cross = Color(0xFFB4BACB);
}

class PlanLook {
  const PlanLook._();

  static ListingPalette paletteOf(String? featureKey) => ListingPalette.indigo;

  static ListingTone toneOf(String? featureKey) => ListingTone.indigo;

  static Color pageOf(String? featureKey) => paletteOf(featureKey).page;

  static ListingTone cycleTone(String? featureKey, int index) {
    final last = featureKey == 'Taxi' ? ListingTone.cA : ListingTone.cE;
    return [ListingTone.cB, ListingTone.cF, last][index % 3];
  }

  static ListingTone get warmTone => ListingTone.cF;

  static const ListingTone endedTone = ListingTone(g1: Color(0xFF9AA3B5), g2: Color(0xFF6B7488), shadow: Color(0x66505A6E), haloBase: Color(0xFF6B7488), text: Color(0xFF4F586B));

  static const ListingTone offTone = ListingTone(g1: Color(0xFF1FA396), g2: Color(0xFF14756B), shadow: Color(0x8014756B), haloBase: Color(0xFF14756B), text: Color(0xFF14756B));

  static double narrowness(BuildContext context) => MediaQuery.sizeOf(context).width;
}

BorderRadius get _barButtonRadius => BorderRadius.all(Radius.circular(DS.s(27)));

class PlanBarButton extends StatelessWidget {
  const PlanBarButton({super.key, required this.tone, required this.label, required this.onTap, this.white = false, this.loading = false, this.width, this.mutedWhenOff = false});

  final ListingTone tone;
  final String label;
  final VoidCallback? onTap;
  final bool white;
  final bool loading;
  final double? width;
  final bool mutedWhenOff;

  @override
  Widget build(BuildContext context) {
    final on = onTap != null && !loading;
    if (!on && !loading && mutedWhenOff) {
      return Semantics(
        button: true,
        enabled: false,
        label: label,
        excludeSemantics: true,
        child: Container(
          width: width == null ? double.infinity : DS.s(width!),
          constraints: BoxConstraints(minHeight: DS.s(54)),
          padding: EdgeInsets.symmetric(horizontal: DS.s(16), vertical: DS.s(8)),
          alignment: Alignment.center,
          decoration: BoxDecoration(borderRadius: _barButtonRadius, color: DesignColors.progressTrack),
          child: FitLine3D(text: label, style: Ink3D.text(16, FontWeight.w700, Form3D.todoText)),
        ),
      );
    }
    final fg = white ? tone.text : Colors.white;
    final body = Container(
      width: width == null ? double.infinity : DS.s(width!),
      constraints: BoxConstraints(minHeight: DS.s(54)),
      padding: EdgeInsets.symmetric(horizontal: DS.s(16), vertical: DS.s(8)),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: _barButtonRadius,
        color: white ? Colors.white : null,
        gradient: white ? null : tone.gradient,
        boxShadow: !on && !loading ? null : (white ? PlanInk.whiteButton : DS.shadows(Form3D.glow(tone, offset: const Offset(1.1, 6)))),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (loading) ...[
          SizedBox(width: DS.s(20), height: DS.s(20), child: CircularProgressIndicator(strokeWidth: DS.s(2.4), color: fg)),
          Gap.h(10),
        ],
        Flexible(child: FitLine3D(text: label, style: Ink3D.text(white ? 16 : 17, FontWeight.w700, fg))),
      ]),
    );
    return Opacity(
      opacity: on || loading ? 1 : 0.45,
      child: Tap3D(onTap: on ? onTap : null, label: label, exclude: true, child: body),
    );
  }
}

class PlanHistoryPill extends StatelessWidget {
  const PlanHistoryPill({super.key, required this.tone, required this.art, required this.onTap});

  final ListingTone tone;
  final String art;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tap3D(
      onTap: onTap,
      label: 'History',
      exclude: true,
      child: Container(
        constraints: BoxConstraints(minHeight: DS.s(46)),
        padding: DS.insets(l: 14, t: 6, r: 18, b: 6),
        decoration: BoxDecoration(gradient: tone.gradient, borderRadius: DS.circular(23), boxShadow: tone.glow(blur: 8, dy: 4)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Art3D(asset: art, size: 26, shadowBlur: 2, shadowOffset: const Offset(1, 2), shadowAlpha: 0.3),
          Gap.h(8),
          Flexible(child: Text('History', maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(14, FontWeight.w700, Colors.white))),
        ]),
      ),
    );
  }
}

class PlanHeroPill {
  const PlanHeroPill(this.label, {this.filled = false});
  final String label;
  final bool filled;
}

class PlanHeroLine {
  const PlanHeroLine(this.text, {this.on = true});
  final String text;
  final bool on;
}

class PlanHeroMeter {
  const PlanHeroMeter({required this.label, required this.value, required this.fraction, this.notes = const []});
  final String label;
  final String value;
  final double fraction;
  final List<String> notes;
}

/// The flat bordered white card of the owner plan blocks.
BoxDecoration _planFlatCard() => BoxDecoration(color: Colors.white, borderRadius: DS.circular(24), border: Border.all(color: PlanInk.border, width: DS.s(1.5)));

Widget _planTag(String label) => Container(
      padding: DS.sym(h: 10, v: 2),
      decoration: BoxDecoration(color: PlanInk.tagFill, borderRadius: DS.circular(10)),
      child: Text(label, style: Ink3D.text(12, FontWeight.w700, PlanInk.chipText)),
    );

class PlanHeroCard3D extends StatelessWidget {
  const PlanHeroCard3D({
    super.key,
    required this.tone,
    required this.art,
    required this.pills,
    required this.name,
    required this.subtitle,
    this.lines = const [],
    this.items = const [],
    this.meter,
    this.pausedLabel,
  });

  final ListingTone tone;
  final String art;
  final List<PlanHeroPill> pills;
  final String name;
  final String subtitle;
  final List<String> lines;
  final List<PlanHeroLine> items;
  final PlanHeroMeter? meter;
  final String? pausedLabel;

  List<PlanHeroLine> get _all => [for (final l in lines) PlanHeroLine(l), ...items];

  Widget _item(PlanHeroLine l) => Semantics(
        label: l.text,
        excludeSemantics: true,
        child: Container(
          padding: DS.sym(v: 9),
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: PlanInk.line))),
          child: Row(children: [
            Icon(l.on ? Icons.check_rounded : Icons.close_rounded, size: DS.s(17), color: l.on ? PlanInk.good : PlanInk.cross),
            Gap.h(10),
            Expanded(child: Text(l.text, style: Ink3D.text(13.5, FontWeight.w400, l.on ? Ink3D.title : PlanInk.number))),
          ]),
        ),
      );

  Widget _meter(PlanHeroMeter m) => Padding(
        padding: DS.gapInsets(t: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(m.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(13, FontWeight.w400, Ink3D.sub, letterSpacing: 0))),
            Gap.h(8),
            Text(m.value, maxLines: 1, style: Ink3D.text(13, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
          ]),
          Gap.v(5),
          ClipRRect(
            borderRadius: DS.circular(4),
            child: SizedBox(
              height: DS.s(8),
              child: Stack(children: [
                const Positioned.fill(child: ColoredBox(color: PlanInk.bone)),
                Positioned.fill(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(widthFactor: m.fraction.clamp(0.0, 1.0), heightFactor: 1, child: DecoratedBox(decoration: BoxDecoration(gradient: tone.gradient))),
                  ),
                ),
              ]),
            ),
          ),
          for (final n in m.notes)
            Padding(
              padding: DS.gapInsets(t: 6),
              child: Text(n, style: Ink3D.text(12, FontWeight.w400, PlanInk.copy, height: 1.4, letterSpacing: 0)),
            ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: DS.gapInsets(l: 18, t: 16, r: 18),
      padding: DS.all(16),
      decoration: _planFlatCard(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Wrap(spacing: DS.gh(6), runSpacing: DS.gv(6), children: [for (final p in pills) _planTag(p.label)]),
              Gap.v(4),
              Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(20, FontWeight.w700, Ink3D.title, height: 1.35)),
              Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(13.5, FontWeight.w400, Ink3D.sub, height: 1.4)),
            ]),
          ),
          Gap.h(10),
          ExcludeSemantics(child: Art3D(asset: art, size: 48, shadowBlur: 3, shadowOffset: const Offset(2, 4))),
        ]),
        if (_all.isNotEmpty) ...[
          Gap.v(10),
          for (final l in _all) _item(l),
        ],
        if (meter != null) _meter(meter!),
        if (pausedLabel != null)
          Padding(
            padding: DS.gapInsets(t: 10),
            child: Align(alignment: Alignment.centerLeft, child: _planTag(pausedLabel!)),
          ),
      ]),
    );
  }
}

class PlanSectionTitle extends StatelessWidget {
  const PlanSectionTitle({super.key, required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(DS.s(20), DS.gv(18), DS.s(20), DS.gv(10)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: Ink3D.text(17, FontWeight.w700, Ink3D.title)),
        Gap.v(2),
        Text(subtitle, style: Ink3D.text(13, FontWeight.w400, Ink3D.sub, letterSpacing: 0)),
      ]),
    );
  }
}

enum PlanCellKind { number, yes, no }

class PlanCellData {
  const PlanCellData(this.text, this.kind);
  final String text;
  final PlanCellKind kind;
}

class PlanRowData {
  const PlanRowData({required this.label, required this.art, required this.cells, this.tag, this.semantics});
  final String label;
  final String art;
  final List<PlanCellData> cells;
  final String? tag;
  final String? semantics;
}

class PlanCompareCard3D extends StatelessWidget {
  const PlanCompareCard3D({super.key, required this.tone, required this.paidNames, required this.rows, this.headLabel});

  final ListingTone tone;
  final List<String> paidNames;
  final List<PlanRowData> rows;

  /// First head cell (Seeker S1 "What you get"); null keeps the owner tables' empty cell.
  final String? headLabel;

  List<int> get _flex => paidNames.length > 1 ? const [15, 8, 9, 9] : const [19, 8, 9];

  Widget _row(List<Widget> cells, {required double minHeight, bool top = true}) {
    final f = _flex;
    return Container(
      constraints: BoxConstraints(minHeight: DS.s(minHeight)),
      padding: DS.sym(v: 6),
      decoration: BoxDecoration(border: top ? const Border(top: BorderSide(color: PlanInk.line)) : null),
      child: Row(children: [
        for (var i = 0; i < cells.length; i++) Expanded(flex: f[math.min(i, f.length - 1)], child: cells[i]),
      ]),
    );
  }

  Widget _semantic(PlanRowData r, Widget child) => r.semantics == null ? child : Semantics(label: r.semantics, excludeSemantics: true, child: child);

  Widget _cell(PlanCellData c, bool paid) => Center(
        child: switch (c.kind) {
          PlanCellKind.yes => Icon(Icons.check_rounded, size: DS.s(18), color: PlanInk.good),
          PlanCellKind.no => Icon(Icons.close_rounded, size: DS.s(16), color: PlanInk.cross),
          PlanCellKind.number => FitLine3D(text: c.text, style: Ink3D.text(13, paid ? FontWeight.w700 : FontWeight.w400, paid ? tone.text : Ink3D.title)),
        },
      );

  Widget _tag(String text) => Container(
        margin: DS.gapInsets(t: 2),
        padding: DS.sym(h: 6, v: 1),
        decoration: BoxDecoration(color: PlanInk.tagFill, borderRadius: DS.circular(8)),
        child: Text(text, style: Ink3D.text(10.5, FontWeight.w700, PlanInk.chipText, height: 1.3)),
      );

  @override
  Widget build(BuildContext context) {
    final label = headLabel;
    final headStyle = Ink3D.text(13, FontWeight.w700, Ink3D.sub);
    final head = _row([
      if (label == null) const SizedBox() else Align(alignment: Alignment.centerLeft, child: FitLine3D(text: label, style: headStyle)),
      Center(child: FitLine3D(text: 'Free', style: headStyle)),
      for (final name in paidNames)
        Center(child: FittedBox(fit: BoxFit.scaleDown, child: Text(name, maxLines: 1, softWrap: false, textAlign: TextAlign.center, style: headStyle))),
    ], minHeight: 40, top: false);
    return Container(
      margin: DS.sym(h: 18),
      padding: DS.sym(h: 14, v: 4),
      decoration: BoxDecoration(color: Colors.white, borderRadius: DS.circular(24), boxShadow: PlanInk.cardSoft),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        head,
        for (final r in rows)
          _semantic(r, _row([
            Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.label, maxLines: 3, overflow: TextOverflow.ellipsis, style: Ink3D.text(13, FontWeight.w400, Ink3D.title, height: 1.35)),
              if (r.tag != null) _tag(r.tag!),
            ]),
            for (var i = 0; i < r.cells.length; i++) _cell(r.cells[i], i > 0),
          ], minHeight: 46)),
      ]),
    );
  }
}

class PlanChoiceChip3D extends StatelessWidget {
  const PlanChoiceChip3D({super.key, required this.tone, required this.label, required this.selected, required this.onTap});

  final ListingTone tone;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: EdgeInsets.fromLTRB(DS.s(18), DS.s(24), DS.s(18), 0),
        child: Tap3D(
          onTap: onTap,
          label: label,
          selected: selected,
          exclude: true,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: DS.s(18), vertical: DS.s(8)),
            decoration: BoxDecoration(
              color: selected ? null : tone.halo,
              gradient: selected ? tone.gradient : null,
              borderRadius: DS.circular(22),
              boxShadow: selected ? tone.glow(blur: 8) : null,
            ),
            child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(13, FontWeight.w700, selected ? Colors.white : tone.text)),
          ),
        ),
      ),
    );
  }
}

double _textWidth(String text, TextStyle style, TextScaler scaler) {
  final tp = TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr, textScaler: scaler, maxLines: 1)..layout();
  final w = tp.width;
  tp.dispose();
  return w;
}

/// The outlined chips under the cycle cards (o_pl_1, o_pl_2): "Have a coupon?" and "Restore purchases".
class PlanLinkChips extends StatelessWidget {
  const PlanLinkChips({super.key, required this.chips});

  final List<(String, VoidCallback?)> chips;

  @override
  Widget build(BuildContext context) {
    if (chips.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.fromLTRB(DS.s(18), DS.gv(8), DS.s(18), 0),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: DS.s(22),
        children: [
          for (final c in chips)
            Tap3D(
              onTap: c.$2,
              label: c.$1,
              exclude: true,
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: DS.s(44)),
                child: Align(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Text(c.$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(13, FontWeight.w700, PlanInk.chipText, letterSpacing: 0)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class PlanCouponRow3D extends StatelessWidget {
  const PlanCouponRow3D({super.key, required this.tone, required this.art, required this.field, required this.applied, required this.onTap});

  final ListingTone tone;
  final String art;
  final Widget field;
  final bool applied;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(DS.s(18), DS.s(20), DS.s(18), 0),
      child: Row(children: [
        Art3D(asset: art, size: 34, shadowBlur: 3, shadowOffset: const Offset(2, 4)),
        Gap.h(8),
        Expanded(
          child: Container(
            constraints: BoxConstraints(minHeight: DS.s(54)),
            padding: DS.sym(h: 18),
            decoration: BoxDecoration(
              color: applied ? PlanInk.headRow : Colors.white,
              borderRadius: DS.circular(28),
              border: Border.all(color: applied ? PlanInk.border : tone.g2, width: DS.s(2)),
            ),
            child: Row(children: [Expanded(child: field)]),
          ),
        ),
        Gap.h(10),
        Tap3D(
          onTap: onTap,
          label: applied ? 'Remove' : 'Apply',
          exclude: true,
          child: Container(
            width: DS.s(104),
            height: DS.s(54),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: applied ? Colors.white : null,
              gradient: applied ? null : tone.gradient,
              borderRadius: DS.circular(27),
              boxShadow: applied ? PlanInk.whiteButton : DS.shadows(Form3D.glow(tone, offset: const Offset(3, 6), blur: 12)),
            ),
            child: FitLine3D(text: applied ? 'Remove' : 'Apply', style: Ink3D.text(15, FontWeight.w700, applied ? tone.text : Colors.white)),
          ),
        ),
      ]),
    );
  }

  static TextStyle fieldStyle(bool applied) => Ink3D.text(15, FontWeight.w400, applied ? PlanInk.label : Ink3D.title, letterSpacing: 0.5);
  static TextStyle hintStyle() => Ink3D.text(15, FontWeight.w400, Form3D.hint, letterSpacing: 0);
}

enum PlanNoteKind { plain, good, bad, warn }

class PlanBar3D extends StatelessWidget {
  const PlanBar3D({
    super.key,
    required this.tone,
    required this.left,
    required this.right,
    required this.ctaLabel,
    required this.onCta,
    this.note,
    this.noteKind = PlanNoteKind.plain,
    this.ctaLoading = false,
    this.trialLabel,
    this.onTrial,
    this.trialNote,
  });

  final ListingTone tone;
  final String left;
  final Widget right;
  final String? note;
  final PlanNoteKind noteKind;
  final String ctaLabel;
  final VoidCallback? onCta;
  final bool ctaLoading;
  final String? trialLabel;
  final VoidCallback? onTrial;
  final String? trialNote;

  static Widget price(String text, {bool good = false, bool muted = false}) => Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: muted
            ? Ink3D.text(13, FontWeight.w500, PlanInk.muted)
            : Ink3D.text(22, FontWeight.w700, good ? PlanInk.good : Ink3D.title),
      );

  static Widget get placeholder => SkeletonBox(width: DS.s(84), height: DS.s(18), radius: DS.radius(6));

  static String _glue(String t) => t.replaceAll('− ₹', '− ₹').replaceAll(RegExp(r'(?<=[A-Za-z0-9]) −'), ' −');

  Color get _noteColor => switch (noteKind) {
        PlanNoteKind.plain => PlanInk.muted,
        PlanNoteKind.good => PlanInk.good,
        PlanNoteKind.bad => PlanInk.bad,
        PlanNoteKind.warn => PlanInk.warn,
      };

  @override
  Widget build(BuildContext context) {
    final n = note;
    return Container(
      padding: EdgeInsets.fromLTRB(DS.s(20), DS.s(14), DS.s(20), DS.s(22) + MediaQuery.paddingOf(context).bottom),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(DS.radius(28))),
        boxShadow: PlanInk.barShadow,
      ),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        FittedBox(fit: BoxFit.scaleDown, child: Text(left, maxLines: 1, softWrap: false, style: Ink3D.text(13, FontWeight.w400, Ink3D.sub, height: 1.5, letterSpacing: 0))),
        Center(child: right),
        if (n != null)
          Padding(
            padding: EdgeInsets.only(top: DS.gv(4)),
            child: LayoutBuilder(builder: (context, box) {
              final text = _glue(n);
              final style = Ink3D.text(12, FontWeight.w600, _noteColor, height: 1.33, letterSpacing: 0);
              final w = _textWidth(text, style, MediaQuery.textScalerOf(context));
              if (w > box.maxWidth && w <= box.maxWidth / 0.85) {
                return FittedBox(fit: BoxFit.scaleDown, child: Text(text, maxLines: 1, softWrap: false, style: style));
              }
              return Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: style);
            }),
          ),
        Gap.v(10),
        PlanBarButton(tone: tone, label: ctaLabel, onTap: onCta, loading: ctaLoading, mutedWhenOff: true),
        if (trialLabel != null) ...[
          Gap.v(10),
          PlanBarButton(tone: tone, label: trialLabel!, onTap: onTrial, white: true),
          if (trialNote != null)
            Padding(
              padding: EdgeInsets.only(top: DS.gv(8)),
              child: Text(trialNote!, textAlign: TextAlign.center, style: Ink3D.text(11.5, FontWeight.w400, PlanInk.muted, letterSpacing: 0)),
            ),
        ],
      ]),
    );
  }
}

class PlanSubAction {
  const PlanSubAction(this.label, this.onTap);
  final String label;
  final VoidCallback? onTap;
}

class PlanSubscriptionCard3D extends StatelessWidget {
  const PlanSubscriptionCard3D({
    super.key,
    required this.tone,
    required this.art,
    required this.eyebrow,
    required this.title,
    required this.footer,
    required this.footerArt,
    this.manage,
    this.pills = const [],
    this.testPill,
    this.body,
    this.notes = const [],
    this.action,
    this.secondary,
  });

  final ListingTone tone;
  final String art;
  final String eyebrow;
  final List<String> pills;
  final String? testPill;
  final String title;
  final String? body;
  final List<(String, String)> notes;
  final PlanSubAction? action;
  final PlanSubAction? manage;
  final PlanSubAction? secondary;
  final String footer;
  final String footerArt;

  Widget _button(PlanSubAction a, {required bool primary}) => primary
      ? PlanBarButton(tone: tone, label: a.label, onTap: a.onTap)
      : Tap3D(
          onTap: a.onTap,
          label: a.label,
          exclude: true,
          child: Container(
            constraints: BoxConstraints(minHeight: DS.s(54)),
            padding: DS.sym(h: 14, v: 8),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: Colors.white, borderRadius: _barButtonRadius, border: Border.all(color: PlanInk.border, width: DS.s(2))),
            child: FitLine3D(text: a.label, style: Ink3D.text(15, FontWeight.w700, tone.text)),
          ),
        );

  @override
  Widget build(BuildContext context) {
    final a = action;
    final second = secondary ?? (a == null ? null : manage);
    final only = a ?? manage;
    return Container(
      width: double.infinity,
      margin: DS.gapInsets(l: 18, t: 12, r: 18),
      padding: DS.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: DS.circular(24), boxShadow: PlanInk.cardSoft),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: DS.gh(6), runSpacing: DS.gv(4), crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(eyebrow, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(12.5, FontWeight.w700, PlanInk.chipText)),
                for (final p in pills) _planTag(p),
                if (testPill != null) _planTag(testPill!),
              ]),
              Gap.v(2),
              Text(title, style: Ink3D.text(18, FontWeight.w700, Ink3D.title, height: 1.35)),
              if (body != null && body!.isNotEmpty) Text(body!, style: Ink3D.text(13.5, FontWeight.w400, Ink3D.sub, height: 1.4)),
            ]),
          ),
          Gap.h(10),
          ExcludeSemantics(child: Art3D(asset: art, size: 44, shadowBlur: 3, shadowOffset: const Offset(2, 4))),
        ]),
        if (notes.isNotEmpty)
          Container(
            margin: DS.gapInsets(t: 10),
            padding: DS.sym(h: 12, v: 10),
            decoration: BoxDecoration(color: PlanInk.headRow, borderRadius: DS.circular(14)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: DS.gv(4), children: [
              for (final n in notes) Text(n.$2, style: Ink3D.text(13, FontWeight.w400, Ink3D.title, height: 1.5)),
            ]),
          ),
        if (only != null) ...[
          Gap.v(10),
          _button(only, primary: a != null),
          if (a != null && second != null) ...[Gap.v(10), _button(second, primary: false)],
        ],
        Padding(
          padding: DS.gapInsets(t: 8),
          child: Text(footer, textAlign: TextAlign.center, style: Ink3D.text(12, FontWeight.w400, PlanInk.copy, letterSpacing: 0)),
        ),
      ]),
    );
  }
}

class PlanStateCard3D extends StatelessWidget {
  const PlanStateCard3D({super.key, required this.tone, required this.art, required this.title, this.message, this.actionLabel, this.onAction, this.card = false});

  final ListingTone tone;
  final String art;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// Bordered card under other blocks; otherwise the block stands alone low on an empty page.
  final bool card;

  @override
  Widget build(BuildContext context) {
    final block = PlainStateBlock(art: art, title: title, message: message, actionLabel: actionLabel, onAction: onAction);
    if (!card) {
      final height = MediaQuery.sizeOf(context).height;
      return Padding(padding: EdgeInsets.only(top: height < 700 ? DS.gv(24) : height * 0.14), child: block);
    }
    return Container(
      width: double.infinity,
      margin: DS.gapInsets(l: 18, t: 12, r: 18),
      padding: DS.sym(v: 12),
      decoration: _planFlatCard(),
      child: block,
    );
  }
}

class PlanSkeleton3D extends StatelessWidget {
  const PlanSkeleton3D({super.key, this.hero = true, this.rows = 3});

  final bool hero;
  final int rows;

  Widget _block({required double height, required BorderRadius radius, required EdgeInsets margin, required Widget bone, List<Widget> lines = const []}) {
    return Padding(
      padding: margin,
      child: Stack(clipBehavior: Clip.none, children: [
        ClipRRect(borderRadius: radius, child: SkeletonBox(height: DS.s(height), radius: 0)),
        bone,
        ...lines,
      ]),
    );
  }

  Widget _disc(double size) => Container(width: DS.s(size), height: DS.s(size), decoration: const BoxDecoration(color: Color(0xFFD6DAE4), shape: BoxShape.circle));

  Widget _line(double top, double width) => Positioned(
        left: DS.s(128),
        top: DS.s(top),
        child: Container(width: DS.s(width), height: DS.s(14), decoration: BoxDecoration(color: const Color(0xFFD6DAE4), borderRadius: DS.circular(7))),
      );

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (hero)
          _block(
            height: 150,
            radius: DS.br(CardRadius.hero),
            margin: EdgeInsets.fromLTRB(DS.s(18), DS.s(52), DS.s(18), 0),
            bone: Positioned(right: DS.s(18), top: DS.s(-36), child: _disc(110)),
          ),
        for (var i = 0; i < rows; i++)
          _block(
            height: 104,
            radius: DS.br(CardRadius.hero),
            margin: EdgeInsets.fromLTRB(DS.s(18), DS.s(46), DS.s(18), 0),
            bone: Positioned(left: DS.s(12), top: DS.s(-28), child: _disc(96)),
            lines: [_line(30, 150), _line(58, 100)],
          ),
      ]),
    );
  }
}

class PlanStatusSheet3D extends StatelessWidget {
  const PlanStatusSheet3D({
    super.key,
    required this.tone,
    required this.art,
    required this.status,
    required this.title,
    required this.body,
    required this.waiting,
    this.ring,
    this.onDone,
    this.doneLabel = 'Done',
  });

  final ListingTone tone;
  final String art;
  final Color status;
  final String title;
  final String body;
  final bool waiting;
  final Animation<double>? ring;
  final VoidCallback? onDone;
  final String doneLabel;

  static const double artRoom = 86;
  static const double height = 276;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final Widget foot = waiting
        ? SizedBox(
            height: DS.s(54),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (final a in const [0.35, 0.65, 1.0])
                Container(
                  margin: EdgeInsets.symmetric(horizontal: DS.s(4)),
                  width: DS.s(9),
                  height: DS.s(9),
                  decoration: BoxDecoration(color: status.withValues(alpha: a), shape: BoxShape.circle),
                ),
            ]),
          )
        : PlanBarButton(tone: tone, label: doneLabel, onTap: onDone);
    final r = ring;
    return Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
      Padding(
        padding: EdgeInsets.only(top: DS.s(artRoom)),
        child: Container(
          width: double.infinity,
          constraints: BoxConstraints(minHeight: DS.s(height) + bottom),
          padding: EdgeInsets.fromLTRB(DS.s(24), DS.s(84), DS.s(24), DS.s(22) + bottom),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(DS.radius(32))),
            boxShadow: PlanInk.sheetShadow,
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(title, textAlign: TextAlign.center, style: Ink3D.text(24, FontWeight.w700, Ink3D.title, height: 1.25)),
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: DS.s(50)),
              child: Padding(
                padding: EdgeInsets.only(top: DS.gv(6)),
                child: Text(body, textAlign: TextAlign.center, style: Ink3D.text(15, FontWeight.w400, PlanInk.copy, height: 1.45, letterSpacing: 0)),
              ),
            ),
            Gap.v(22),
            foot,
          ]),
        ),
      ),
      if (waiting)
        Positioned(
          top: 0,
          child: SizedBox(
            width: DS.s(160),
            height: DS.s(160),
            child: r == null
                ? _Ring(color: status, turn: 0)
                : AnimatedBuilder(animation: r, builder: (_, _) => _Ring(color: status, turn: r.value)),
          ),
        ),
      Positioned(
        top: DS.s(12),
        child: ExcludeSemantics(child: Art3D(asset: art, size: 136, halo: 144, haloColor: status.withValues(alpha: 0.18), shadowBlur: 7, shadowOffset: const Offset(5, 9), shadowAlpha: 0.3)),
      ),
    ]);
  }
}

class _Ring extends StatelessWidget {
  const _Ring({required this.color, required this.turn});

  final Color color;
  final double turn;

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _RingPainter(color, turn));
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.color, this.turn);

  final Color color;
  final double turn;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(DS.s(2.5));
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = DS.s(5)
      ..color = color.withValues(alpha: 0.2);
    canvas.drawOval(rect, base);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = DS.s(5)
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(rect, -math.pi * 3 / 4 + turn * 2 * math.pi, math.pi, false, arc);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.turn != turn || old.color != color;
}

class PlanCloseSheet3D extends StatelessWidget {
  const PlanCloseSheet3D({super.key, required this.tone, required this.onClose});

  final ListingTone tone;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(DS.s(22), DS.s(22), DS.s(22), DS.s(26) + MediaQuery.paddingOf(context).bottom),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(DS.radius(32))), boxShadow: PlanInk.sheetShadow),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Tap3D(
          onTap: onClose,
          label: 'Close',
          exclude: true,
          child: Container(
            width: double.infinity,
            constraints: BoxConstraints(minHeight: DS.s(50)),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: Colors.white, borderRadius: DS.circular(18), boxShadow: PlanInk.whiteButton),
            child: Text('Close', style: Ink3D.text(16, FontWeight.w700, tone.text)),
          ),
        ),
      ]),
    );
  }
}

class PlanHistoryCard3D extends StatelessWidget {
  const PlanHistoryCard3D({super.key, required this.tone, required this.art, required this.title, required this.date, required this.amount, required this.status, required this.statusColor});

  final ListingTone tone;
  final String art;
  final String title;
  final String date;
  final String amount;
  final String status;
  final Color statusColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: DS.gapInsets(l: 16, t: 10, r: 16),
      child: Semantics(
        container: true,
        label: '$title, $date, $amount, $status',
        excludeSemantics: true,
        child: Container(
          width: double.infinity,
          padding: DS.sym(h: 16, v: 14),
          decoration: _planFlatCard(),
          child: Row(children: [
            Art3D(asset: art, size: 36, shadowBlur: 2, shadowOffset: const Offset(2, 3), shadowAlpha: 0.22),
            Gap.h(14),
            Expanded(
              flex: 3,
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(15.5, FontWeight.w700, Ink3D.title, height: 1.35)),
                Text(date, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(13, FontWeight.w400, Ink3D.sub, height: 1.4)),
              ]),
            ),
            Gap.h(10),
            Expanded(
              flex: 2,
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                FittedBox(fit: BoxFit.scaleDown, child: Text(amount, maxLines: 1, style: Ink3D.text(17, FontWeight.w700, Ink3D.title))),
                FittedBox(fit: BoxFit.scaleDown, child: Text(status, maxLines: 1, style: Ink3D.text(13, FontWeight.w700, statusColor))),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class LegalIntro3D extends StatelessWidget {
  const LegalIntro3D(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: DS.gapInsets(l: 20, t: 16, r: 20),
        child: Text(text, style: Ink3D.text(14, FontWeight.w400, PlanInk.label, height: 1.6, letterSpacing: 0)),
      );
}

/// One legal section as its own white card.
class LegalSection3D extends StatelessWidget {
  const LegalSection3D({super.key, required this.title, this.body, this.bullets = const []});

  final String title;
  final String? body;
  final List<String> bullets;

  @override
  Widget build(BuildContext context) {
    final style = Ink3D.text(13.5, FontWeight.w400, PlanInk.label, height: 1.6, letterSpacing: 0);
    return Container(
      margin: DS.gapInsets(l: 16, t: 12, r: 16),
      padding: DS.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: DS.circular(24), boxShadow: PlanInk.cardSoft),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(header: true, child: Text(title, style: Ink3D.text(16, FontWeight.w700, Ink3D.title, height: 1.35))),
        if (body != null && body!.isNotEmpty) Padding(padding: DS.gapInsets(t: 6), child: Text(body!, style: style)),
        for (final b in bullets)
          Padding(
            padding: DS.gapInsets(t: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ExcludeSemantics(child: SizedBox(width: DS.s(14), child: Text('\u2022', style: style))),
              Expanded(child: Text(b, style: style)),
            ]),
          ),
      ]),
    );
  }
}

class LegalCaption3D extends StatelessWidget {
  const LegalCaption3D(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: DS.gapInsets(l: 18, t: 18, r: 18),
        child: Text(text, textAlign: TextAlign.center, style: Ink3D.text(12.5, FontWeight.w400, PlanInk.number, letterSpacing: 0)),
      );
}

class LegalCompactBar3D extends StatelessWidget {
  const LegalCompactBar3D({super.key, required this.tone, required this.title, required this.onBack});

  final ListingTone tone;
  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final tip = MaterialLocalizations.of(context).backButtonTooltip;
    return Container(
      padding: EdgeInsets.fromLTRB(DS.s(18), DS.s(8), DS.s(18), DS.s(12)),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(DS.radius(24))),
        boxShadow: [BoxShadow(color: Color(0x409E9E9E), offset: DS.shadowOffset(const Offset(0, 4)), blurRadius: DS.shadowBlur(14))],
      ),
      child: Row(children: [
        Tooltip(
          message: tip,
          excludeFromSemantics: true,
          child: Tap3D(
            onTap: onBack,
            label: tip,
            exclude: true,
            child: Container(
              width: DS.s(42),
              height: DS.s(42),
              decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: DS.shadows(Ink3D.softShadow)),
              child: Icon(Icons.chevron_left_rounded, size: DS.s(26), color: tone.text),
            ),
          ),
        ),
        Gap.h(12),
        Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(19, FontWeight.w700, Ink3D.title))),
      ]),
    );
  }
}

class PlanWeekCard3D extends StatelessWidget {
  const PlanWeekCard3D({super.key, required this.tone, required this.cells});

  final ListingTone tone;
  final List<(String, String)> cells;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: DS.sym(h: 18),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < cells.length; i++) ...[
            if (i > 0) Gap.h(8),
            Expanded(
              child: Semantics(
                label: '${cells[i].$1} ${cells[i].$2}',
                excludeSemantics: true,
                child: Container(
                  padding: DS.sym(h: 6, v: 14),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: DS.circular(20), boxShadow: PlanInk.cardSoft),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(cells[i].$1, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: Ink3D.text(19, FontWeight.w700, Ink3D.title, height: 1.3)),
                    Gap.v(2),
                    Text(cells[i].$2, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: Ink3D.text(12, FontWeight.w400, Ink3D.sub, height: 1.4, letterSpacing: 0)),
                  ]),
                ),
              ),
            ),
          ],
        ]),
      ),
    );
  }
}

class PlanHomeCard3D extends StatelessWidget {
  const PlanHomeCard3D({super.key, required this.tone, required this.art, required this.title, this.pill, this.line, this.actionLabel, this.onAction, this.actionKey});

  final ListingTone tone;
  final String art;
  final String title;
  final String? pill;
  final String? line;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Key? actionKey;

  @override
  Widget build(BuildContext context) {
    final l = line;
    final a = actionLabel;
    return Container(
      margin: EdgeInsets.fromLTRB(DS.s(18), DS.gv(16), DS.s(18), 0),
      padding: EdgeInsets.fromLTRB(DS.s(12), DS.s(16), DS.s(18), DS.s(16)),
      decoration: BoxDecoration(
        gradient: tone.gradient,
        borderRadius: DS.br(CardRadius.hero),
        boxShadow: tone.glow(),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        ExcludeSemantics(
          child: Container(
            width: DS.s(64),
            height: DS.s(64),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: PlanInk.pillFill, shape: BoxShape.circle),
            child: Art3D(asset: art, size: 40, shadowBlur: 3, shadowOffset: const Offset(2, 3), shadowAlpha: 0.3),
          ),
        ),
        Gap.h(14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            MergeSemantics(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Wrap(spacing: DS.gh(8), runSpacing: DS.gv(4), crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text(title, style: Ink3D.text(16, FontWeight.w700, Colors.white, height: 1.25)),
                  if (pill != null)
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: DS.s(9), vertical: DS.s(2)),
                      decoration: BoxDecoration(color: PlanInk.pillFill, borderRadius: DS.circular(10)),
                      child: Text(pill!, style: Ink3D.text(10.5, FontWeight.w700, Colors.white)),
                    ),
                ]),
                if (l != null && l.isNotEmpty)
                  Padding(
                    padding: EdgeInsets.only(top: DS.gv(4)),
                    child: Text(l, style: Ink3D.text(12, FontWeight.w500, Colors.white.withValues(alpha: 0.95), height: 1.4, letterSpacing: 0)),
                  ),
              ]),
            ),
            if (a != null)
              Padding(
                padding: EdgeInsets.only(top: DS.gv(10)),
                child: Tap3D(
                  key: actionKey,
                  onTap: onAction,
                  label: a,
                  exclude: true,
                  child: Container(
                    constraints: BoxConstraints(minHeight: DS.s(34), minWidth: DS.s(48)),
                    padding: EdgeInsets.symmetric(horizontal: DS.s(14), vertical: DS.s(7)),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: DS.circular(18), boxShadow: PlanInk.onCardButton),
                    child: Text(a, maxLines: 1, style: Ink3D.text(12, FontWeight.w700, tone.text)),
                  ),
                ),
              ),
          ]),
        ),
      ]),
    );
  }
}
