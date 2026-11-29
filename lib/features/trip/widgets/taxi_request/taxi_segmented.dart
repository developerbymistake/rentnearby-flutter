import 'package:bakhli/design/design.dart';
import 'package:flutter/material.dart';

class TaxiSegmented extends StatelessWidget {
  const TaxiSegmented({
    super.key,
    required this.labels,
    required this.keys,
    required this.selected,
    required this.onChanged,
    this.enabled,
  });

  final List<String> labels;
  final List<Key> keys;
  final int selected;
  final ValueChanged<int> onChanged;
  final bool Function(int index)? enabled;

  static const double _cell = 40;
  static const Duration _slide = Duration(milliseconds: 220);

  @override
  Widget build(BuildContext context) {
    final tone = ListingTone.indigo;
    final n = labels.length;
    final x = n < 2 ? 0.0 : -1 + 2 * selected / (n - 1);
    return Container(
      padding: DS.all(4),
      decoration: BoxDecoration(
        color: DesignColors.surface,
        borderRadius: DS.circular(_cell / 2 + 4),
        boxShadow: [BoxShadow(color: DesignColors.textStrong.withValues(alpha: Alpha.tint), offset: DS.shadowOffset(const Offset(0, 2)), blurRadius: DS.shadowBlur(8))],
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedAlign(
              duration: _slide,
              curve: Curves.easeOutCubic,
              alignment: Alignment(x, 0),
              child: FractionallySizedBox(
                widthFactor: 1 / n,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: tone.gradient,
                    borderRadius: DS.circular(_cell / 2),
                    boxShadow: [BoxShadow(color: tone.shadow.withValues(alpha: Alpha.scrim), offset: DS.shadowOffset(const Offset(1.1, 4)), blurRadius: DS.shadowBlur(8))],
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (var i = 0; i < n; i++) Expanded(child: _cellAt(i)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _cellAt(int i) {
    final live = enabled?.call(i) ?? true;
    final on = i == selected;
    return Tap3D(
      onTap: live
          ? () {
              if (!on) onChanged(i);
            }
          : null,
      selected: on,
      label: labels[i],
      exclude: true,
      child: Opacity(
        opacity: live ? 1 : 0.45,
        child: Container(
          key: keys[i],
          constraints: BoxConstraints(minHeight: DS.s(_cell)),
          alignment: Alignment.center,
          padding: DS.sym(h: 6),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: AnimatedDefaultTextStyle(
              duration: _slide,
              style: Ink3D.text(13, FontWeight.w700, on ? DesignColors.onPrimary : Ink3D.sub, letterSpacing: 0),
              child: Text(labels[i], maxLines: 1, softWrap: false),
            ),
          ),
        ),
      ),
    );
  }
}
