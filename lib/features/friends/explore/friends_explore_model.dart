import 'dart:math' as math;

import '../../buddy/shared/buddy_json.dart';
import '../../explore/models/explore_models.dart';

/// `GET /friends/explore`: one bounded list, latest active first; a locked person is only counted.
class FriendsExplore {
  const FriendsExplore({this.items = const [], this.lockedCount = 0});

  final List<PersonCard> items;
  final int lockedCount;

  factory FriendsExplore.fromJson(Map<String, dynamic> j) => FriendsExplore(
        items: BuddyJson.list(j['items'], PersonCard.fromJson),
        lockedCount: math.max(0, BuddyJson.integer(j['lockedCount'])),
      );
}
