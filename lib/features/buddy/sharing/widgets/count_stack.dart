import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../../shared/buddy_look.dart';
import '../../shared/widgets/buddy_avatar.dart';

class CountStack extends StatelessWidget {
  const CountStack({super.key, required this.people, this.extra = 0});

  final List<({String initial, String seed, String? photoUrl})> people;
  final int extra;

  @override
  Widget build(BuildContext context) {
    final box = DS.s(BuddyAvatarSize.xs.box);
    final step = box - DS.s(10);
    final items = <Widget>[
      for (final p in people) BuddyAvatar(initial: p.initial, seed: p.seed, size: BuddyAvatarSize.xs, ring: true, photoUrl: p.photoUrl),
      if (extra > 0)
        Container(
          key: const ValueKey('travellers_count_more'),
          width: box,
          height: box,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(colors: BuddyLook.avatarGradients.last, begin: Alignment.topLeft, end: Alignment.bottomRight),
            border: Border.all(color: DesignColors.surface, width: DS.s(2)),
          ),
          child: Text('+$extra', maxLines: 1, textScaler: TextScaler.noScaling, style: Ink3D.text(11.5, FontWeight.w700, DesignColors.onPrimary, letterSpacing: 0)),
        ),
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      width: box + step * (items.length - 1),
      height: box,
      child: Stack(children: [for (var i = 0; i < items.length; i++) Positioned(left: step * i, top: 0, child: items[i])]),
    );
  }
}
