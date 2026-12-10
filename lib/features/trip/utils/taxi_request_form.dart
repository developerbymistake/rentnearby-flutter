import '../models/taxi_request_models.dart';
import '../trip_strings_taxi_request.dart';
import 'trip_clock.dart';

enum TaxiFormBlock { none, tooManyTravellers, noSection, pickupUnavailable, pickupMissing, dropUnavailable, dropMissing, eventTooSoon }

/// The taxi request keyed by calendar dates (07 3.3): pickup on the arrival day, drop on the leaving day, sightseeing
/// on the picked dates. An event asks only pickup and car; the drop is the event place (server side).
class TaxiRequestForm {
  final TaxiPickupPlaces places;
  final List<DateTime> tripDates;
  final bool pickupOn;
  final bool sightseeingOn;
  final bool dropOn;
  final int? pickupCityKey;
  final bool dropSame;
  final int? dropCityKey;
  final Set<DateTime> dates;
  final int seats;
  final DateTime today;
  final bool sharePlaces;

  static const int eventMinLeadMinutes = 60;
  static const int maxSightseeingDates = 6;

  const TaxiRequestForm({
    required this.places,
    required this.tripDates,
    required this.pickupOn,
    required this.sightseeingOn,
    required this.dropOn,
    required this.pickupCityKey,
    required this.dropSame,
    required this.dropCityKey,
    required this.dates,
    required this.seats,
    required this.today,
    this.sharePlaces = false,
  });

  factory TaxiRequestForm.initial({required TaxiPickupPlaces places, DateTime? today}) {
    final day = TripClock.dateOnly(today ?? TripClock.today());
    final all = places.tripDates;
    final event = places.isEvent;
    bool past(DateTime d) => d.isBefore(day);
    return TaxiRequestForm(
      places: places,
      tripDates: all,
      pickupOn: event || (all.isNotEmpty && !past(all.first)),
      sightseeingOn: !event,
      dropOn: !event && all.isNotEmpty && !past(all.last),
      pickupCityKey: null,
      dropSame: true,
      dropCityKey: null,
      dates: event ? const {} : {for (final d in all.take(maxSightseeingDates)) if (!past(d)) d},
      seats: TaxiSeats.atLeast(TaxiSeats.snap(places.suggestedSeats), places.travellers),
      today: day,
      sharePlaces: !event && places.placesCount > 0,
    );
  }

  bool get isEvent => places.isEvent;

  bool isPast(DateTime d) => TripClock.dateOnly(d).isBefore(today);

  bool get pickupPast => !isEvent && (tripDates.isEmpty || isPast(tripDates.first));

  bool get dropPast => isEvent || tripDates.isEmpty || isPast(tripDates.last);

  DateTime? get pickupDate => isEvent ? places.eventAt : (tripDates.isEmpty ? null : tripDates.first);

  DateTime? get dropDate => tripDates.isEmpty ? null : tripDates.last;

  TaxiRequestForm _with({
    bool? pickupOn,
    bool? sightseeingOn,
    bool? dropOn,
    Object? pickupCityKey = _keep,
    bool? dropSame,
    Object? dropCityKey = _keep,
    Set<DateTime>? dates,
    int? seats,
    bool? sharePlaces,
  }) =>
      TaxiRequestForm(
        places: places,
        tripDates: tripDates,
        pickupOn: pickupOn ?? this.pickupOn,
        sightseeingOn: sightseeingOn ?? this.sightseeingOn,
        dropOn: dropOn ?? this.dropOn,
        pickupCityKey: identical(pickupCityKey, _keep) ? this.pickupCityKey : pickupCityKey as int?,
        dropSame: dropSame ?? this.dropSame,
        dropCityKey: identical(dropCityKey, _keep) ? this.dropCityKey : dropCityKey as int?,
        dates: dates ?? this.dates,
        seats: seats ?? this.seats,
        today: today,
        sharePlaces: sharePlaces ?? this.sharePlaces,
      );

  static const Object _keep = Object();

  /// Keeps the user's choices on a reload of the pickup places (same trip).
  TaxiRequestForm carryFrom(TaxiRequestForm old) {
    final keep = {for (final d in old.dates) if (tripDates.contains(d) && !isPast(d)) d};
    return _with(
      pickupOn: isEvent ? old.pickupOn : old.pickupOn && !pickupPast,
      sightseeingOn: old.sightseeingOn && !isEvent,
      dropOn: old.dropOn && !dropPast,
      pickupCityKey: places.pickupByKey(old.pickupCityKey)?.cityKey,
      dropSame: old.dropSame,
      dropCityKey: places.dropByKey(old.dropCityKey)?.cityKey,
      dates: keep,
      seats: TaxiSeats.atLeast(old.seats, places.travellers),
      sharePlaces: old.sharePlaces && places.placesCount > 0,
    );
  }

  TaxiRequestForm setPickupOn(bool on) => on && pickupPast ? this : _with(pickupOn: on);

  TaxiRequestForm setSightseeingOn(bool on) => isEvent ? this : _with(sightseeingOn: on, dates: on ? null : const <DateTime>{});

  TaxiRequestForm setDropOn(bool on) => on && dropPast ? this : _with(dropOn: on);

