import 'package:flutter/material.dart';
import '../../../models/browse_item.dart';
import '../../outings/dates/outing_travel.dart';
import '../models/trip_enquiry_model.dart';
import '../trip_strings_mcc_a3.dart';
import '../utils/trip_enquiry_rules.dart';

class ReplyNote {
  const ReplyNote(this.text, {this.actionLabel, this.onAction});

  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;
}

/// Notes of a stay reply card on dates: an open ask whose nights left the plan's dates (one city, no legs).
class TripRepliesLegParts {
  static ReplyNote? oldDatesNote(OutingTravel t, TripEnquiryModel e) {
    if (!e.isOpen || !TripEnquiryRules.isOutsideTrip(e, t.start, t.end)) return null;
    final fare = e.isTaxi ? e.taxi?.agreedFare : e.agreedTotal;
    return ReplyNote(TripStringsMccA3.oldDatesLine(e.datesLabel, price: fare == null ? '' : BrowseItem.inr(fare)));
  }
}
