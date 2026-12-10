import 'models/outing_models.dart';

// Copy of record: Buddy_resume/trip_simple/COPY_FOR_OWNER.md sections 1-7, 10, 12 (other lanes add lines by request to APP-0).
abstract final class OutingStrings {
  static String word(OutingKind k) => switch (k) {
        OutingKind.plan => 'plan',
        OutingKind.event => 'event',
        OutingKind.ride => 'Bike Ride',
      };
  static String wordCap(OutingKind k) => switch (k) {
        OutingKind.plan => 'Plan',
        OutingKind.event => 'Event',
        OutingKind.ride => 'Bike Ride',
      };
  static String seatsWord(OutingKind k) => k == OutingKind.event ? 'spots' : 'seats';

  // 1. Trips tab (frames 0, 0b) and tour.
  static const String tripsHeaderKicker = 'Your journeys';
  static const String tripsHeader = 'Trips';
  static const String planCardTitle = 'Plan a trip';
  static const String planCardLine = 'Make a plan in a minute and invite your friends.';
  static const String planCardLineShort = 'Make a plan in a minute.';
  static const String eventCardTitle = 'Create an event';
  static const String eventCardLine = 'A meetup in your city. Friends and people nearby can join.';
  static const String eventCardLineShort = 'A meetup in your city.';
  static const String start = 'Start';
  static const String yourTrips = 'Your trips';
  static const String seeAll = 'See all';
  static const String noTripsYet = 'No trips yet. A plan or event you create will show up here.';
  static String inDays(int n) => n == 1 ? 'In 1 day' : 'In $n days';
  static String withinMonths(int n) => n == 1 ? 'Within 1 month' : 'Within $n months';
  static String going(int n) => '$n going';
  static const String tourPlanTitle = 'Plan a trip';
  static const String tourPlanBody = 'Pick a city and dates, then invite your friends.';
  static const String tourEventTitle = 'Create an event';
  static const String tourEventBody = 'Host a meetup in your city. Friends and people nearby can join.';

