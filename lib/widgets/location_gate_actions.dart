import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../controllers/location_controller.dart';

class GateAction {
  const GateAction(this.label, this.onTap);

  final String label;
  final VoidCallback onTap;
}

// Strings and actions of the GPS and area gates, shared by the global gates and in-tab location cards.
abstract final class LocationGateActions {
  static const String areaTitle = 'Area Not Supported Yet';
  static const String areaLine = "Bakhli hasn't reached your area yet. Contact admin to register your district.";
  static const String gpsTitle = 'Location Required';
  static const String gpsLine = 'Bakhli uses your location to show stays and taxis near you. Please enable GPS to continue.';
  static const String permissionTitle = 'Location Permission Required';
  static const String permissionLine =
      'Bakhli needs permission to access your location to show stays and taxis near you. Please allow location access in Settings.';
  static const String permissionAskLine =
      'Bakhli needs permission to access your location to show stays and taxis near you. Please allow location access to continue.';
  static const String allowLocation = 'Allow Location';
  static const String enableLocation = 'Enable Location';
  static const String openSettings = 'Open Settings';
  static const String checkAgain = 'Check Again';

  static bool permissionIssue(LocationController c) => c.gpsEnabled.value && !c.locationPermissionGranted.value;

  static String permissionBody(LocationController c) => c.permissionBlocked.value ? permissionLine : permissionAskLine;

  static GateAction enable(LocationController c) {
    if (!permissionIssue(c)) return const GateAction(enableLocation, _openLocationSettings);
    return c.permissionBlocked.value ? const GateAction(openSettings, _openAppSettings) : GateAction(allowLocation, c.requestAccess);
  }

  static GateAction recheckGps(LocationController c) =>
      GateAction(checkAgain, () => permissionIssue(c) ? c.recheckLocationPermission() : c.recheckGps());

  static GateAction recheckArea(LocationController c) => GateAction(checkAgain, () => c.refreshOnResume(force: true));

  static void _openAppSettings() => Geolocator.openAppSettings();

  static void _openLocationSettings() => Geolocator.openLocationSettings();
}
