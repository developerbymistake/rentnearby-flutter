abstract final class BuddyErrorTypes {
  static const String selfRequest = 'SelfRequest';
  static const String personNotFound = 'PersonNotFound';
  static const String cannotAddNow = 'CannotAddNow';
  static const String requestEnded = 'RequestEnded';
  static const String cannotBlockSelf = 'CannotBlockSelf';
  static const String cannotReportSelf = 'CannotReportSelf';
  static const String tooManyBlocks = 'TooManyBlocks';
  static const String invalidReason = 'InvalidReason';
  static const String tripNotFound = 'TripNotFound';
  static const String tripFull = 'TripFull';
  static const String tripCompleted = 'TripCompleted';
  static const String inviteEnded = 'InviteEnded';
  static const String notOnTrip = 'NotOnTrip';
  static const String tripHasOpenBalances = 'TripHasOpenBalances';
  static const String notTripOwner = 'NotTripOwner';
  static const String expenseNotFound = 'ExpenseNotFound';
  static const String invalidAmount = 'InvalidAmount';
  static const String titleRequired = 'TitleRequired';
  static const String invalidCategory = 'InvalidCategory';
  static const String invalidDay = 'InvalidDay';
  static const String noSharers = 'NoSharers';
  static const String noteTooLong = 'NoteTooLong';
  static const String expenseVersionConflict = 'ExpenseVersionConflict';
  static const String expenseIdTaken = 'ExpenseIdTaken';
  static const String expenseLimitReached = 'ExpenseLimitReached';
  static const String tripExpensesFrozen = 'TripExpensesFrozen';
  static const String paymentsNotAcknowledged = 'PaymentsNotAcknowledged';
  static const String sharesDoNotAddUp = 'SharesDoNotAddUp';
  static const String sharerNotTraveller = 'SharerNotTraveller';
  static const String payerNotTraveller = 'PayerNotTraveller';
  static const String linkNotInTrip = 'LinkNotInTrip';
  static const String tooManySharers = 'TooManySharers';
  static const String notEqualSplit = 'NotEqualSplit';
  static const String alreadySharing = 'AlreadySharing';
  static const String notTraveller = 'NotTraveller';
  static const String balancesChanged = 'BalancesChanged';
  static const String nothingToPay = 'NothingToPay';
  static const String paymentNotFound = 'PaymentNotFound';
  static const String paymentStateChanged = 'PaymentStateChanged';
  static const String notYourDebt = 'NotYourDebt';
  static const String reminderAlreadySent = 'ReminderAlreadySent';
  static const String sharedTripOpenBalance = 'SharedTripOpenBalance';
  static const String tooManyRequests = 'TooManyRequests';
  static const String badRequest = 'BadRequest';
  static const String tripPlannerDisabled = 'TripPlannerDisabled';
  static const String accountHasActiveItems = 'AccountHasActiveItems';
  static const String opensAtStart = 'OpensAtStart';
  static const String requestLimitReached = 'RequestLimitReached';
  static const String possibleDuplicate = 'PossibleDuplicate';
  static const String requestNotFound = 'RequestNotFound';
  static const String requestStateChanged = 'RequestStateChanged';

  static const List<String> all = [
    selfRequest, personNotFound, cannotAddNow, requestEnded, cannotBlockSelf, cannotReportSelf, tooManyBlocks, invalidReason,
    tripNotFound, tripFull, tripCompleted, inviteEnded, notOnTrip, tripHasOpenBalances, notTripOwner, expenseNotFound,
    invalidAmount, titleRequired, invalidCategory, invalidDay, noSharers, noteTooLong, expenseVersionConflict, expenseIdTaken,
    expenseLimitReached, tripExpensesFrozen, paymentsNotAcknowledged, sharesDoNotAddUp, sharerNotTraveller, payerNotTraveller,
    linkNotInTrip, tooManySharers, notEqualSplit, alreadySharing, notTraveller, balancesChanged, nothingToPay, paymentNotFound,
    paymentStateChanged, notYourDebt, reminderAlreadySent, sharedTripOpenBalance, tooManyRequests, badRequest,
    tripPlannerDisabled, accountHasActiveItems, opensAtStart, requestLimitReached, possibleDuplicate, requestNotFound,
    requestStateChanged,
  ];
}