  // 2. Create flow.
  static String createHeader(OutingKind k) => switch (k) {
        OutingKind.plan => 'Create plan',
        OutingKind.event => 'Create event',
        OutingKind.ride => 'Create Bike Ride',
      };
  static const String next = 'Continue';
  static String createCta(OutingKind k) => createHeader(k);
  static const String whereTitle = 'Where to next?';
  static const String whereSub = 'Pick a city or a place.';
  static const String searchCity = 'Search a city';
  static const String searchCityOrPlace = 'Search a city or place';
  static const String popular = 'Popular';
  static const String eventWhereTitle = 'Where is it happening?';
  static String eventWhereSub(String district) => 'Pick a city in $district district';
  static const String pickDistrictCity = 'Pick a city in your district.';
  static const String nearYou = 'Near you';
  static String allCitiesIn(String district) => 'All cities in $district district';
  static const String didYouMean = 'Did you mean';
  static const String otherMatches = 'Other matches';
  static String districtLine(String district) => '$district district';
  static const String eventNameSubLead = 'Choose a name people will recognise in ';
  static const String cities = 'Cities';
  static String nameTitle(OutingKind k) => 'Name your ${word(k)}';
  static String nameSub(OutingKind k) => switch (k) {
        OutingKind.plan => 'Choose a name your friends will recognise',
        OutingKind.event => 'Choose a name people will recognise',
        OutingKind.ride => 'Choose a name your riders will recognise',
      };
  static const String namingTips = 'Naming tips';
  static String tipShort(OutingKind k) => k == OutingKind.event ? 'Say what it is in a few words' : 'Short and easy to remember';
  static const String tipPlace = 'Mention the place or the mood';
  static const String tipFun = 'Keep it fun';
  static String whenTitle(String city) => 'When are you off to $city?';
  static const String whenSub = 'An exact date, or roughly when.';
  static const String roughly = 'Roughly';
  static const String exactDate = 'Exact date';
  static const String selectTravelDates = 'Select travel dates';
  static const String thisWeekend = 'This weekend';
  static const String nextWeek = 'Next week';
  static const String today = 'Today';
  static const String tomorrow = 'Tomorrow';
  static const String roughTitle = 'When and how long';
  static const String withinTheNext = 'Within the next';
  static const String travellersSeeWindow = 'Travellers see a window';
  static String roughInfo(int n) => 'Your plan shows "within $n ${n == 1 ? 'month' : 'months'}", never a date. Add exact dates later.';
  static const String upToSixMonths = 'Up to 6 months ahead';
  static String months(int n) => n == 1 ? '1 month' : '$n months';
  static const String save = 'Save';
  static const String whoIsGoing = 'Who is going?';
  static const String adults = 'Adults';
  static const String children = 'Children';
  static const String upTo12 = 'Up to 12 people in all.';
  static String maxNightsLine(String date) => 'A plan can be up to 5 nights. Pick an end date up to $date.';
  static const String eventWhenTitle = 'When and how many?';
  static const String eventWhenSub = 'Date, start time and people';
  static const String date = 'Date';
  static const String time = 'Time';
  static const String seatsTitle = 'How many can join?';
  static const String seatsRow = 'How many can join';
  static String seatsSub(OutingKind k) =>
      k == OutingKind.event ? 'The most people who can come, you are not counted' : 'The most friends who can join, you are not counted';
  static const String people = 'People';
  static const String seatsInfo = 'Pick what feels right for the place and how you will travel.';
  static const String whoTitle = 'Who can join?';
  static const String whoRow = 'Who can join';
  static String whoSub(OutingKind k) => 'Choose who this ${word(k)} is for';
  static const String anyone = 'Anyone';
  static const String anyoneSub = 'All travellers are welcome';
  static const String men = 'Men';
  static const String menSub = 'Only male travellers';
  static const String women = 'Women';
  static const String womenSub = 'Only female travellers';
  static String anyoneSubOf(OutingKind k) => k == OutingKind.ride ? 'All riders are welcome' : anyoneSub;
  static String menSubOf(OutingKind k) => k == OutingKind.ride ? 'Only male riders' : menSub;
  static String womenSubOf(OutingKind k) => k == OutingKind.ride ? 'Only female riders' : womenSub;
  static String whoInfo(OutingKind k) => 'This helps everyone feel comfortable. You cannot change this after you create the ${word(k)}.';
  static String menCannotWomen(OutingKind k) => 'Men cannot create a women-only ${word(k)}.';
  static String womenCannotMen(OutingKind k) => 'Women cannot create a men-only ${word(k)}.';
  static String womenIsPlus(OutingKind k) => 'Women-only ${word(k)}s are a Plus feature. Your ${word(k)} stays open to anyone for now.';
  static const String seePlus = 'See Plus';
  static const String womenOnHold = 'Your subscription is on hold. Fix your payment to choose Women.';
  static const String fixPayment = 'Fix payment';
  static const String womenPending = 'We are confirming your purchase. Try again in a moment.';
  static const String genderMissing = 'Add your gender in Edit profile to choose Men or Women.';
  static const String editProfile = 'Edit profile';
  static const String visibilityTitle = 'Public or private?';
  static String visibilitySub(OutingKind k) => 'Control who can find and join your ${word(k)}';
  static String publicTitle(OutingKind k) => 'Public ${word(k)}';
  static String publicSub(OutingKind k) =>
      k == OutingKind.event ? 'Anyone nearby can see it and send a request' : 'Anyone can see it and send a request';
  static const String friendsTitle = 'Friends';
  static const String friendsSub = 'Only your friends can see it and join';
  static String privateTitle(OutingKind k) => 'Private ${word(k)}';
  static const String privateSub = 'Only people you invite can join';
  static const String visibilityInfo =
      'Public: you accept or decline each request. Friends: only your friends see it and can join. Private: you invite people with a link.';
  static String aboutTitle(OutingKind k) => switch (k) {
        OutingKind.plan => 'Tell travellers about it',
        OutingKind.event => 'Tell people about it',
        OutingKind.ride => 'Tell riders about it',
      };
  static const String aboutSub = 'We started it from your answers. Make it yours.';
  static const String whatToWrite = 'What should I write?';
  static String tapToAdd(OutingKind k) => 'Tap a line to add it to your ${word(k)}.';
  static const List<String> writeChips = [
    'Where you start from and how you travel',
    'What you like doing on a trip',
    'How you plan to share costs',
  ];
  static const List<String> rideWriteChips = [
    'Where you meet and your pace',
    'What to bring',
  ];
  static List<String> writeChipsOf(OutingKind k) => k == OutingKind.ride ? rideWriteChips : writeChips;
  static String created(OutingKind k) => '${wordCap(k)} created!';
  static String createdLine(OutingKind k) => switch (k) {
        OutingKind.plan => 'Now invite your friends and plan together.',
        OutingKind.event => 'Now invite your friends and get everyone together.',
        OutingKind.ride => 'Now invite your friends and ride together.',
      };
  static const String inviteFriends = 'Invite friends';
  static String openMy(OutingKind k) => 'Open my ${word(k)}';
  static String whoLine(JoinGender g) => switch (g) {
        JoinGender.anyone => 'Open to anyone',
        JoinGender.women => 'Women only',
        JoinGender.men => 'Men only',
      };
  static String aboutExact(String city, String dates, int seats, JoinGender g) =>
      "Going to $city, $dates. $seats seats for friends. ${whoLine(g)}. Let's share the ride and the costs.";
  static String aboutRough(String city, int months, int seats, JoinGender g) =>
      "Going to $city within $months ${months == 1 ? 'month' : 'months'}. $seats seats for friends. ${whoLine(g)}. Let's share the ride and the costs.";
  static String aboutEvent(String title, String date, String time, String place, int seats, JoinGender g) =>
      '$title on $date at $time, $place. $seats places. ${whoLine(g)}.';
  static const String allowLocationTitle = 'Allow your location';
  static const String allowLocationSub = 'Events are for places in your own district';
  static const String allowLocationInfo = 'We use your location to find your city and nearby people. You can turn it off anytime.';
  static const String allowLocation = 'Allow location';
  static const String locationOffTitle = 'Location is off';
  static const String locationOffSub = 'Events need your location to find your city';
  static const String locationOffInfo = 'Turn on location for Bakhli in your phone settings, then come back.';
  static const String findingCitySub = 'Finding your city';
  static const String cityNotFoundSub = 'We could not find your city yet';
  static const String noFixInfo = 'We could not read your location. Move to an open spot and try again.';
  static const String openSettings = 'Open settings';
  static const String notNow = 'Not now';
  static const String notOpenAreaTitle = 'Not open in your area yet';
  static const String notOpenAreaSub = 'Events are coming to more cities soon';
  static const String notOpenAreaInfo = 'You can still make a plan and invite friends.';
  static const String back = 'Back';
  static String offlineSaved(OutingKind k) => 'You are offline. Your ${word(k)} is saved, try again.';
  static String genderToast(OutingKind k, JoinGender g) => 'This ${word(k)} is for ${g == JoinGender.men ? 'men' : 'women'} only.';
  static const String textNotAllowed = 'Please remove contact details and links from the text.';
  static const String waitMoment = 'Please wait a moment and try again.';
  static String discardTitle(OutingKind k) => 'Discard this ${word(k)}?';
  static const String keepEditing = 'Keep editing';
  static const String discard = 'Discard';

