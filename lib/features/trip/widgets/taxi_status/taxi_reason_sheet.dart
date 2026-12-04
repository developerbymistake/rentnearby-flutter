import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/sheet_close_button.dart';
import 'package:bakhli/design/extra/taxi_status_look.dart';
import 'package:flutter/material.dart';

class TaxiReasonSheet<T> extends StatefulWidget {
  const TaxiReasonSheet({
    super.key,
    required this.title,
    this.subtitle,
    this.reasons = const [],
    this.initial,
    this.labelOf,
    this.chipKeyOf,
    required this.confirmLabel,
    required this.confirmKey,
    required this.onConfirm,
  });

  final String title;
  final String? subtitle;
  final List<T> reasons;
  final T? initial;
  final String Function(T reason)? labelOf;
  final Key Function(T reason)? chipKeyOf;
  final String confirmLabel;
  final Key confirmKey;
  final void Function(BuildContext context, T? reason) onConfirm;

  static Future<R?> show<R>(BuildContext context, Widget sheet) =>
      SheetFrame.show<R>(context, builder: (_) => sheet, constraints: const BoxConstraints());

  @override
  State<TaxiReasonSheet<T>> createState() => _TaxiReasonSheetState<T>();
}

class _TaxiReasonSheetState<T> extends State<TaxiReasonSheet<T>> {
  late T? _picked = widget.initial;

  @override
  Widget build(BuildContext context) {
    final sub = widget.subtitle;
    final labelOf = widget.labelOf;
    return Container(
      width: double.infinity,
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
      padding: DS.insets(l: 18, t: 10, r: 18).copyWith(bottom: DS.s(20) + MediaQuery.paddingOf(context).bottom),
      decoration: BoxDecoration(
        color: DesignColors.surface,
        borderRadius: DS.br(TaxiStatusLook.sheetRadius),
        boxShadow: DS.shadows(TaxiStatusLook.sheetShadow),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(child: Container(width: DS.s(40), height: DS.s(4), decoration: BoxDecoration(color: Ink3D.line, borderRadius: DS.circular(2)))),
          Gap.v(10),
          Row(
            children: [
              const Art3D(asset: ListingArt.warning, size: 44, shadowBlur: 4, shadowOffset: Offset(2, 4)),
              Gap.h(12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.title, style: Ink3D.text(24, FontWeight.w700, Ink3D.title, height: 1.2, letterSpacing: 0)),
                    if (sub != null && sub.isNotEmpty) Text(sub, style: Ink3D.text(14, FontWeight.w400, Ink3D.sub, height: 1.4, letterSpacing: 0)),
                  ],
                ),
              ),
              const SheetCloseButton(large: true),
            ],
          ),
          Gap.v(16),
          if (widget.reasons.isNotEmpty && labelOf != null)
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final r in widget.reasons)
                      BigOptionRow(
                        key: widget.chipKeyOf?.call(r),
                        title: labelOf(r),
                        compact: true,
                        selected: r == _picked,
                        tone: ListingTone.indigo,
                        onTap: () => setState(() => _picked = r),
                      ),
                  ],
                ),
              ),
            ),
          Gap.v(4),
          GradientPillButton(
            key: widget.confirmKey,
            tone: ListingTone.indigo,
            danger: true,
            label: widget.confirmLabel,
            onTap: () => widget.onConfirm(context, _picked),
          ),
        ],
      ),
    );
  }
}
