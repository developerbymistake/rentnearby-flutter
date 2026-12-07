import '../buddy/shared/buddy_format.dart';
import 'item_limit_models.dart';

// Copy of record: Buddy_resume/trip_simple/COPY_FOR_OWNER.md section 9 and the frames S1-S9, L1-L11 of profile_settings_mock.html.
// Every number is a slot filled from `/social/me.limits`, the error data or the catalog, never a constant.
abstract final class ItemLimitStrings {
  static String word(ItemKind k) => switch (k) {
        ItemKind.plan => 'plan',
        ItemKind.event => 'event',
        ItemKind.ride => 'ride',
      };
  static String words(ItemKind k) => '${word(k)}s';
  static String count(int n, ItemKind k) => n == 1 ? '1 ${word(k)}' : '$n ${words(k)}';
  static String aWord(ItemKind k) => k == ItemKind.event ? 'an event' : 'a ${word(k)}';
  static String title(ItemKind k) => switch (k) {
        ItemKind.plan => 'Plan',
        ItemKind.event => 'Event',
        ItemKind.ride => 'Bike Ride',
      };

  // Buttons.
  static const String getPlus = 'Get Plus';
  static const String manageMyPlans = 'Manage my plans';
  static const String close = 'Close';
  static const String notNow = 'Not now';
  static const String ok = 'OK';
  static const String resubscribe = 'Resubscribe';
  static const String fixPayment = 'Fix payment';
  static const String resumeInPlay = 'Resume in Google Play';
  static const String resume = 'Resume';
  static const String priceUnavailable = 'Price unavailable';
  static const String seeMyRequests = 'See my requests';
  static const String subscribe = 'Subscribe';
  static const String subscribeAgain = 'Subscribe again';
  static const String delete = 'Delete';
  static const String unlock = 'Unlock';
  static const String unlockWithPlus = 'Unlock with Plus';
  static const String startFreeTrial = 'Start free trial';
  static const String gotIt = 'Got it';
  static const String done = 'Done';

  // S8, S9, L1, L1b, L2 (variants A-J of arch/04 7.2).
  static String youHave(int n, ItemKind k) => 'You have ${count(n, k)}';
  static String freeAtCap(ItemKind k, int free, int? paid) => paid == null || paid <= free
      ? 'Free accounts can have ${count(free, k)} at a time. Delete one you no longer need.'
      : 'Free accounts can have ${count(free, k)} at a time. Get Bakhli Plus for $paid, or delete one you no longer need.';
  static String plusAtCap(ItemKind k) => 'That is the most you can have at a time. Finish or delete one to create a new ${word(k)}.';
  static String capOnly(ItemKind k, int limit) => 'You can have ${count(limit, k)} at a time. Finish or delete one to create a new ${word(k)}.';
  static String cancelledAtCap(ItemKind k, String date, int free) =>
      'Your Plus ends on $date. After that you can have ${count(free, k)}, and the extra ones get locked. You can subscribe again anytime.';
  static const String paymentIssue = 'Payment issue';
  static String graceBody(ItemKind k, int paid) => 'We could not renew Bakhli Plus. Fix your payment in Google Play to keep your ${count(paid, k)}.';
  static const String onHoldTitle = 'Your subscription is on hold';
  static String onHoldBody(ItemKind k, int free) => 'You can create up to ${count(free, k)} until the payment is fixed. Your other ${words(k)} stay as they are.';
  static const String pausedTitle = 'Your subscription is paused';
  static String pausedBody(ItemKind k, String? date, int free) => date == null
      ? 'You can create up to ${count(free, k)} until it resumes.'
      : 'Paused until $date. You can create up to ${count(free, k)} until then.';
  static const String pendingTitle = 'Payment pending';
  static const String pendingBody = 'We are confirming your purchase. Plus starts as soon as it is done.';
  static String lockedAtCap(ItemKind k, int locked) =>
      '${count(locked, k)} ${locked == 1 ? 'is' : 'are'} locked. Subscribe again to unlock them. Delete a ${word(k)} to make room for a new one.';
  static const String plusFeatureTitle = 'This is a Plus feature';