  // 3. Page.
  static String seatsLeft(OutingKind k, int n) => '$n ${seatsWord(k)} left';
  static String goingLeft(OutingKind k, int going, int left) => '$going going · $left ${seatsWord(k)} left';
  static const String details = 'Details';
  static String goingWith(OutingKind k) => k == OutingKind.event ? 'Going' : 'Going with';
  static const String invite = 'Invite';
  static const String places = 'Places';
  static const String add = '+ Add';
  static const String addDay = '+ Add a day (optional)';
  static String addToYour(OutingKind k) => switch (k) {
        OutingKind.plan => 'Add to your trip, optional',
        OutingKind.event => 'Add to your event',
        OutingKind.ride => 'Add to your ride, optional',
      };
  static String staysIn(String city) => 'Stays in $city';
  static const String find = 'Find';
  static const String taxiLine = 'Pickup, sightseeing, drop';
  static const String rideToEvent = 'A ride to the event';
  static const String request = 'Request';
  static const String location = 'Location';
  static const String createdBy = 'Created by';
  static const String noPlacesTitle = 'No places yet';
  static const String noPlacesLine = 'Chat with your group first. Add places when you are ready.';
  static String requestsCount(int n) => n == 1 ? '1 request' : '$n requests';
  static const String review = 'Review';
  static const String messageGroup = 'Message group';
  static const String live = 'LIVE';
  static String onTheRoad(String dates) => 'On the road now · $dates';
  static const String tripExpenses = 'Trip expenses';
  static const String noExpenses = 'No expenses yet.';

