import '../../outings/models/outing_models.dart';
import '../../trip/utils/trip_clock.dart';
import '../../trip/utils/trip_enquiry_rules.dart';

/// A ride has one IST day: the stay ask is one night from it, shown from 15 days before (server TripArrangeRules.ShowDays).
abstract final class RidePageRules {
  static const int stayNights = 1;
  static const int showDays = 15;

  static DateTime? day(Outing o) {
    final w = o.when;
    return o.isRide && w is OutingAt ? TripEnquiryRules.todayIst(w.eventAt) : null;
  }

  static DateTime? checkOut(Outing o) {
    final d = day(o);
    return d == null ? null : DateTime(d.year, d.month, d.day + stayNights);
  }

  static bool stayShown(Outing o, {DateTime? today}) {
    final d = day(o);
    if (d == null) return false;
    final t = TripClock.dateOnly(today ?? TripClock.today());
    return !t.isBefore(DateTime(d.year, d.month, d.day - showDays));
  }
}
