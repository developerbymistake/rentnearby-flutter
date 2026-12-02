import 'package:flutter/material.dart';

import '../../../design/design.dart';

/// The small Plus crown next to a name (mock `.crown`); shown only when the server says the person shows the badge.
class PlusCrown extends StatelessWidget {
  const PlusCrown({super.key, required this.show, this.size = 20});

  final bool show;
  final double size;

  static const Key crownKey = ValueKey('plus_crown');
  static const String label = 'Bakhli Plus';

  @override
  Widget build(BuildContext context) {
    if (!show) return const SizedBox.shrink();
    return Semantics(
      key: crownKey,
      label: label,
      excludeSemantics: true,
      child: Art3D(asset: ListingArt.crown, size: size, shadowBlur: 2, shadowOffset: const Offset(1, 2)),
    );
  }
}