  static const String requestToJoin = 'Request to join';
  static const String requestPending = 'Request pending';
  static const String ownerWillAnswer = 'The owner will answer soon';
  static const String join = 'Join';
  static String madeForFriends(String first, OutingKind k) => '$first made this ${word(k)} for friends';
  static const String cannotJoin = 'Cannot join';
  static String genderOnly(OutingKind k, JoinGender g) => 'This ${word(k)} is for ${g == JoinGender.men ? 'men' : 'women'} only';
  static const String full = 'Full';
  static String noSeatsLeft(OutingKind k) => 'No ${seatsWord(k)} left';
  static const String notTakingRequests = 'Not taking requests';
  static const String manyRequestsWaiting = 'The owner has many requests waiting';
  static const String askAgainLater = 'Ask again later';
  static String askAgainInDays(int n) => n == 1 ? 'You can ask again in 1 day' : 'You can ask again in $n days';
  static String askAgainOn(String date) => 'You can ask again on $date';
  static const String closed = 'Closed';
  static String notTakingPeople(OutingKind k) => 'This ${word(k)} is not taking new people';
  static String cannotJoinAgain(OutingKind k) => 'You cannot join this ${word(k)} again';
  static String readOnly(OutingKind k) => 'This ${word(k)} is read-only right now.';
  static const String requestSent = 'Request sent';
  static const String requestCancelled = 'Request cancelled';
  static String youJoined(OutingKind k) => 'You joined the ${word(k)}';
  static const String couldNotSend = 'Could not send. Try again.';

  static String editItem(OutingKind k) => 'Edit ${word(k)}';
  static const String members = 'Members';
  static const String inviteLink = 'Invite link';
  static String deleteItem(OutingKind k) => 'Delete ${word(k)}';
  static String leaveItem(OutingKind k) => 'Leave ${word(k)}';
  static const String muteChat = 'Mute chat';
  static String reportItem(OutingKind k) => 'Report ${word(k)}';
  static const String cancelRequest = 'Cancel request';
  static const String blockPerson = 'Block person';
  static String deleteTitle(OutingKind k) => 'Delete this ${word(k)}?';
  static const String deleteLine = 'It will be removed for everyone. This cannot be undone.';
  static const String cancel = 'Cancel';
  static const String delete = 'Delete';
  static const String removeMembersFirstTitle = 'Remove members first';
  static String removeMembersFirstLine(OutingKind k) => 'You can delete this ${word(k)} after you remove the other travellers.';
  static const String ok = 'OK';
  static String leaveTitle(OutingKind k) => 'Leave this ${word(k)}?';
  static const String leaveLine = 'You will stop getting messages from the group and your seat will open for someone else.';
  static const String leave = 'Leave';
  static String blockTitle(String first) => 'Block $first?';
  static String blockLine(OutingKind k) => "You will not see each other's profiles, ${word(k)}s or messages.";
  static const String block = 'Block';
  static const String reportLine = 'Tell us what is wrong. We look at every report.';
  static const String sendReport = 'Send report';
  static const String reportThanks = 'Thanks. We will look into it.';

