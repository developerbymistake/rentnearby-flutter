import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../design/design.dart';


class StayObField extends StatelessWidget {
  const StayObField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.hint,
    this.look = OnbBoxLook.tinted,
    this.area = false,
    this.maxLength,
    this.inputFormatters,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.onChanged,
    this.errorText,
    this.helperText,
    this.suffixText,
    this.prefixText,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint;
  final OnbBoxLook look;
  final bool area;
  final int? maxLength;
  final List<TextInputFormatter>? inputFormatters;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final ValueChanged<String>? onChanged;
  final String? errorText;
  final String? helperText;
  final String? suffixText;
  final String? prefixText;

  Widget _counter() => ValueListenableBuilder<TextEditingValue>(
        valueListenable: controller,
        builder: (context, v, _) => Text('${v.text.characters.length}/$maxLength', style: OnbLook.captionStyle),
      );

  @override
  Widget build(BuildContext context) {
    final bad = errorText != null && errorText!.isNotEmpty;
    final prefix = prefixText;
    final suffix = suffixText;
    Widget field = TextField(
      controller: controller,
      focusNode: focusNode,
      maxLength: maxLength,
      maxLines: area ? null : 1,
      minLines: area ? 2 : null,
      keyboardType: keyboardType,
      textCapitalization: textCapitalization,
      inputFormatters: inputFormatters,
      onChanged: onChanged,
      style: OnbLook.valueStyle,
      cursorColor: OnbLook.royal,
      // A tall box continues below the caret (second line, counter, border): keep all of it above the button.
      scrollPadding: area ? OnbInputBox.fieldScrollPadding.copyWith(bottom: DS.s(124)) : OnbInputBox.fieldScrollPadding,
      decoration: OnbInputBox.decoration(hint).copyWith(hintMaxLines: area ? 3 : 1),
    );
    if (prefix != null) {
      field = Row(children: [
        Text(prefix, style: OnbLook.valueStyle),
        Gap.h(8),
        Expanded(child: field),
      ]);
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OnbInputBox(
          look: look,
          focusNode: focusNode,
          bad: bad,
          minHeight: area ? 96 : null,
          counter: area && maxLength != null ? _counter() : null,
          trailing: suffix == null ? null : Text(suffix, style: Ink3D.text(12, FontWeight.w700, OnbLook.navy, letterSpacing: 0)),
          child: field,
        ),
        if (!area && maxLength != null) Align(alignment: Alignment.centerRight, child: Padding(padding: DS.insets(t: 4, r: 6), child: _counter())),
        FieldMessage(error: errorText, helper: helperText),
      ],
    );
  }
}

class StayObPicker extends StatelessWidget {
  const StayObPicker({super.key, required this.label, required this.onTap, this.value, this.hint = '', this.errorText});

  final String label;
  final VoidCallback onTap;
  final String? value;
  final String hint;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final v = value;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Tap3D(
          onTap: onTap,
          label: '$label, ${v ?? hint}',
          exclude: true,
          child: OnbInputBox(
            look: OnbBoxLook.tinted,
            bad: errorText != null && errorText!.isNotEmpty,
            trailing: Icon(Icons.arrow_drop_down_rounded, size: DS.s(24), color: OnbLook.navy),
            child: Text(v ?? hint, style: v == null ? OnbLook.hintStyle : OnbLook.valueStyle),
          ),
        ),
        FieldMessage(error: errorText),
      ],
    );
  }
}

class StayObReadOnly extends StatelessWidget {
  const StayObReadOnly(this.value, {super.key});

  final String value;

  @override
  Widget build(BuildContext context) => OnbInputBox(look: OnbBoxLook.tinted, locked: true, child: Text(value, style: OnbLook.valueStyle));
}

class StayObChips extends StatelessWidget {
  const StayObChips({super.key, required this.labels, required this.selected, required this.onTap, this.semanticLabels, this.columns});

  final List<String> labels;
  final List<String>? semanticLabels;
  final int selected;
  final ValueChanged<int> onTap;
  final int? columns;

  static const Color _line = Color(0xFFE6EBFA);

  Widget _chip(int i) {
    final on = i == selected;
    final text = Text(
      labels[i],
      maxLines: columns == null ? 1 : 2,
      textAlign: TextAlign.center,
      style: Ink3D.text(13.5, FontWeight.w600, on ? Colors.white : Ink3D.body, letterSpacing: 0),
    );
    return Tap3D(
      onTap: () => onTap(i),
      selected: on,
      label: semanticLabels?[i] ?? labels[i],
      exclude: true,
      child: Container(
        constraints: BoxConstraints(minHeight: DS.s(46)),
        alignment: Alignment.center,
        padding: DS.sym(h: 8, v: 9),
        decoration: BoxDecoration(
          gradient: on ? OnbLook.fill : null,
          color: on ? null : Colors.white,
          borderRadius: DS.circular(16),
          border: Border.all(color: on ? OnbLook.royal : _line, width: DS.s(2)),
        ),
        child: columns == null ? FittedBox(fit: BoxFit.scaleDown, child: text) : text,
      ),
    );
  }