  // L10, L10b (open join requests).
  static String openRequests(int n) => n == 1 ? 'You have 1 open request' : 'You have $n open requests';
  static String joinFree(int? paid) => paid == null
      ? 'Wait for an answer, or cancel one.'
      : 'Wait for an answer, or cancel one. Bakhli Plus lets you have $paid open requests.';
  static const String joinPlus = 'That is the most you can have at a time. Wait for an answer or cancel one.';
  static String joinOnHold(int free) => 'Until your payment is fixed you can have $free open requests.';
  static String joinPaused(int free) => 'Until your subscription resumes you can have $free open requests.';

  // L11 (new chats with people who are not friends, rolling 24 h).
  static const String chatsTitle = 'You reached your limit';
  static String chatsLine(int n) => 'You can start chats with $n new people a day.';
  static String availableAgain(String at) => 'Available again at $at.';
  static String chatsPlus(int paid) => 'Bakhli Plus lets you start $paid a day.';
  static const String chatsOnHold = 'Fix your payment in Google Play to start more chats again.';
  static const String chatsPaused = 'Resume your subscription in Google Play to start more chats again.';

  // PlusGate features (sheet layout of PlusSheets.limitReached).
  static String featureLine(String feature) => switch (feature) {
        'travelMode' => 'Travel mode shows events in any district before you arrive. It comes with Bakhli Plus.',
        'profileViews' => 'See who looked at your profile with Bakhli Plus.',
        'groupChat' => 'Send messages in plan and event chats with Bakhli Plus.',
        'nearMe' => 'Hear about new plans and events near you with Bakhli Plus.',
        'plusBadge' => 'Show a small crown on your profile with Bakhli Plus.',
        'womenOnly' => 'Women-only plans and events come with Bakhli Plus.',
        'peopleSearch' => 'See everyone going there and use smart filters with Bakhli Plus.',
        _ => 'This comes with Bakhli Plus.',
      };
  static const String fixToUse = 'Fix your payment in Google Play to use it again.';
  static const String resumeToUse = 'Resume your subscription in Google Play to use it again.';

  // L6, L7, S7, L3, L4, L5 (locked items).
  static String _join(List<String> parts) => switch (parts.length) {
        0 => '',
        1 => parts[0],
        2 => '${parts[0]} and ${parts[1]}',
        _ => '${parts.sublist(0, parts.length - 1).join(', ')} and ${parts.last}',
      };

  static String _lockedHead(int plans, int events, int rides) {
    final parts = [
      if (plans > 0) count(plans, ItemKind.plan),
      if (events > 0) count(events, ItemKind.event),
      if (rides > 0) count(rides, ItemKind.ride),
    ];
    if (parts.isEmpty) return '${count(plans, ItemKind.plan)} ${plans == 1 ? 'is' : 'are'} locked.';
    final total = plans + events + rides;
    return '${_join(parts)} ${parts.length == 1 && total == 1 ? 'is' : 'are'} locked.';
  }

  static String lockedBanner(int plans, int events, [int rides = 0]) => '${_lockedHead(plans, events, rides)} Subscribe to unlock or delete them.';

  /// No Subscribe possible (already entitled after a bounded unlock, or no Plus on sale): the card's "Delete a plan to unlock" family.
  static String lockedBannerOverLimit(int plans, int events, [int rides = 0]) {
    final kinds = [if (plans > 0) ItemKind.plan, if (events > 0) ItemKind.event, if (rides > 0) ItemKind.ride];
    final words = (kinds.isEmpty ? [ItemKind.plan] : kinds).map(aWord).toList();
    final what = words.length == 1 ? words.first : '${words.sublist(0, words.length - 1).join(', ')} or ${words.last}';
    return '${_lockedHead(plans, events, rides)} Delete $what to unlock one.';
  }

