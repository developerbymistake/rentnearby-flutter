import '../../../utils/money_format.dart';

abstract final class TaxiSetupStrings {
  static const step1Title = 'Vehicle and contact';
  static const step1Vehicle = 'Step 1 of 3 · Vehicle';
  static const step1Licence = 'Step 1 of 3 · Licence';
  static const step1Contact = 'Step 1 of 3 · Contact and base';
  static const progressLabels = ['Vehicle', 'Licence', 'Contact'];
  static const vehicleType = 'Vehicle type';
  static const plateNumber = 'Plate number';
  static const plateMustShow = 'Plate must be visible';
  static const licenceNumber = 'Driving licence number';
  static const adminOnly = 'Only Bakhli admin sees this.';
  static const dateOfBirth = 'Date of birth';
  static const keptForChecks = 'Kept for checks only. Removed 180 days after you leave.';
  static const pinNear = 'Pin within 500 m of where you are now.';
  static const next = 'Next';
  static const save = 'Save';

  static const wizardSteps = [
    'Step 1 of 6 · Vehicle',
    'Step 2 of 6 · Licence',
    'Step 3 of 6 · Contact and base',
    'Step 4 of 6 · Route',
    'Step 5 of 6 · Local sightseeing',
    'Step 6 of 6 · Review',
  ];
  static const wizardLabels = [...progressLabels, 'Route', 'Rate', 'Review'];
  static const routeTitleOne = 'Route and fare';
  static const rateTitle = 'Local sightseeing';
  static const addOneRoute = 'Add 1 route.';
  static const oneRouteOnly = 'You can add 1 route.';
  static const completeVehicle = 'Complete your vehicle and contact first.';
  static const addLicenceFirst = 'Add your licence and date of birth.';
  static const submit = 'Submit';
  static const notApproved = 'Not approved';

  static const routesTitle = 'Routes and fares';
  static const routesStep = 'Step 2 of 3';
  static const routes = 'Routes';
  static String meterChip(int used, int limit, {required bool free}) => free ? '$used of $limit on Free' : '$used of $limit';
  static String savedLine(int used, int limit, {required bool free}) =>
      '$used of $limit ${limit == 1 ? 'route' : 'routes'} saved${free ? ' on Free' : ''}';
  static String footerMeter(int used, int limit, {required bool free}) => 'Routes: ${meterChip(used, limit, free: free)}';
  static String routeTitle(String from, String to) => '$from to $to';
  static String routeLine(int number, String trip, int fare) => 'Route $number · $trip · ${Money.exact(fare)}';
  static String routeNumber(int number) => 'Route $number';
  static const newRoute = 'New route';
  static const editRoute = 'Edit route';
  static const saveRoute = 'Save route';
  static const seePlus = 'See Plus';
  static const plus = 'Plus';

  static const phone = 'Phone';
  static const base = 'Base';
  static const submitting = 'Submitting...';
  static const submittedToast = 'Submitted for review';

  static const vehicleHeading = 'Your vehicle';
  static const vehicleSub = 'Vehicle type, seats and plate';
  static const driverHeading = 'Driver details';
  static const driverSub = 'Licence, date of birth and contact';
  static const rateSub = 'Needed to list your taxi';
  static const baseHeading = 'Pin your base';
  static const confirmLocation = 'Confirm location';
  static const dlShortHelp = 'Only admin sees this. e.g. UK07 20150012345';
  static const keptShort = 'Kept for checks only.';
  static const contactNote = 'Travellers contact you here.';
  static const gettingLocation = 'Getting your location...';
  static const searchLocation = 'Search location';
  static const clearSearch = 'Clear search';
  static const waitingGps = 'Waiting for your GPS location...';
  static const pinnedHint = 'Pinned — tap inside your district to adjust';
  static const pinHint = 'Tap inside your district to pin your taxi';
  static const detecting = 'Detecting…';
  static const pinServed = 'Pin inside a served district';
  static const osmCredit = '© OpenStreetMap contributors';
  static const menu = 'Menu';
  static const skip = 'Skip';
}
