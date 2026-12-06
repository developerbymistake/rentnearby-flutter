import 'dart:async';

import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/map_discovery/data/map_pack_bundle.dart';
import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/features/social/c/chat/sync/outbox_store.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/build_goldens.dart';
import 'support/test_image_cache.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  MapPackBundle.disabled = true;
  OutboxStore.instance = OutboxStore(box: MemoryOutingBox(), currentUser: () => 'test-user');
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