  static const String lockedSheetTitle = 'Locked plans and events';
  static const String subscribeUnlockAll = 'Subscribe to unlock all';
  static const String nothingLocked = 'Nothing is locked.';
  static const String lockedLoadFailed = 'Could not load. Try again.';
  static const String retry = 'Retry';
  static String rowLine(ItemKind k, String when) => '${title(k)} · $when';
  static const String tagLocked = 'Locked';
  static const String tagReadOnly = 'Read-only';
  static String lockedCard(String when) => 'Locked · $when';
  static String deleteToUnlock(ItemKind k) => 'Delete ${aWord(k)} to unlock this one';
  static String lockedPage(ItemKind k) => 'This ${word(k)} is locked. Subscribe to Bakhli Plus to unlock it, or delete it.';
  static String lockedPageOverLimit(ItemKind k) => 'This ${word(k)} is locked. Delete ${aWord(k)} to unlock this one.';
  static String readOnlyPage(ItemKind k) => 'This ${word(k)} is read-only right now. The owner cannot update it.';
  static String readOnlyShort(ItemKind k) => 'This ${word(k)} is read-only right now.';
  static String lockedToast(ItemKind k) => 'This ${word(k)} is locked.';
  static const String chatReadOnly = 'This chat is read-only for now';
  static String deleteItem(ItemKind k) => 'Delete ${word(k)}';
  static String deleteTitle(ItemKind k) => 'Delete this ${word(k)}?';
  static String deleteBody(ItemKind k) => 'It is removed for everyone. This cannot be undone.';
  static String deleted(ItemKind k) => '${title(k)} deleted';
  static const String cancel = 'Cancel';
  static const String couldNotDelete = 'Could not delete. Try again.';
  static const String plusBack = 'Plus is back.';
  static String leaveItem(ItemKind k) => 'Leave ${word(k)}';

  // L8 strips.
  static String stripEnds(String date) => 'Bakhli Plus ends on $date';
  static const String stripGrace = 'Payment issue. Fix it to keep Plus';
  static const String stripOnHold = 'Subscription on hold';
  static const String stripPaused = 'Subscription paused';
  static const String stripEnded = 'Bakhli Plus ended';

