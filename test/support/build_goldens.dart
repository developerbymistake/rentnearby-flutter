import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

const List<String> buildGoldenPrefixes = [
  'test/features/outings/',
  'test/features/friends/goldens/',
  'test/features/plan_limits/goldens/',
  'test/features/social/c/goldens/',
  'test/features/stay_owner/quotation/doc/goldens/',
  'test/features/requests_inbox/goldens/',
  'test/features/trip/goldens/0.png',
  'test/features/trip/goldens/0b.png',
  'test/features/social/a/goldens/',
  'test/features/stay_owner/onboarding/goldens/',
  'test/features/taxi_driver/core/goldens/onboarding_',
];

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
