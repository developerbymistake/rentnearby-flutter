import '../../people/people_strings.dart';
import '../../rides/ride_strings.dart';

// Explore home copy (explore_tab_mock.html E-B1, E-L0, E-L1, E-D1). English, short, heading first.
abstract final class ExploreStrings {
  static const String searchHint = 'Search plans, events or places';
  static const String recommendedTitle = PeopleStrings.recommendedTitle;
  static const String trendingTitle = 'Trending Plans';
  static const String upcomingTitle = 'Upcoming Plans';
  // Explore home headings only; the see-all pages keep the two titles above.
  static const String homeTrendingTitle = 'Trending Trip Plans';
  static const String homeUpcomingTitle = 'Upcoming Trip Plans';
  static const String latestEventsTitle = 'Latest Events';
  static const String rideSquadsTitle = RideStrings.homeRail;
  static const String destinationsTitle = 'Popular Destinations';

  static const String travellersEmpty = 'No travellers yet';
  static const String trendingEmpty = 'No trending plans yet';
  static const String upcomingEmpty = 'No upcoming plans yet';
  static const String latestEventsEmpty = 'No events yet';
  static const String rideSquadsEmpty = 'No bike rides near you yet';
  static const String destinationsEmpty = 'No destinations yet';

  static const String statsRequests = 'Requests';
  static const String statsEnquiries = 'Enquiries';
  static const String statsJobs = 'Jobs';

  static const String followEyebrow = 'Instagram';
  static const String followTitle = 'Follow us';
  static const String followAction = 'Follow';
  static const String followSemantics = 'Follow us on Instagram';
}
