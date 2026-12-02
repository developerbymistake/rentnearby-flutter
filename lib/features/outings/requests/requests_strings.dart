import '../models/outing_models.dart';
import '../outing_strings.dart';

// Lines of the requests, members and invite screens that OutingStrings does not carry (COPY_FOR_OWNER sections 4, 5, 12).
abstract final class RequestsStrings {
  static const String noSeatsToast = 'No seats left.';
  static String friendsNote(OutingKind k, String first) => 'Friends ${OutingStrings.word(k)} · $first is your friend';
  static String addGenderToJoin(OutingKind k) => 'Add your gender in Edit profile to join this ${OutingStrings.word(k)}.';
  static const String removed = 'Removed';
  static const String declined = 'Request declined';
  static String joinedTo(String first) => '$first joined';
  static const String inviteLimit = 'You can send 30 invites a day. Try again later.';
  static String inviteSentTo(String first) => 'Invite sent to $first';
  static String invitesSent(int n) => '$n invites sent';
  static String couldNotInvite(String first) => 'Could not invite $first.';
  static const String gettingLink = 'Getting your link...';
  static const String expiresIn = 'Expires in';
  static String days(int n) => n == 1 ? '1 day' : '$n days';
  static const String usesLeftLabel = 'Uses left';
  static String usesOf(int n, int max) => '$n of $max';
  static const String requestPendingShort = 'Request pending';
  static const String inviteDeclined = 'Invite declined';
  static const String socialOnHold = 'New accounts can join a day after sign up. Try again tomorrow.';
  static const String openItem = 'Open';
  static String cannotJoinReason(String? reason, OutingKind k, JoinGender g) => switch (reason) {
        'gender' => OutingStrings.genderOnly(k, g),
        'full' => OutingStrings.noSeatsLeft(k),
        'requested' => OutingStrings.ownerWillAnswer,
        'member' => OutingStrings.youJoined(k),
        _ => OutingStrings.notTakingPeople(k),
      };

  // Join note sheet (unreferenced until frame J1 is approved, OPEN 7).
  static String noteLabel(String first) => 'A note for $first';
  static const String optional = '(optional)';
  static String noteSeen(String first) => '$first sees this with your request.';
  static String counter(int n, int max) => '$n/$max';
  static const int noteMax = 200;
}