  static String notAvailableTitle(OutingKind k) => 'This ${word(k)} is not available';
  static const String notAvailableLine = 'It may have been deleted, or you no longer have access.';
  static String removedFrom(OutingKind k) => 'You were removed from this ${word(k)}';
  static String offlineCopy(OutingKind k) => 'Offline. Your ${word(k)} is saved on this phone.';
  static const String offlineAction = 'You are offline. Try again when you are connected.';
  static String endedOn(OutingKind k, String date) => 'This ${word(k)} ended on $date. You can still read the chat and the places.';
  static String hasEnded(OutingKind k) => 'This ${word(k)} has ended';
  static String lockedOwner(OutingKind k) => 'This ${word(k)} is locked. Subscribe to Bakhli Plus to unlock it, or delete it.';
  static const String unlockWithPlus = 'Unlock with Plus';
  static String readOnlyMember(OutingKind k) => 'This ${word(k)} is read-only right now. The owner cannot update it.';
  static const String openChat = 'Open chat';
  static String lockedToast(OutingKind k) => 'This ${word(k)} is locked.';

  static String nameRow(OutingKind k) => '${wordCap(k)} name';
  static const String about = 'About';
  static const String dates = 'Dates';
  static const String city = 'City';
  static String typeRow(OutingKind k) => '${wordCap(k)} type';
  static String cityLocked(OutingKind k) => 'City cannot be changed after the ${word(k)} is created';
  static String whoLocked(OutingKind k) => 'Who can join cannot be changed after the ${word(k)} is created';
  static String typeLocked(OutingKind k) => '${wordCap(k)} type cannot be changed after the ${word(k)} is created';
  static const String placeLocked = 'Place cannot be changed after the event is created';
  static String seatsBelowJoined(int n) => '$n people already joined. Pick $n or more.';
  static String versionConflict(OutingKind k) => 'This ${word(k)} changed. We loaded the latest version.';
  static const String days = 'Days';
  static String day(int n) => 'Day $n';
  static const String addDayRow = '+ Add day';
  static String moveTo(String day) => 'Move to $day';
  static const String planByDate = 'Plan by date';
  static String placeCount(int n) => n == 1 ? '1 place' : '$n places';
  static const String moveUp = 'Move up';
  static const String moveDown = 'Move down';
  static const String remove = 'Remove';
  static const String addPlaces = '+ Add places';
  static const String roughDaysNote = 'Your dates are rough, so days have no dates yet.';
  static const String all = 'All';
  static const String added = 'Added';
  static String donePlaces(int n) => n == 1 ? 'Done · 1 place' : 'Done · $n places';
  static String placesCap(OutingKind k) => 'A ${word(k)} can have up to 60 places.';

