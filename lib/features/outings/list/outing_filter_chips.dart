import 'package:flutter/material.dart';

import '../../../design/design.dart';

/// Filter chips of frames 12, 15, 15b, F1 and T1 (mock `.chips` with text only): the existing ChoicePill without art
/// in a Wrap; the date quick picks keep [QuickPickChips] with the calendar.
class OutingFilterChips extends StatelessWidget {
  const OutingFilterChips({super.key, required this.picks, this.selectedId, required this.onPick, required this.tone, this.singleLine = false});

  final List<QuickPick> picks;
  final String? selectedId;
  final ValueChanged<QuickPick> onPick;
  final ListingTone tone;

  /// One line that scrolls sideways instead of wrapping.
  final bool singleLine;

  static Key chipKey(String id) => ValueKey('filter_$id');

  @override
  Widget build(BuildContext context) {
    final chips = [
      for (final p in picks) ChoicePill(key: chipKey(p.id), tone: tone, label: p.label, selected: p.id == selectedId, onTap: () => onPick(p)),
    ];
    if (!singleLine) return Wrap(spacing: DS.gh(8), runSpacing: DS.gv(8), children: chips);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(children: [for (var i = 0; i < chips.length; i++) ...[if (i > 0) Gap.h(8), chips[i]]]),
    );
  }
}
