import '../../buddy/shared/buddy_json.dart';
import 'outing_models.dart';

/// `CreateTripRequest`: only contract members are written (the server refuses an unknown member).
class CreateOutingBody {
  const CreateOutingBody.plan({
    required this.clientTripId,
    required this.title,
    required this.about,
    required this.seats,
    required this.joinGender,
    required this.visibility,
    required int this.cityKey,
    required OutingWhen this.when,
  })  : kind = OutingKind.plan,
        eventAt = null,
        placeRef = null,
        devicePoint = null;

  const CreateOutingBody.event({
    required this.clientTripId,
    required this.title,
    required this.about,
    required this.seats,
    required this.joinGender,
    required this.visibility,
    required DateTime this.eventAt,
    required String this.placeRef,
    required GeoPoint this.devicePoint,
  })  : kind = OutingKind.event,
        cityKey = null,
        when = null;

  final String clientTripId;
  final OutingKind kind;
  final String title;
  final String about;
  final int seats;
  final JoinGender joinGender;
  final OutingVisibility visibility;
  final int? cityKey;
  final OutingWhen? when;
  final DateTime? eventAt;
  final String? placeRef;
  final GeoPoint? devicePoint;

  Map<String, dynamic> toJson() => {
        'clientTripId': clientTripId,
        'kind': kind.wire,
        'title': title.trim(),
        'about': about.trim(),
        'seats': seats,
        'joinGender': joinGender.wire,
        'visibility': visibility.wire,
        if (kind == OutingKind.plan) ...{'cityKey': cityKey, 'when': when!.toJson()},
        if (kind == OutingKind.event) ...{
          'eventAt': OutingTime.withOffset(eventAt!),
          'placeRef': placeRef,
          'devicePoint': devicePoint!.toJson(),
        },
      };
}

/// `UpdateTripRequest`: plan dates are never here (they go through `PUT /trips/{id}/travel`).
class UpdateOutingBody {
  const UpdateOutingBody({required this.version, this.title, this.about, this.seats, this.eventAt, this.placeRef});

  final int version;
  final String? title;
  final String? about;
  final int? seats;
  final DateTime? eventAt;
  final String? placeRef;

  bool get isEmpty => title == null && about == null && seats == null && eventAt == null && placeRef == null;

  Map<String, dynamic> toJson() => {
        'version': version,
        if (title != null) 'title': title!.trim(),
        if (about != null) 'about': about!.trim(),
        if (seats != null) 'seats': seats,
        if (eventAt != null) 'eventAt': OutingTime.withOffset(eventAt!),
        if (placeRef != null) 'placeRef': placeRef,
      };
}

/// `TravelRequest` (`PUT /trips/{id}/travel`): an event sends no `when`.
class TravelBody {
  const TravelBody({required this.version, required this.adults, required this.children, this.when});

  final int version;
  final int adults;
  final int children;
  final OutingWhen? when;

  Map<String, dynamic> toJson() => {
        if (when != null) 'when': when!.toJson(),
        'adults': adults,
        'children': children,
        'version': version,
      };
}

/// `ResolvePlaceRequest`: a city spot, or a searched place with its point.
class ResolvePlaceBody {
  const ResolvePlaceBody.spot({required this.cityKey, required String this.spotId})
      : name = null,
        latitude = null,
        longitude = null;

  const ResolvePlaceBody.search({required this.cityKey, required String this.name, required double this.latitude, required double this.longitude})
      : spotId = null;

  final int cityKey;
  final String? spotId;
  final String? name;
  final double? latitude;
  final double? longitude;

  Map<String, dynamic> toJson() => spotId != null
      ? {'cityKey': cityKey, 'spotId': spotId}
      : {'cityKey': cityKey, 'name': name, 'latitude': latitude, 'longitude': longitude};
}

/// `PUT /trips/{id}/places` body (max 60).
class PutPlacesBody {
  const PutPlacesBody({required this.version, required this.places});

  final int version;
  final List<({String spotId, int? day})> places;

  Map<String, dynamic> toJson() => {
        'version': version,
        'places': [
          for (final p in places) {'spotId': p.spotId, if (p.day != null) 'day': p.day},
        ],
      };
}

abstract final class OutingTime {
  /// ISO-8601 with the device offset, e.g. 2026-12-07T18:00:00+05:30 (the contract form of `eventAt`).
  static String withOffset(DateTime t) {
    final l = t.toLocal();
    final o = l.timeZoneOffset;
    final sign = o.isNegative ? '-' : '+';
    final m = o.inMinutes.abs();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${l.year.toString().padLeft(4, '0')}-${two(l.month)}-${two(l.day)}T${two(l.hour)}:${two(l.minute)}:${two(l.second)}'
        '$sign${two(m ~/ 60)}:${two(m % 60)}';
  }

  static DateTime? parse(Object? raw) => BuddyJson.time(raw);
}
