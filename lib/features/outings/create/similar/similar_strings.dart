import '../../models/outing_models.dart';
import '../../outing_strings.dart';

// Hopsiko words (Research/postPlanFlow 17-25-10), kind word from OutingStrings.
abstract final class SimilarStrings {
  static String title(OutingKind k, String city) => '${OutingStrings.wordCap(k)}s already exist for $city';
  static String sub(OutingKind k) => 'You can join one instead of creating a new ${OutingStrings.word(k)}, if you prefer.';
}
