import '../../outings/data/outing_errors.dart';
import '../../outings/data/outing_repository.dart';
import 'next_up_models.dart';

/// `GET /trips/next-up`: the caller's own trips and events that need something now. Always asked (ETag revalidated).
abstract final class NextUpRepository {
  static const String path = '/trips/next-up';

  static Future<OutingResult<NextUpFeed>> read(OutingRepository repository) => repository.read(path, NextUpFeed.fromJson, force: true);
}
