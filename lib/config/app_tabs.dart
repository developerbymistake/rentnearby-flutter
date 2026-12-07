/// Bottom-nav tab indices — single source of truth. See main_screen.dart's
/// _screens list and tab_router.dart's switch for how these map to screens.
class AppTabs {
  static const int home = 0;
  static const int stays = 1;
  static const int trips = 2;
  static const int taxi = 3;
  static const int profile = 4;
  // Index 1 is never reused: switchToTab(1) opens /stay-browse for hub users.
  static const int happening = 5;
  // Traveller only (seeker shell); owners keep the Chats header icon.
  static const int chats = 6;
  static const int count = 7;

  // Owner shells name the slots by place, never by the Seeker meaning.
  static const int hub = 1;
  static const int centre = 2;
  static const int fourth = 3;

  // String keys matching the backend's master table (RentNearBy.Core.Models.AppTabKeys) —
  // TabConfigController reads active/rename state keyed by these, not by int index.
  // Trips and Chats are not in the master table, so they are always active (like Home).
  static const Map<int, String> tabKeys = {
    home: 'HOME',
    stays: 'STAYS',
    trips: 'TRIPS',
    taxi: 'TAXI',
    profile: 'PROFILE',
    happening: 'HAPPENING',
    chats: 'CHATS',
  };
}
