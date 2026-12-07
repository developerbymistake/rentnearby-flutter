import '../../outings/models/outing_models.dart';
import '../../outings/outing_rules.dart';
import '../../owner_core/money/phone_guard.dart';

/// Meeting point checks of a ride create, mirroring the server (`OutingFields.IsValidMeetPoint`, India box, lengths).
abstract final class RideMeetRules {
  static const double latMin = 6.0;
  static const double latMax = 37.6;
  static const double lngMin = 68.0;
  static const double lngMax = 97.5;

  static bool inIndia(GeoPoint p) => p.latitude >= latMin && p.latitude <= latMax && p.longitude >= lngMin && p.longitude <= lngMax;

  static String clean(String raw) => raw.trim().replaceAll(RegExp(r'\s+'), ' ');

  static bool nameValid(String raw) {
    final n = clean(raw).length;
    return n >= OutingRules.meetNameMin && n <= OutingRules.meetNameMax;
  }

  static bool landmarkHasPhone(String raw) => PhoneGuard.hasPhone(raw);

  static bool landmarkValid(String raw) {
    final t = clean(raw);
    return t.length >= OutingRules.meetLandmarkMin && t.length <= OutingRules.meetLandmarkMax && !landmarkHasPhone(t);
  }

  /// "Tallital Boat Club, Nainital": the Photon name with its district when the name does not carry it yet.
  static String nameOf(String place, String? district) {
    final p = clean(place);
    final d = district == null ? '' : clean(district);
    final out = d.isEmpty || p.toLowerCase().contains(d.toLowerCase()) ? p : '$p, $d';
    return out.length > OutingRules.meetNameMax ? out.substring(0, OutingRules.meetNameMax).trim() : out;
  }
}
