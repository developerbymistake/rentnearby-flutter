import 'dart:async';

import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/map_discovery/data/map_pack_bundle.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/build_goldens.dart';
import 'support/test_image_cache.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  MapPackBundle.disabled = true;
  OfflineTestCacheManager.install();
  const mode = String.fromEnvironment('UI_SCALE');
  if (mode == 'approved') {
    DS.applyApproved();
    final base = goldenFileComparator;
    if (base is! LocalFileComparator) {
      throw StateError('Approved golden mode needs the file comparator of the test runner.');
    }
    goldenFileComparator = ApprovedScaleComparator(base);
  }
  await testMain();
}