  TaxiRequestForm setSharePlaces(bool on) => on && places.placesCount == 0 ? this : _with(sharePlaces: on);

  TaxiRequestForm choosePickup(int cityKey) => _with(pickupCityKey: cityKey);

  TaxiRequestForm dropSameAsPickup() => _with(dropSame: true, dropCityKey: null);

  TaxiRequestForm chooseDrop(int cityKey) => _with(dropSame: false, dropCityKey: cityKey);

  TaxiRequestForm toggleDate(DateTime date) {
    final d = TripClock.dateOnly(date);
    if (isEvent || !tripDates.contains(d) || isPast(d)) return this;
    final next = sightseeingOn ? {...dates} : <DateTime>{};
    if (!next.remove(d)) {
      if (next.length >= maxSightseeingDates) return this;
      next.add(d);
    }
    return _with(dates: next, sightseeingOn: true);
  }

  bool seatEnabled(int value) => value >= places.travellers;

  bool get tooManyTravellers => places.travellers > places.maxTravellers;

  TaxiRequestForm setSeats(int value) => places.seatOptions.contains(value) && seatEnabled(value) ? _with(seats: value) : this;

  bool get sightseeingActive => !isEvent && sightseeingOn && sightseeingDates.isNotEmpty;

  bool get dropIsSameAsPickup => dropOn && pickupOn && dropSame;

  List<DateTime> get sightseeingDates => [for (final d in tripDates) if (dates.contains(d)) d];

  TaxiPickupPlace? get pickupPlace => places.pickupByKey(pickupCityKey);

  TaxiPickupPlace? get dropPlace => places.dropByKey(dropSame ? null : dropCityKey);

  /// An event taxi needs [eventMinLeadMinutes] before the start (server `EventTooSoon`).
  bool eventTooSoon(DateTime nowUtc) {
    final at = places.eventAt;
    return isEvent && at != null && at.toUtc().difference(nowUtc.toUtc()).inMinutes < eventMinLeadMinutes;
  }

  TaxiFormBlock blockAt(DateTime nowUtc) {
    if (tooManyTravellers) return TaxiFormBlock.tooManyTravellers;
    if (isEvent) {
      if (eventTooSoon(nowUtc)) return TaxiFormBlock.eventTooSoon;
      if (pickupOn) {
        if (places.pickup.isEmpty) return TaxiFormBlock.pickupUnavailable;
        if (pickupPlace == null) return TaxiFormBlock.pickupMissing;
      }
      return TaxiFormBlock.none;
    }
    if (!pickupOn && !sightseeingActive && !dropOn) return TaxiFormBlock.noSection;
    if (pickupOn) {
      if (places.pickup.isEmpty) return TaxiFormBlock.pickupUnavailable;
      if (pickupPlace == null) return TaxiFormBlock.pickupMissing;
    }
    if (dropOn && !dropIsSameAsPickup) {
      if (places.drop.isEmpty) return TaxiFormBlock.dropUnavailable;
      if (dropPlace == null) return TaxiFormBlock.dropMissing;
    }
    return TaxiFormBlock.none;
  }

  TaxiFormBlock get block => blockAt(DateTime.now().toUtc());

  bool get canSend => block == TaxiFormBlock.none;

  String get summary => summaryAt(DateTime.now().toUtc());

  String summaryAt(DateTime nowUtc) => switch (blockAt(nowUtc)) {
        TaxiFormBlock.tooManyTravellers => TripStringsTaxiRequest.groupTooBig,
        TaxiFormBlock.noSection => TripStringsTaxiRequest.summaryNoSection,
        TaxiFormBlock.pickupUnavailable => TripStringsTaxiRequest.summaryNoPickup,
        TaxiFormBlock.pickupMissing => TripStringsTaxiRequest.summaryChoosePickup,
        TaxiFormBlock.dropUnavailable => TripStringsTaxiRequest.summaryNoDrop,
        TaxiFormBlock.dropMissing => TripStringsTaxiRequest.summaryChooseDrop,
        TaxiFormBlock.eventTooSoon => TaxiFormCopy.eventTooSoon,
        TaxiFormBlock.none => '',
      };

  /// Body of `POST /trips/{id}/taxi-request` (07 3.3); an event sends only pickup and seats.
  Map<String, dynamic> toBody(String clientRequestId) {
    if (isEvent) {
      return {
        'clientRequestId': clientRequestId,
        'pickup': {'on': pickupOn, 'cityKey': pickupOn ? pickupCityKey : null},
        'seats': seats,
      };
    }
    return {
      'clientRequestId': clientRequestId,
      'pickup': {'on': pickupOn, 'cityKey': pickupOn ? pickupCityKey : null},
      'sightseeing': {'on': sightseeingActive, 'dates': sightseeingActive ? [for (final d in sightseeingDates) taxiDateText(d)] : <String>[]},
      'drop': {
        'on': dropOn,
        'sameAsPickup': dropIsSameAsPickup,
        'cityKey': dropOn && !dropIsSameAsPickup ? dropCityKey : null,
      },
      'seats': seats,
      'sharePlaces': sharePlaces && places.placesCount > 0,
    };
  }
}

abstract final class TaxiFormCopy {
  static const String eventTooSoon = 'The event starts too soon for a taxi';
}
