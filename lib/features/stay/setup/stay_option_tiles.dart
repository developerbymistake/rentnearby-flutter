import '../../../design/design.dart';
import 'stay_option_sets.dart';

abstract final class StayOptionTiles {
  static List<OptionTileItem> stayTypes(List<String> names) => [for (final n in names) OptionTileItem(label: n)];

  static List<OptionTileItem> get vehicleAccess => [for (final o in StayOptionSets.vehicleAccess) OptionTileItem(label: o.label)];

  static List<OptionTileItem> get hostLivesHere => const [OptionTileItem(label: 'Yes'), OptionTileItem(label: 'No')];

  static List<OptionTileItem> get cancellation => [for (final o in StayOptionSets.cancellation) OptionTileItem(label: o.label)];
}
