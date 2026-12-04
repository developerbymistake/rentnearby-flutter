import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../design/design.dart';

// Taxi onboarding controls of the approved mock (#taxirow), on top of the shared Onb* kit.

abstract final class TaxiObLook {
  static const Color chipLine = Color(0xFFE6EBFA);
  static const Color chipInk = Color(0xFF3A5160);
  static const Color tile = Color(0xFFF1F5FF);
  static const Color slot = Color(0xFFF4F8FF);
  static const Color dash = Color(0xFF93C5FD);
  static const Color slotDash = Color(0xFFBFD3FD);
  static const LinearGradient reviewHead =
      LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFEFF5FF), Color(0xFFDBEAFE)]);
  static const LinearGradient mapScrim =
      LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xD90F2159), Color(0x000F2159)]);

  static TextStyle get unit => Ink3D.text(15, FontWeight.w600, Ink3D.title, letterSpacing: 0);
}

class TaxiObHint extends StatelessWidget {
  const TaxiObHint(this.text, {super.key, this.accent = false, this.center = false});

  final String text;
  final bool accent;
  final bool center;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(DS.s(4), DS.s(7), DS.s(4), 0),
        child: Text(
          text,
          textAlign: center ? TextAlign.center : TextAlign.start,
          style: accent ? Ink3D.text(11, FontWeight.w600, OnbLook.navy, height: 1.4, letterSpacing: 0) : OnbLook.captionStyle,
        ),
      );
}

class TaxiObError extends StatelessWidget {
  const TaxiObError(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: DS.s(5)),
        child: Semantics(liveRegion: true, child: Text(text, style: FieldMessage.errorStyle)),
      );
}

class TaxiObInput extends StatelessWidget {
  const TaxiObInput({
    super.key,
    required this.controller,
    required this.hint,
    this.focusNode,
    this.fieldKey,
    this.prefix,
    this.suffix,
    this.readOnly = false,
    this.enabled = true,
    this.keyboardType,
    this.formatters,
    this.capitalization = TextCapitalization.none,
    this.letterSpacing = 0,
    this.suggestions = true,
    this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final FocusNode? focusNode;
  final Key? fieldKey;
  final String? prefix;
  final String? suffix;
  final bool readOnly;
  final bool enabled;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? formatters;
  final TextCapitalization capitalization;
  final double letterSpacing;
  final bool suggestions;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final p = prefix;
    final s = suffix;
    final style = OnbLook.valueStyle.copyWith(letterSpacing: letterSpacing, color: enabled ? Ink3D.title : Ink3D.grey);
    return Row(
      children: [
        if (p != null) Padding(padding: EdgeInsets.only(right: DS.s(8)), child: Text(p, style: TaxiObLook.unit)),
        Expanded(
          child: TextFormField(
            key: fieldKey,
            controller: controller,
            focusNode: focusNode,
            readOnly: readOnly,
            enabled: enabled,
            keyboardType: keyboardType,
            inputFormatters: formatters,
            textCapitalization: capitalization,
            autocorrect: suggestions,
            enableSuggestions: suggestions,
            cursorColor: OnbLook.royal,
            style: style,
            scrollPadding: OnbInputBox.fieldScrollPadding,
            onChanged: onChanged,
            decoration: OnbInputBox.decoration(hint),
          ),
        ),
        if (s != null) Padding(padding: EdgeInsets.only(left: DS.s(8)), child: Text(s, style: OnbLook.captionStyle)),
      ],
    );
  }
}

class TaxiObField extends StatefulWidget {
  const TaxiObField({super.key, required this.input, this.bad = false, this.locked = false});

  final TaxiObInput input;
  final bool bad;
  final bool locked;

  @override
  State<TaxiObField> createState() => _TaxiObFieldState();
}

class _TaxiObFieldState extends State<TaxiObField> {
  FocusNode? _own;

