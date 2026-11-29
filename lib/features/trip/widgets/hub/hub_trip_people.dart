import 'package:bakhli/design/design.dart';
import 'package:flutter/material.dart';
import '../../../buddy/shared/widgets/buddy_avatar.dart';
import '../../../buddy/shared/widgets/buddy_badge.dart';
import '../../models/trip_joined_person.dart';
import '../../trip_strings_trip_tags.dart';
import 'hub_tokens.dart';

class HubTripTitleRow extends StatelessWidget {
  const HubTripTitleRow({super.key, required this.title, this.tag, this.tagTone = BuddyBadgeTone.grey});

  final String title;
  final String? tag;
  final BuddyBadgeTone tagTone;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      title,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: Ink3D.text(16, FontWeight.w700, HubTokens.ink, height: 1.5, letterSpacing: 0),
    );
    final t = tag;
    return Padding(
      padding: EdgeInsets.only(right: DS.s(50)),
      child: t == null
          ? text
          : Row(
              children: [
                Flexible(child: text),
                Gap.h(8),
                BuddyBadge(t, key: const ValueKey('hub-card-tag'), tone: tagTone),
              ],
            ),
    );
  }
}

class HubTripPeople extends StatelessWidget {
  const HubTripPeople({super.key, required this.people, required this.joinedCount});

  final List<TripJoinedPerson> people;
  final int joinedCount;

  @override
  Widget build(BuildContext context) {
    final alone = joinedCount <= 0;
    final style = Ink3D.text(12, FontWeight.w400, HubTokens.grey, height: 1.5, letterSpacing: 0);
    final shown = people.take(3).toList();
    return Row(
      key: const ValueKey('hub-card-people'),
      children: [
        if (!alone && shown.isNotEmpty) ...[
          ExcludeSemantics(
            child: BuddyAvatarStack(
              people: [for (final p in shown) p.avatar],
              extra: joinedCount > shown.length ? joinedCount - shown.length : 0,
              size: BuddyAvatarSize.sm,
            ),
          ),
          Gap.h(8),
        ],
        Flexible(
          child: Text(
            alone ? TripStringsTripTags.onlyYou : TripStringsTripTags.travellers(joinedCount + 1),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
      ],
    );
  }
}