  // 4. Requests, invites and links.
  static String pendingRequests(int n) => 'Pending Requests ($n)';
  static const String decline = 'Decline';
  static const String accept = 'Accept';
  static const String acceptedJoinChat = 'Accepted travellers join the group chat.';
  static const String viaLink = 'via link';
  static String cannotJoinThis(String first, OutingKind k) => '$first cannot join this ${word(k)}.';
  static const String searchFriends = 'Search friends';
  static String inviteN(int n) => n == 1 ? 'Invite 1 friend' : 'Invite $n friends';
  static const String invited = 'Invited';
  static const String joined = 'Joined';
  static const String removed = 'Removed';
  static const String shareInviteLink = 'Share invite link';
  static String linkAnyoneJoin(OutingKind k) => 'Anyone with this link can join this ${word(k)}.';
  static String linkAnyoneAsk(OutingKind k) => 'Anyone with this link can ask to join this ${word(k)}.';
  static String expiresInDays(int n) => n == 1 ? 'Expires in 1 day' : 'Expires in $n days';
  static String usesLeft(int n, int max) => 'Uses left $n of $max';
  static const String copyLink = 'Copy link';
  static const String share = 'Share';
  static const String makeNewLink = 'Make a new link';
  static const String newLinkTitle = 'Make a new link?';
  static const String newLinkLine = 'The old link will stop working.';
  static const String makeNewLinkCta = 'Make new link';
  static const String linkCopied = 'Link copied';
  static String joinItem(OutingKind k) => 'Join ${word(k)}';
  static const String sendRequest = 'Send request';
  static const String linkExpired = 'This invite link has expired. Ask the owner for a new one.';
  static const String linkUsedUp = 'This invite link is used up. Ask the owner for a new one.';
  static String invitedYou(String first, OutingKind k) => '$first invited you to this ${word(k)}';
  static String shareInvite(OutingKind k, String url) => 'Join my ${word(k)} on Bakhli: $url';
  static String sharePage(OutingKind k, String url) => 'See my ${word(k)} on Bakhli: $url';

  // 5. Chat.
  static String chatBanner(OutingKind k) => '${wordCap(k)} chats are for the group. Never send money to anyone.';
  static const String safetyTips = 'Safety tips';
  static const String muteNotifications = 'Mute notifications';
  static const String notificationsMuted = 'Notifications muted';
  static const String notificationsOn = 'Notifications on';
  static String membersLine(int n, String date, String city) => '${n == 1 ? '1 member' : '$n members'} · $date · $city';
  static const String membersCaps = 'MEMBERS';
  static const String you = 'You';
  static const String admin = 'Admin';
  static String removeTitle(String first) => 'Remove $first?';
  static String removeLine(OutingKind k) => 'They leave the ${word(k)} and cannot ask to join again.';
  static const String bannedMembers = 'Banned members';
  static String removedOn(String date) => 'Removed on $date';
  static const String unban = 'Unban';
  static String canAskAgain(String first) => '$first can ask to join again.';
  static String chatQuiet(OutingKind k) => 'This ${word(k)} chat is quiet';
  static const String sayHello = 'Say hello to your group.';
  static String onlyCanSend(String first) => 'Only $first can send messages';
  static const String plusToSend = 'You sent your free message, Plus to send';
  static const String chatReadOnly = 'This chat is read-only for now';
  static const String subscribeAgain = 'Subscribe again';
  static String joinedLine(String first) => '$first joined';
  static String leftLine(String first) => '$first left';
  static String removedLine(String first) => '$first was removed';

  // 6. My Trips, feed, Travel mode.
  static const String tabMyTrips = 'My Trips';
  static const String myEvents = 'My Events';
  static const String myRides = 'My Rides';
  static const String tabJoined = 'Joined';
  static const String tabPast = 'Past';
  static const String chipAll = 'All';
  static const String chipPlans = 'Plans';
  static const String chipEvents = 'Events';
  static const String chipRides = 'Bike Rides';
  static const String datesSet = 'Dates set';
  static const String datesOpen = 'Dates open';
  static String visibilityTag(OutingVisibility v) => switch (v) {
        OutingVisibility.public => 'Public',
        OutingVisibility.friends => 'Friends',
        OutingVisibility.private => 'Private',
      };
  static const String tagEnded = 'Ended';
  static const String tagLocked = 'Locked';
  static const String tagReadOnly = 'Read-only';
  static String lockedCard(String when) => 'Locked · $when';
  static const String deleteToUnlock = 'Delete a plan to unlock this one';
  static const String feedTitle = 'Join a Trip';
  static const String feedSubtitle = 'Trips, events & bike rides';
  static const String segTripPlans = 'Trip Plans';
  static String joinKind(OutingKind k) => switch (k) {
        OutingKind.plan => 'Trip',
        OutingKind.event => 'Event',
        OutingKind.ride => 'Bike Ride',
      };
  static String districtName(String district) => '$district district';
  static const String eventsIn = 'Events in ';
  static const String changeCity = 'Change';
  static String goingSpots(int going, int left) => '$going going · $left spots';
  static const String otherCities = 'OTHER DISTRICTS';
  static const String travelModeLine = 'Travel mode: Browse events in any district with Plus';
  static const String getPlus = 'Get Plus';
  static const String locationForEvents = 'Turn on location to see events near you.';
  static const String travelMode = 'Travel mode';
  static const String eventsAnyCity = 'Events in any district';
  static const String pickCityEvents = 'Pick a city to see its events';
  static String travelModeInfo(String city) => 'You are in $city. Travel mode shows events elsewhere, only for you.';