  Widget _row(int from, int cells) => IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = from; i < from + cells; i++) ...[
              if (i > from) Gap.h(8),
              Expanded(child: i < labels.length ? _chip(i) : const SizedBox.shrink()),
            ],
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final n = columns ?? labels.length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var from = 0; from < labels.length; from += n) ...[
          if (from > 0) Gap.v(8),
          _row(from, n),
        ],
      ],
    );
  }
}

class StayObToggle extends StatelessWidget {
  const StayObToggle({super.key, required this.label, required this.value, required this.onChanged});

  static const Color _line = Color(0xFFE3E9F9);

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Semantics(
        toggled: value,
        label: label,
        onTap: () => onChanged(!value),
        excludeSemantics: true,
        child: Padding(
          padding: DS.gapInsets(b: 7),
          child: Material(
            color: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: DS.circular(16), side: BorderSide(color: _line, width: DS.s(2))),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => onChanged(!value),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: DS.s(48)),
                child: Padding(
                  padding: DS.insets(l: 16, r: 14),
                  child: Row(children: [
                    Expanded(child: Text(label, style: Ink3D.text(14, FontWeight.w600, Ink3D.title, letterSpacing: 0, height: 1.35))),
                    Gap.h(12),
                    IgnorePointer(child: Switch3D(tone: ListingTone.indigo, value: value, onChanged: (_) {})),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
}

class StayObTimes extends StatelessWidget {
  const StayObTimes({super.key, required this.checkIn, required this.checkOut, required this.onCheckIn, required this.onCheckOut});

  final String checkIn;
  final String checkOut;
  final VoidCallback onCheckIn;
  final VoidCallback onCheckOut;

  // A white box with a royal edge and a chevron, so it reads as something to tap.
  Widget _cell(String label, String value, VoidCallback onTap) => Expanded(
        child: Semantics(
          button: true,
          label: '$label, $value',
          onTap: onTap,
          excludeSemantics: true,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            OnbLabel(label, top: false),
            Material(
              color: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: DS.circular(16), side: BorderSide(color: OnbLook.royal, width: DS.s(2))),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: DS.s(48)),
                  child: Padding(
                    padding: DS.insets(l: 14, r: 8),
                    child: Row(children: [
                      Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: OnbLook.valueStyle))),
                      Icon(Icons.expand_more_rounded, size: DS.s(22), color: OnbLook.navy),
                    ]),
                  ),
                ),
              ),
            ),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _cell('Check-in', checkIn, onCheckIn),
        Gap.h(12),
        _cell('Check-out', checkOut, onCheckOut),
      ]);
}

class _DashedBox extends CustomPainter {
  const _DashedBox({required this.line, required this.fill, required this.radius});

  final Color line;
  final Color fill;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final box = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius));
    canvas.drawRRect(box, Paint()..color = fill);
    final paint = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = DS.s(2);
    for (final m in (Path()..addRRect(box.deflate(1))).computeMetrics()) {
      for (var d = 0.0; d < m.length; d += DS.s(11)) {
        canvas.drawPath(m.extractPath(d, d + DS.s(6)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBox old) => old.line != line || old.fill != fill || old.radius != radius;
}

class StayObAddRow extends StatelessWidget {
  const StayObAddRow({super.key, required this.label, required this.onTap});

  static const Color _dash = Color(0xFF93C5FD);

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap3D(
        onTap: onTap,
        label: label,
        exclude: true,
        child: CustomPaint(
          painter: _DashedBox(line: _dash, fill: Colors.white, radius: DS.radius(18)),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: DS.s(46)),
            child: Center(
              child: Padding(
                padding: DS.sym(h: 12, v: 12),
                child: Text(label, textAlign: TextAlign.center, style: Ink3D.text(13, FontWeight.w600, OnbLook.navy, letterSpacing: 0)),
              ),
            ),
          ),
        ),
      );
}

class StayObPhotoSlot extends StatelessWidget {
  const StayObPhotoSlot({super.key, required this.label, required this.onTap, this.cover});

  static const Color _dash = Color(0xFFBFD3FD);
  static const Color _fill = Color(0xFFF4F8FF);

  final String label;
  final VoidCallback onTap;
  final String? cover;

  @override
  Widget build(BuildContext context) {
    final c = cover;
    final big = c != null;
    return Tap3D(
      onTap: onTap,
      label: label,
      exclude: true,
      child: CustomPaint(
        painter: _DashedBox(line: big ? OnbLook.royal : _dash, fill: _fill, radius: DS.radius(20)),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Opacity(opacity: big ? 1 : 0.55, child: Image.asset(ListingArt.camera, width: DS.s(big ? 52 : 34), height: DS.s(big ? 52 : 34), fit: BoxFit.contain)),
              if (big) ...[
                Gap.v(8),
                Container(
                  padding: DS.sym(h: 12, v: 3),
                  decoration: BoxDecoration(color: OnbLook.navy, borderRadius: DS.circular(12)),
                  child: Text(c, style: Ink3D.text(12, FontWeight.w700, Colors.white, letterSpacing: 0)),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}
