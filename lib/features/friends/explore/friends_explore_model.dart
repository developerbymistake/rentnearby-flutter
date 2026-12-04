import 'dart:math' as math;

import '../../buddy/shared/buddy_json.dart';
import '../../explore/models/explore_models.dart';

/// `GET /friends/explore`: latest active first. Plus pages by [nextCursor]; free gets one page and a locked count.
class FriendsExplore {
  const FriendsExplore({this.items = const [], this.lockedCount = 0, this.nextCursor});

  final List<PersonCard> items;
  final int lockedCount;
  final String? nextCursor;

  factory FriendsExplore.fromJson(Map<String, dynamic> j) => FriendsExplore(
        items: BuddyJson.list(j['items'], PersonCard.fromJson),
        lockedCount: math.max(0, BuddyJson.integer(j['lockedCount'])),
        nextCursor: BuddyJson.strOrNull(j['nextCursor']),
      );
}
