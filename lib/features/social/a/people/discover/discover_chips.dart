import 'package:flutter/material.dart';

import '../../../../../design/design.dart';
import '../../../b/widgets/social_widgets_b.dart';
import '../../../shared/social_models.dart';
import '../../social_strings_a.dart';

/// For you / Same trip / Near you (lock for Free).
class DiscoverChipsRow extends StatelessWidget {
  const DiscoverChipsRow({super.key, required this.selected, required this.nearLocked, required this.onSelect});

  final String selected;
  final bool nearLocked;
  final ValueChanged<String> onSelect;

  static Key keyOf(String chip) => ValueKey('discover_chip_$chip');

  static const List<String> shown = [DiscoverChips.forYou, DiscoverChips.sameTrip, DiscoverChips.near];

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: DS.gapInsets(l: 18, t: 16, r: 18, b: 4),
        child: Row(
          children: [
            for (var i = 0; i < shown.length; i++) ...[
              if (i > 0) Gap.h(8),
              KeyedSubtree(
                key: keyOf(shown[i]),
                child: SocialPickChip(
                  label: SocialStringsA.chipLabel(shown[i]),
                  selected: shown[i] == selected,
                  trailing: shown[i] == DiscoverChips.near && nearLocked ? Icons.lock_rounded : null,
                  onTap: () => onSelect(shown[i]),
                ),
              ),
            ],
          ],
        ),
      );
}
