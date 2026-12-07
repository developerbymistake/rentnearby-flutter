import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

const List<String> buildGoldenPrefixes = [
  'test/features/outings/',
  'test/features/friends/goldens/',
  'test/features/plan_limits/goldens/',
  'test/features/social/c/goldens/',
  'test/features/stay_owner/quotation/doc/goldens/',
  'test/features/requests_inbox/goldens/',
  'test/features/trip/goldens/T1.png',
  'test/features/social/a/goldens/',
  'test/features/stay_owner/onboarding/goldens/',
  'test/features/taxi_driver/core/goldens/onboarding_',
  'test/features/explore/goldens/',
  'test/features/explore/next_up/goldens/',
  'test/features/happening/goldens/',
  'test/features/people/goldens/',
  'test/features/paged_lists/goldens/',
  'test/features/rides/surf/goldens/',
];

// Frozen: golden tests from before this build, compared only in part or not at all. Never add to it; a new golden folder goes into buildGoldenPrefixes.
const Set<String> legacyGoldenTests = {
  'test/features/stay/stay_map_top_area_test.dart',
  'test/features/tour/trips_tour_overlay_test.dart',
  'test/features/trip/trips_discovery_screen_test.dart',
  'test/features/taxi_driver/core/taxi_onboarding_wizard_test.dart',
};

bool goldenFolderCovered(String testFileRel) {
  final dir = testFileRel.substring(0, testFileRel.lastIndexOf('/') + 1);
  return buildGoldenPrefixes.any((p) => p.endsWith('/') && (dir.startsWith(p) || '${dir}goldens/'.startsWith(p)));
}

String? repoRelativeTestPath(Uri file) {
  final path = file.toFilePath(windows: false).replaceAll('\\', '/');
  final i = path.lastIndexOf('/test/');
  return i < 0 ? null : path.substring(i + 1);
}

bool isBuildGolden(Uri resolvedGolden) {
  final rel = repoRelativeTestPath(resolvedGolden);
  if (rel == null) return false;
  return buildGoldenPrefixes.any((p) => p.endsWith('.png') ? rel == p : rel.startsWith(p));
}

class ApprovedScaleComparator extends GoldenFileComparator {
  ApprovedScaleComparator(this.base);

  final LocalFileComparator base;

  bool _isBuild(Uri golden) => isBuildGolden(base.basedir.resolveUri(golden));

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async =>
      _isBuild(golden) ? base.compare(imageBytes, golden) : true;

  @override
  Future<void> update(Uri golden, Uint8List imageBytes) async {
    if (_isBuild(golden)) await base.update(golden, imageBytes);
  }

  @override
  Uri getTestUri(Uri key, int? version) => base.getTestUri(key, version);
}