  FocusNode get _node => widget.input.focusNode ?? (_own ??= FocusNode());

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final i = widget.input;
    return OnbInputBox(
      look: OnbBoxLook.tinted,
      focusNode: _node,
      bad: widget.bad,
      locked: widget.locked,
      child: TaxiObInput(
        controller: i.controller,
        hint: i.hint,
        focusNode: _node,
        fieldKey: i.fieldKey,
        prefix: i.prefix,
        suffix: i.suffix,
        readOnly: i.readOnly,
        enabled: i.enabled,
        keyboardType: i.keyboardType,
        formatters: i.formatters,
        capitalization: i.capitalization,
        letterSpacing: i.letterSpacing,
        suggestions: i.suggestions,
        onChanged: i.onChanged,
      ),
    );
  }
}

class TaxiObPicker extends StatelessWidget {
  const TaxiObPicker({super.key, required this.value, required this.hint, required this.onTap, this.sub, this.bad = false});

  final String? value;
  final String hint;
  final String? sub;
  final bool bad;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final v = value;
    final has = v != null && v.isNotEmpty;
    final s = sub;
    return Semantics(
      button: true,
      child: OnbInputBox(
        look: OnbBoxLook.tinted,
        bad: bad,
        onTap: onTap,
        trailing: Icon(Icons.keyboard_arrow_down_rounded, size: DS.s(22), color: OnbLook.navy),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(has ? v : hint, style: has ? OnbLook.valueStyle : OnbLook.hintStyle),
            if (has && s != null && s.isNotEmpty) Text(s, style: OnbLook.captionStyle),
          ],
        ),
      ),
    );
  }
}

class TaxiObChips extends StatelessWidget {
  const TaxiObChips({super.key, required this.labels, required this.selected, required this.onTap, this.error = false});

  final List<String> labels;
  final int? selected;
  final ValueChanged<int> onTap;
  final bool error;

  Widget _chip(int i) {
    final on = i == selected;
    return Tap3D(
      onTap: () => onTap(i),
      label: labels[i],
      selected: on,
      exclude: true,
      child: Container(
        constraints: BoxConstraints(minHeight: DS.s(46)),
        alignment: Alignment.center,
        padding: DS.sym(h: 8, v: 8),
        decoration: BoxDecoration(
          color: on ? null : Colors.white,
          gradient: on ? OnbLook.fill : null,
          borderRadius: DS.circular(16),
          border: Border.all(color: error ? OnbInputBox.errorLine : (on ? OnbLook.royal : TaxiObLook.chipLine), width: DS.s(2)),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(labels[i], maxLines: 1, softWrap: false, style: Ink3D.text(13.5, FontWeight.w600, on ? Colors.white : TaxiObLook.chipInk, letterSpacing: 0)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0) SizedBox(width: DS.s(8)),
            Expanded(child: _chip(i)),
          ],
        ],
      );
}

class TaxiObDashed extends StatelessWidget {
  const TaxiObDashed({super.key, required this.child, this.color = TaxiObLook.dash, this.fill = TaxiObLook.tile, this.radius = 18});

  final Widget child;
  final Color color;
  final Color fill;
  final double radius;

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _Dash(color, fill, DS.radius(radius), DS.s(2)), child: child);
}

class _Dash extends CustomPainter {
  _Dash(this.color, this.fill, this.radius, this.width);

  final Color color;
  final Color fill;
  final double radius;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius));
    canvas.drawRRect(rrect, Paint()..color = fill);
    final path = Path()..addRRect(rrect.deflate(width / 2));
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += width * 5) {
        canvas.drawPath(m.extractPath(d, d + width * 3), line);
      }
    }
  }

  @override
  bool shouldRepaint(_Dash old) => old.color != color || old.fill != fill || old.radius != radius;
}

class TaxiObAddTile extends StatelessWidget {
  const TaxiObAddTile({super.key, required this.label, required this.onTap, this.error = false});

  final String label;
  final VoidCallback? onTap;
  final bool error;

  @override
  Widget build(BuildContext context) => Tap3D(
        onTap: onTap,
        label: '$label photo',
        exclude: true,
        child: TaxiObDashed(
          color: error ? OnbInputBox.errorLine : TaxiObLook.dash,
          fill: error ? Form3D.fillError : TaxiObLook.tile,
          child: SizedBox.expand(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.asset(ListingArt.camera, width: DS.s(34), height: DS.s(34)),
                SizedBox(height: DS.s(4)),
                Text(label, maxLines: 1, style: Ink3D.text(11, FontWeight.w700, error ? Form3D.errorText : OnbLook.navy, letterSpacing: 0)),
              ],
            ),
          ),
        ),
      );
}

