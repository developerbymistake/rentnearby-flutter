import '../../shared/social_models.dart';
import '../connections/connections_strings.dart';
import '../social_strings_a.dart';

abstract final class PeopleStrings {
  static const String followRequests = ConnectionsStrings.followRequests;
  static const String closeFriends = ConnectionsStrings.closeFriends;
  static const String newTraveller = 'New traveller';

  static String requestsLabel(int n) => n > 0 ? '$followRequests, $n waiting' : followRequests;

  static String countLabel(int n, String label) => '$n $label';

  static String handleLine(String? username, String? city) =>
      [username ?? '', city ?? ''].where((s) => s.trim().isNotEmpty).join(' · ');

  // One short pill per card: "3 mutual", "Follows you", "Also Bhimtal", a tag, else "New traveller".
  static String reasonPill(DiscoverReason r) {
    if (r.kind == DiscoverReasonKinds.mutual && r.mutualCount <= 0) return SocialStringsA.chipMutual;
    final s = SocialStringsA.reasonShort(r);
    return s.isEmpty ? newTraveller : s;
  }
}
