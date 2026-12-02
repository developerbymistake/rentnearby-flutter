import '../../outings/data/outing_errors.dart';
import '../../outings/data/outing_repository.dart';
import '../../outings/models/outing_models.dart';
import '../../outings/models/outing_requests.dart';

/// `PUT /trips/{id}/travel`: the ONLY writer of plan dates after create (rough -> exact, exact -> exact) and of the party.
class TripTravelRepository {
  const TripTravelRepository([this._repo]);

  final OutingRepository? _repo;

  OutingRepository get _r => _repo ?? OutingRepository.instance;

  Future<OutingResult<OutingPage>> save(
    String tripId, {
    required int version,
    required int adults,
    required int children,
    DateTime? start,
    DateTime? end,
  }) =>
      _r.travel(
        tripId,
        TravelBody(
          version: version,
          adults: adults,
          children: children,
          when: start == null || end == null ? null : OutingExact(start: start, end: end),
        ),
      );
}