class TaxiObSlot extends StatelessWidget {
  const TaxiObSlot({super.key, this.photo, this.coverLabel, this.onAdd, this.addLabel = '', this.text, required this.height});

  final Widget? photo;
  final String? coverLabel;
  final VoidCallback? onAdd;
  final String addLabel;
  final String? text;
  final double height;

  bool get _cover => coverLabel != null;

  Widget _pill() => Container(
        padding: DS.sym(h: 12, v: 3),
        decoration: BoxDecoration(color: OnbLook.navy, borderRadius: DS.circular(12)),
        child: Text(coverLabel!, maxLines: 1, style: Ink3D.text(12, FontWeight.w700, Colors.white, letterSpacing: 0)),
      );

  @override
  Widget build(BuildContext context) {
    final p = photo;
    final art = DS.s(_cover ? 52 : 34);
    return SizedBox(
      height: DS.s(height),
      child: p != null
          ? Stack(
              fit: StackFit.expand,
              clipBehavior: Clip.none,
              children: [
                p,
                if (_cover) Positioned(left: 0, right: 0, bottom: DS.s(10), child: IgnorePointer(child: Center(child: _pill()))),
              ],
            )
          : Tap3D(
              onTap: onAdd,
              label: addLabel,
              child: TaxiObDashed(
                color: _cover ? OnbLook.royal : TaxiObLook.slotDash,
                fill: TaxiObLook.slot,
                radius: 20,
                child: SizedBox.expand(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Opacity(opacity: _cover || text != null ? 1 : 0.55, child: Image.asset(ListingArt.camera, width: art, height: art)),
                      if (text case final line?)
                        Padding(
                          padding: DS.sym(h: 4),
                          child: FittedBox(fit: BoxFit.scaleDown, child: Text(line, maxLines: 1, style: Ink3D.text(11, FontWeight.w700, OnbLook.navy, letterSpacing: 0))),
                        ),
                      if (_cover) Padding(padding: EdgeInsets.only(top: DS.s(8)), child: _pill()),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

class TaxiObRow extends StatelessWidget {
  const TaxiObRow({super.key, required this.label, required this.child, this.trailing, this.onTap, this.bad = false, this.error});

  final String label;
  final Widget child;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool bad;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final t = trailing;
    final e = error;
    final row = Padding(
      padding: DS.sym(h: 16, v: 11),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text.rich(OnbLook.labelSpan(label, OnbLook.captionStyle, required: true)),
                SizedBox(height: DS.s(2)),
                child,
                if (e != null) TaxiObError(e),
              ],
            ),
          ),
          if (t != null) Padding(padding: EdgeInsets.only(left: DS.s(10)), child: t),
        ],
      ),
    );
    return Material(
      color: bad || e != null ? Form3D.fillError : Colors.transparent,
      child: onTap == null ? row : InkWell(onTap: onTap, child: row),
    );
  }
}

class TaxiObReviewHead extends StatelessWidget {
  const TaxiObReviewHead({super.key, required this.name, required this.line});

  final String name;
  final String line;

  @override
  Widget build(BuildContext context) => Container(
        padding: DS.sym(h: 14, v: 8),
        decoration: BoxDecoration(gradient: TaxiObLook.reviewHead, borderRadius: DS.circular(22)),
        child: Row(
          children: [
            ExcludeSemantics(child: Image.asset(ListingArt.taxi, width: DS.s(96), height: DS.s(96))),
            SizedBox(width: DS.s(12)),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (name.isNotEmpty) Text(name, style: Ink3D.text(17, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
                  if (line.isNotEmpty) Text(line, style: Ink3D.text(12.5, FontWeight.w400, Ink3D.sub, letterSpacing: 0)),
                ],
              ),
            ),
          ],
        ),
      );
}