  // 7. Taxi and stay on dates.
  static const String taxiWhenTitle = 'When do you need the taxi?';
  static const String taxiWhenSub = 'Taxi drivers need the days';
  static String roughDatesInfo(int n) => 'Your plan says "within $n ${n == 1 ? 'month' : 'months'}". Choose the real dates.';
  static const String stayWhenTitle = 'When do you need the stay?';
  static const String stayWhenSub = 'Owners need the nights and who is going';
  static const String pickupTitle = 'Do you need a pickup from a hub?';
  static String pickupSub(String date) => 'Where drivers meet you on $date';
  static const String taxiDaysTitle = 'Which days do you need a taxi?';
  static const String taxiDaysSub = 'Taxi stays with you for the day. Pick the days.';
  static const String noSightseeingTaxi = 'No sightseeing taxi';
  static String yourPlaces(int n) => 'Your places ($n)';
  static const String placesShared = 'Shared with the driver so he knows the plan.';
  static const String eventPickupTitle = 'Do you need a pickup?';
  static String eventPickupSub(String place, String date, String time) => 'Taxi will take you to $place on $date at $time';
  static const String sortedByPlaces = 'Sorted by how close they are to your places.';
  static String placesToVisit(String places) => 'Places we plan to visit: $places.';

  // 10. Empty states (outing parts).
  static const String emptyBannedTitle = 'No banned members';
  static String emptyBannedLine(OutingKind k) => 'People you remove from this ${word(k)} show up here.';
  static const String noCityTitle = 'No city found';
  static const String noCityLine = 'Check the spelling or pick a popular city.';
  static String noSpotsTitle(String city) => 'No places listed for $city yet';
  static const String noSpotsLine = 'You can still plan the trip and chat with your group.';
  static const String noCityTravelLine = 'Check the spelling and try again.';
  static const String noStaysTitle = 'No stays here yet';
  static const String noStaysLine = 'Try again later, or ask your group about a stay.';
  static const String noPickupTitle = 'No pickup point here yet';
  static const String noPickupLine = 'Type where the driver should meet you.';

  // 11. Empty sections: the heading stays, one line under it.
  static String _things(OutingKind? k) => k == null ? 'plans, events or bike rides' : '${word(k)}s';
  static String joinedEmpty(OutingKind? k) => 'You have not joined any ${_things(k)} yet.';
  static String pastEmpty(OutingKind? k) => 'No past ${_things(k)} yet.';
  static String feedEmpty(OutingKind? k) => 'No ${_things(k)} here yet.';
  static const String noDatedOnes = 'Nothing with set dates yet.';
  static const String noOpenOnes = 'Nothing with open dates yet.';
  static const String noDetails = 'No details added yet.';
  static const String noRequests = 'No requests waiting.';
  static const String noFriendsToInvite = 'No friends to invite yet.';
  static const String noFriendFound = 'No friend found.';
  static const String reportNotTold = 'The owner is not told who reported.';

  // 12. Common toasts.
  static const String saved = 'Saved';
  static const String failed = 'Something went wrong. Try again.';
  static const String tryAgain = 'Try again';
  static const String retry = 'Retry';
}