  // S1-S6h Plans & Billing for the Seeker.
  static const String plusName = 'Bakhli Plus';
  static const String plusTagline = 'More plans, more events and more ways to connect';
  static String perMonth(String price) => '$price / month';
  static const String renewsMonthly = 'Renews every month until you cancel';
  static const String finePrint = 'Auto-renews every month until cancelled. Price from Google Play. Manage or cancel anytime in Google Play.';
  static const String haveCoupon = 'Have a coupon?';
  static const String restorePurchases = 'Restore purchases';
  static const String whatYouGetHead = 'What you get';
  static const String free = 'Free';
  static const String plus = 'Plus';
  static const String youHaveHead = 'You have';
  static const String rowPlans = 'Plans';
  static const String rowEvents = 'Events';
  static const String rowRides = 'Bike Rides';
  static const String rowFriendRequests = 'Friend requests a day';
  static const String rowJoinRequests = 'Join requests open';
  static const String rowNewChats = 'New chats a day';
  static const String rowWomenOnly = 'Women-only plans';
  static const String rowProfileViews = 'Profile views';
  static const String rowTravelMode = 'Travel mode (events)';
  static const String rowPlusBadge = 'Plus badge';
  static const String rowPeopleSearch = 'People search and filters';
  static const String rowPeopleNear = 'People Near You';
  static const String countWord = 'Count';
  static const String seeWho = 'See who';
  static const String ownCity = 'Own district';
  static const String anyCity = 'Any district';
  static const String perkTravelMode = 'Travel mode';
  static const String perkTravelModeSub = 'See events in any district before you arrive';
  static const String perkProfileViews = 'Profile views';
  static const String perkProfileViewsSub = 'See who looked at your profile';
  static const String perkBadge = 'Plus badge';
  static const String perkBadgeSub = 'A small crown on your profile';
  static String usage(int used, int limit) => '$used of $limit';
  static String usageLocked(int used, int limit, int locked) => '$used of $limit open, $locked locked';
  static String havePlansEvents(int plans, int events, int? rides) =>
      rides == null ? '$plans plans and $events events' : '$plans plans, $events events and $rides bike rides';
  static const String haveWomenOnly = 'Women-only plans and events';
  static String haveFriendRequests(int n) => '$n friend requests a day';
  static const String haveProfileViews = 'See who viewed your profile';
  static const String haveTravelBadge = 'Travel mode and Plus badge';
  static const String tagActive = 'Active';
  static const String tagTrial = 'Trial';
  static const String tagCancelled = 'Cancelled';
  static const String tagEnded = 'Ended';
  static const String tagIssue = 'Payment issue';
  static const String tagOnHold = 'On hold';
  static const String tagPaused = 'Paused';
  static String renewsOnPrice(String date, String? price) => price == null ? 'Renews on $date' : 'Renews on $date · $price / month';
  static String endsOn(String date) => 'Ends on $date';
  static String endedOn(String date) => 'Ended on $date';
  static const String couldNotRenew = 'We could not renew your plan';
  static const String onHoldLine = 'Subscription on hold';
  static String pausedLine(String? date) => date == null ? 'Subscription paused' : 'Paused. Resumes on $date';
  static String afterEnd(String date, int freePlans, int freeEvents, [int? freeRides]) => freeRides == null
      ? 'After $date you go back to $freePlans plans and $freeEvents events. Extra plans and events get locked until you subscribe again or delete them.'
      : 'After $date you go back to $freePlans plans, $freeEvents events and ${count(freeRides, ItemKind.ride)}. '
          'Extra plans, events and rides get locked until you subscribe again or delete them.';
  static String lockedNote(int plans, int events, [int rides = 0]) {
    final parts = [if (plans > 0) count(plans, ItemKind.plan), if (events > 0) count(events, ItemKind.event), if (rides > 0) count(rides, ItemKind.ride)];
    final total = plans + events + rides;
    return '${_join(parts)} ${total == 1 ? 'is' : 'are'} locked. Delete them or subscribe again to unlock.';
  }

  static const String manageLocked = 'Manage locked plans';
  static const String graceNote = 'Payment issue. Fix it in Google Play to keep your plan.';
  static const String onHoldNote = 'Your subscription is on hold. Fix your payment in Google Play to turn it back on.';
  static String pausedNote(String? date) => date == null ? 'Your subscription is paused.' : 'Your subscription is paused until $date.';
  static const String nothingToRestoreTitle = 'Restore purchases';
  static const String nothingToRestore = 'We found nothing to restore on this Google account. If you bought Plus on another account, sign in to it.';
  static const String restored = 'Restored. Plus is active.';
  static const String otherAccount = 'This purchase belongs to another Bakhli account. Sign in to that account to use it.';
  static const String couponInvalid = 'This coupon is not valid.';
  static const String plusActiveTitle = 'Plus is active';
  static String plusActiveBody(int? plans, int? events, int? rides) => plans == null || events == null
      ? 'You can now create more plans and events, and see who viewed you.'
      : 'You can now create up to ${havePlansEvents(plans, events, rides)}, and see who viewed you.';
  static const String confirming = 'Confirming your purchase. Please do not close the app.';
  static const String paidPlansComing = 'Bakhli Plus is not available right now.';

  // S6h history.
  static String historyRow(String planName) => '$planName, 1 month';
  static const String paid = 'Paid';
  static const String refundedWord = 'Refunded';

  static String date(DateTime d) => BuddyFormat.dayMonth(d.isUtc ? d.toLocal() : d);
}
